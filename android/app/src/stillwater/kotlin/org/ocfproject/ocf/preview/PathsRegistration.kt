// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.net.http.SslError
import android.os.Build
import android.view.View
import android.view.ViewGroup
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import org.json.JSONTokener
import java.io.ByteArrayInputStream

private const val TYPE="org.ocfproject.ocf.labs/paths"
private const val HOST="paths.ocf.invalid"
private const val URL="https://$HOST/index.html"
private const val CSP="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'none'; img-src data:; font-src data:; media-src 'none'; worker-src 'none'; object-src 'none'; frame-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"

internal object PathsProtocol{
    val prep=setOf("part.body-comfort","part.preparation","part.relaxation","part.resonant-tuning","part.energy-ball","part.focus-ten")
    val slots=prep+(1..49).map{"focus.$it"}+"free"
    private val scenes=setOf("surf","beach","forest","meadow","cave","passage","falls","aurora")
    private val colors=setOf("natural","follow","custom","rainbow","red","orange","gold","yellow","green","aqua","blue","indigo","violet","rose","white")
    private val hex=Regex("^#[0-9a-fA-F]{6}$")
    private fun keys(o:JSONObject)=o.keys().asSequence().toSet()
    private fun bounded(v:Any?,min:Double,max:Double):Boolean=
        v is Number&&v.toDouble().isFinite()&&v.toDouble() in min..max
    private fun view(v:Any?):Boolean{
        val o=v as? JSONObject?:return false
        return keys(o)==setOf("id","speed","flow","light","hex")&&o.opt("id") in scenes&&
            bounded(o.opt("speed"),0.0,1.6)&&bounded(o.opt("flow"),0.0,1.5)&&o.opt("light") in colors&&
            (o.opt("light")!="rainbow"||o.opt("id") in setOf("falls","passage","cave","aurora"))&&
            (o.opt("hex") as? String)?.let{hex.matches(it)}==true
    }
    fun map(raw:Any?):String?{
        val s=raw as? String?:return null
        if(s.length>65536)return null
        return try{
            val o=JSONObject(s)
            if(keys(o)!=setOf("version","last","duration","loop","sway","reduced","guide","resolution","weights","pins","views")||
                o.opt("version")!=1||o.opt("last") !in slots+setOf("prep","journey")||
                !bounded(o.opt("duration"),15.0,10800.0)||o.opt("resolution") !in setOf("eco","normal","high")||
                listOf("loop","sway","reduced","guide").any{o.opt(it) !is Boolean})return null
            val weights=o.optJSONArray("weights")?:return null
            if(weights.length()!=6||(0 until 6).any{weights.opt(it) !is Int||weights.getInt(it) !in 1..999})return null
            val pins=o.optJSONObject("pins")?:return null
            if(keys(pins)!=setOf("prep","focus")||keys(pins).any{!pins.isNull(it)&&!view(pins.opt(it))})return null
            val views=o.optJSONObject("views")?:return null
            if(keys(views).any{it !in slots||!view(views.opt(it))})return null
            o.toString()
        }catch(_:Exception){null}
    }
    fun frame(raw:Any?):Triple<String,Double,Boolean>?{
        val m=raw as? Map<*,*>?:return null
        if(m.keys!=setOf("slot","seconds","running"))return null
        val slot=m["slot"] as? String?:return null
        val seconds=(m["seconds"] as? Number)?.toDouble()?:return null
        val running=m["running"] as? Boolean?:return null
        if(slot !in slots||!seconds.isFinite()||seconds !in 0.0..1.0e7)return null
        return Triple(slot,seconds,running)
    }
}
internal fun registerPathsView(engine:FlutterEngine){
    if (!BuildConfig.OCF_MAIN_GUIDED_VISUALS || BuildConfig.OCF_PRIVATE_LABS) return
    engine.platformViewsController.registry.registerViewFactory(TYPE,PathsFactory(engine.dartExecutor.binaryMessenger))
    registerPathsDocuments(engine)
}
private class PathsFactory(private val messenger:BinaryMessenger):
    PlatformViewFactory(StandardMessageCodec.INSTANCE){
    override fun create(context:Context,id:Int,args:Any?):PlatformView{
        require(context.packageName in setOf("org.ocfproject.ocf", "org.ocfproject.ocf.preview") && BuildConfig.OCF_MAIN_GUIDED_VISUALS)
        val initial=args as? Map<*,*>?:throw IllegalArgumentException("Paths creation parameters")
        val map=PathsProtocol.map(initial["map"])?:throw IllegalArgumentException("Paths creation map")
        val frame=PathsProtocol.frame(mapOf("slot" to initial["slot"],"seconds" to initial["seconds"],"running" to false))
            ?:throw IllegalArgumentException("Paths creation frame")
        return PathsView(context,id,messenger,map,frame.first,frame.second,initial["locale"] as? String ?: "en")
    }
}
@SuppressLint("SetJavaScriptEnabled")
private class PathsView(context:Context,id:Int,messenger:BinaryMessenger,
    private val initialMap:String,private val initialSlot:String,private val initialSeconds:Double,locale:String):PlatformView{
    private val web=WebView(context)
    private val channel=MethodChannel(messenger,"$TYPE/$id")
    private var closed=false
    private var failed=false
    private var loaded=false
    private val remote=GuidedTvRemote(context,web,id,messenger,locale,false){loaded&&!closed&&!failed}
    private var suspended=false
    init{
        web.setBackgroundColor(Color.rgb(7,17,28))
        web.settings.apply{
            javaScriptEnabled=true;domStorageEnabled=false
            allowFileAccess=false;allowContentAccess=false
            @Suppress("DEPRECATION")
            allowFileAccessFromFileURLs=false
            @Suppress("DEPRECATION")
            allowUniversalAccessFromFileURLs=false
            javaScriptCanOpenWindowsAutomatically=false;setSupportMultipleWindows(false)
            mixedContentMode=WebSettings.MIXED_CONTENT_NEVER_ALLOW
            cacheMode=WebSettings.LOAD_NO_CACHE;blockNetworkLoads=true
            if(Build.VERSION.SDK_INT>=26)safeBrowsingEnabled=false
            setGeolocationEnabled(false)
        }
        web.webViewClient=object:WebViewClient(){
            override fun shouldOverrideUrlLoading(view:WebView,request:WebResourceRequest)=true
            override fun shouldInterceptRequest(view:WebView,request:WebResourceRequest):WebResourceResponse{
                val u=request.url
                if(request.method=="GET"&&u.scheme=="https"&&u.host==HOST&&u.port==-1&&
                    u.path=="/index.html"&&u.query==null&&u.fragment==null&&u.userInfo==null&&request.isForMainFrame){
                    return try{WebResourceResponse("text/html","UTF-8",200,"OK",
                        mapOf("Cache-Control" to "no-store","X-Content-Type-Options" to "nosniff","Content-Security-Policy" to CSP),
                        context.assets.open("stillwater-paths/index.html"))}catch(_:Exception){denied()}
                }
                return denied()
            }
            override fun onPageFinished(view:WebView,url:String){
                if(url==URL&&!closed&&!failed){
                    eval("Boolean(window.OCFPathsHost && window.OCFPathsHost.init(JSON.parse("+JSONObject.quote(initialMap)+"),"+
                        JSONObject.quote(initialSlot)+","+initialSeconds+"))"){
                        loaded=it=="true";if(!loaded)unavailable()
                    }
                }
            }
            override fun onReceivedSslError(view:WebView,handler:SslErrorHandler,error:SslError){handler.cancel();unavailable()}
            override fun onRenderProcessGone(view:WebView,detail:RenderProcessGoneDetail):Boolean{
                remote.suspend()
                (view.parent as? ViewGroup)?.removeView(view);unavailable();return true
            }
        }
        web.webChromeClient=object:WebChromeClient(){
            override fun onPermissionRequest(request:PermissionRequest){request.deny()}
            override fun onGeolocationPermissionsShowPrompt(origin:String,callback:android.webkit.GeolocationPermissions.Callback){
                callback.invoke(origin,false,false)
            }
            override fun onShowFileChooser(w:WebView,callback:android.webkit.ValueCallback<Array<android.net.Uri>>,params:FileChooserParams):Boolean{
                callback.onReceiveValue(null);return true
            }
        }
        web.setDownloadListener{_,_,_,_,_->}
        channel.setMethodCallHandler{call,result->
            if(closed||failed){result.error("paths_unavailable",null,null);return@setMethodCallHandler}
            when(call.method){
                "ready"->if(!loaded)result.success(false)else eval("Boolean(window.OCFPathsHost.ready())"){result.success(it=="true")}
                "setMap"->{
                    val raw=PathsProtocol.map(call.arguments)
                    if(raw==null){invalid(result);return@setMethodCallHandler}
                    command("setMap","JSON.parse("+JSONObject.quote(raw)+")",result)
                }
                "sync"->{
                    val frame=PathsProtocol.frame(call.arguments)
                    if(frame==null){invalid(result);return@setMethodCallHandler}
                    val (slot,seconds,running)=frame
                    command("sync",JSONObject.quote(slot)+","+seconds+","+(running&&!suspended),result)
                }
                "state"->if(!loaded)result.success(null)else eval("JSON.stringify(window.OCFPathsHost.state())"){raw->
                    val s=try{JSONTokener(raw?:"null").nextValue() as? String}catch(_:Exception){null}
                    result.success(s?.takeIf{it.length<=4096})
                }
                "pause"->command("pause","",result)
                "resetCamera"->command("resetCamera","",result)
                "suspend"->{remote.suspend();suspended=true;eval("window.OCFPathsHost && window.OCFPathsHost.pause()"){
                    if(suspended&&!closed&&!failed)web.onPause();result.success(true)
                }}
                "resume"->{suspended=false;web.onResume();result.success(true)}
                else->result.notImplemented()
            }
        }
        web.loadUrl(URL)
    }
    private fun unavailable(){if(closed||failed)return;failed=true;loaded=false;channel.invokeMethod("unavailable",null)}
    private fun invalid(result:MethodChannel.Result)=result.error("invalid_paths_data",null,null)
    private fun command(method:String,args:String,result:MethodChannel.Result){
        if(!loaded){result.success(false);return}
        eval("Boolean(window.OCFPathsHost.$method($args))"){result.success(it=="true")}
    }
    private fun eval(script:String,cb:(String?)->Unit={}){
        if(closed||failed){cb(null);return}
        web.evaluateJavascript(script){raw->cb(if(closed||failed)null else raw)}
    }
    private fun denied()=WebResourceResponse("text/plain","UTF-8",403,"Forbidden",
        mapOf("Cache-Control" to "no-store"),ByteArrayInputStream(ByteArray(0)))
    override fun getView():View=web
    override fun dispose(){
        if(closed)return
        remote.dispose()
        closed=true;channel.setMethodCallHandler(null)
        if(!failed){web.stopLoading();web.onPause()}
        web.destroy()
    }
}
