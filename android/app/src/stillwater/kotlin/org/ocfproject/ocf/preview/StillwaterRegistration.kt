// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.view.View
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.net.http.SslError
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import org.json.JSONTokener
import java.io.ByteArrayInputStream

private const val HOST = "stillwater.ocf.invalid"
private const val PATH = "/index.html"
private const val VIEW_URL = "https://$HOST$PATH"
private const val VIEW_TYPE = "org.ocfproject.ocf.labs/stillwater"
private val POSES = setOf("seated", "standing", "supine")
private val FIELDS = setOf("off", "rebal", "sphere")
private val SYSTEMS = setOf("off","nerves","circulation","muscles-bones","organs-glands","combined")
private val CHAKRAS = setOf("chakra-root","chakra-sacral","chakra-solar-plexus","chakra-heart",
    "chakra-throat","chakra-third-eye","chakra-crown")
private val REGIONS = setOf("all","body-left-hip","body-left-knee","body-left-ankle","body-left-foot",
    "body-left-thigh","body-left-calf","body-left-shoulder","body-left-elbow","body-left-wrist",
    "body-left-palm","body-left-upper-arm","body-left-forearm","body-right-hip","body-right-knee",
    "body-right-ankle","body-right-foot","body-right-thigh","body-right-calf","body-right-shoulder",
    "body-right-elbow","body-right-wrist","body-right-palm","body-right-upper-arm","body-right-forearm",
    "body-brain","body-brow","body-jaw","body-neck","body-thyroid","body-sternum","body-heart",
    "body-upper-spine","body-mid-spine","body-lower-spine","body-navel","body-pelvis","body-abdomen",
    "body-liver","body-stomach","body-intestines","body-pituitary","body-left-lung","body-left-kidney",
    "body-left-adrenal","body-left-temple","body-left-ear","body-right-lung","body-right-kidney",
    "body-right-adrenal","body-right-temple","body-right-ear")
private val TINTS = setOf("multi","white","lilac","gold","blue","green")
private val QUALITY = setOf("auto","full","balanced")
private val HEX = Regex("^#[0-9a-fA-F]{6}$")

// Native bridge is data-only. No WebView JavaScriptInterface, arbitrary
// JavaScript call, filesystem URL or external request is exposed.
private object StillwaterProtocol {
    private fun number(o: JSONObject, key: String, lo: Double, hi: Double): Boolean {
        val value = o.opt(key) as? Number ?: return false
        val double = value.toDouble()
        return double.isFinite() && double >= lo && double <= hi
    }
    private fun allowed(o: JSONObject, key: String, set: Set<String>) =
        o.opt(key) is String && o.getString(key) in set
    private fun bool(o: JSONObject,key: String) = o.opt(key) is Boolean
    private fun keys(o: JSONObject) = o.keys().asSequence().toSet()
    fun appearance(o: JSONObject): Boolean {
        if (keys(o) != setOf("pose","field","expansion","chakra","system","labels","overlay",
                "clockwise","speed","tint","quality","region")) return false
        return allowed(o,"pose",POSES) && allowed(o,"field",FIELDS) &&
            number(o,"expansion",0.0,1.0) && allowed(o,"chakra",CHAKRAS+setOf("off","all")) &&
            allowed(o,"system",SYSTEMS) && bool(o,"labels") && bool(o,"overlay") &&
            bool(o,"clockwise") && number(o,"speed",.5,1.5) &&
            allowed(o,"tint",TINTS) && allowed(o,"quality",QUALITY) && allowed(o,"region",REGIONS)
    }
    fun frame(o: JSONObject): Boolean {
        val original = setOf("position_ms","pose","field","expansion","overlay","selected","system",
                "labels","region","centers","reducedMotion")
        val live = original + setOf("motion_ms","playing")
        if (keys(o) != original && keys(o) != live) return false
        if (keys(o) == live && (!number(o,"motion_ms",0.0,86400000.0) || !bool(o,"playing"))) return false
        if (!number(o,"position_ms",0.0,86400000.0) ||
            !allowed(o,"pose",POSES) || !allowed(o,"field",FIELDS) ||
            !number(o,"expansion",0.0,1.0) || !bool(o,"overlay") ||
            !allowed(o,"selected",CHAKRAS) || !allowed(o,"system",SYSTEMS) ||
            !bool(o,"labels") || !allowed(o,"region",REGIONS) || !bool(o,"reducedMotion")) return false
        val centers=o.optJSONArray("centers")?:return false
        if(centers.length()!=7)return false
        val ids=mutableSetOf<String>()
        for(i in 0 until centers.length()) {
            val c=centers.optJSONObject(i)?:return false
            if(keys(c)!=setOf("id","strength","color","elapsed_ms") ||
                !allowed(c,"id",CHAKRAS) || !ids.add(c.getString("id")) ||
                !number(c,"strength",0.0,1.0) || !number(c,"elapsed_ms",0.0,86400000.0) ||
                c.opt("color") !is String || !HEX.matches(c.getString("color")))return false
        }
        return ids==CHAKRAS
    }
    fun parse(value: Any?, guided: Boolean): String? {
        val text=value as? String ?:return null
        if(text.length>8192)return null
        return try {
            val obj=JSONObject(text)
            if((if(guided)frame(obj) else appearance(obj)))obj.toString() else null
        }catch(_:Exception){null}
    }
}

fun registerStillwaterView(engine: FlutterEngine) {
    if (!BuildConfig.OCF_MAIN_GUIDED_VISUALS || BuildConfig.OCF_PRIVATE_LABS) return
    engine.platformViewsController.registry.registerViewFactory(
        VIEW_TYPE, StillwaterFactory(engine.dartExecutor.binaryMessenger))
    registerLightBoxView(engine)
    registerPathsView(engine)
}
private class StillwaterFactory(private val messenger:BinaryMessenger):
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context:Context, id:Int, args:Any?):PlatformView {
        require(context.packageName in setOf("org.ocfproject.ocf", "org.ocfproject.ocf.preview") && BuildConfig.OCF_MAIN_GUIDED_VISUALS)
        val locale=(args as? Map<*,*>)?.get("locale") as? String ?: "en"
        val energyBar=(args as? Map<*,*>)?.get("mode")=="energyBar"
        return StillwaterView(context,id,messenger,locale.takeIf{it in setOf("en","es","pt","fr","zh")} ?: "en",energyBar)
    }
}
@SuppressLint("SetJavaScriptEnabled")
private class StillwaterView(context:Context,id:Int,messenger:BinaryMessenger,locale:String,private val energyBar:Boolean):PlatformView {
    private val web=WebView(context)
    private val channel=MethodChannel(messenger,"$VIEW_TYPE/$id")
    private var closed=false
    private var failed=false
    private var loaded=false
    private val remote=GuidedTvRemote(context,web,id,messenger,locale){loaded&&!closed&&!failed}
    init {
        web.setBackgroundColor(Color.rgb(5,14,24))
        web.settings.apply {
            javaScriptEnabled=true
            domStorageEnabled=false
            allowFileAccess=false
            allowContentAccess=false
            @Suppress("DEPRECATION") allowFileAccessFromFileURLs=false
            @Suppress("DEPRECATION") allowUniversalAccessFromFileURLs=false
            javaScriptCanOpenWindowsAutomatically=false
            setSupportMultipleWindows(false)
            mixedContentMode=WebSettings.MIXED_CONTENT_NEVER_ALLOW
            cacheMode=WebSettings.LOAD_NO_CACHE
            // Synthetic HTTPS asset response is provided by shouldInterceptRequest;
            // no real URL is loaded from the network. All other URLs are rejected.
            blockNetworkLoads=true
            if(Build.VERSION.SDK_INT>=26) safeBrowsingEnabled=false // no external lookups for an immutable offline document
            setGeolocationEnabled(false)
        }
        web.webViewClient=object:WebViewClient(){
            override fun shouldOverrideUrlLoading(view:WebView,request:WebResourceRequest)=true
            override fun shouldInterceptRequest(view:WebView,request:WebResourceRequest):WebResourceResponse {
                val u=request.url
                if(request.method=="GET"&&u.scheme=="https"&&u.host==HOST&&u.port==-1&&
                    u.path==PATH&&u.query==null&&u.fragment==null&&u.userInfo==null) {
                    return try {
                        WebResourceResponse("text/html","UTF-8",200,"OK",
                            mapOf("Cache-Control" to "no-store","X-Content-Type-Options" to "nosniff",
                                "Content-Security-Policy" to "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'none'; img-src data:; media-src 'none'; worker-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"),
                            LightBoxDocumentTitle.localizedModel(
                                context.assets.open("stillwater/index.html"),
                                energyBar, locale))
                    }catch(_:Exception){denied()}
                }
                return denied()
            }
            override fun onPageFinished(view:WebView,url:String) {
                if(url!=VIEW_URL||closed)return
                loaded=true
                // App-facing title is localized without modifying the original kit or its credits.
                val title=LightBoxDocumentTitle.modelTitle(energyBar,locale)
                // Preserve the renderer's existing locale support/fallback.
                val viewerLocale=locale.takeIf{it in setOf("en","es","pt","fr")} ?: "en"
                view.evaluateJavascript("(()=>{document.title="+JSONObject.quote(title)+";const brand=document.querySelector('header .brand');if(brand)brand.style.setProperty('display','none','important');return window.OCF && window.OCF.locale("+JSONObject.quote(viewerLocale)+")})()") {
                    if(energyBar&&!closed)view.evaluateJavascript("window.OCF && window.OCF.energyBarMode()",null)
                }
            }
            override fun onReceivedSslError(view:WebView,handler:SslErrorHandler,error:SslError){handler.cancel();failed=true}
            override fun onRenderProcessGone(view:WebView,detail:RenderProcessGoneDetail):Boolean {
                remote.suspend()
                failed=true
                // View can no longer render. Native status exposes fallback;
                // remove safely to avoid crashing the audio/activity process.
                (view.parent as? android.view.ViewGroup)?.removeView(view)
                channel.invokeMethod("unavailable",null)
                return true
            }
        }
        web.webChromeClient=object:WebChromeClient(){
            override fun onPermissionRequest(request:PermissionRequest){request.deny()}
            override fun onGeolocationPermissionsShowPrompt(origin:String, callback:android.webkit.GeolocationPermissions.Callback){callback.invoke(origin,false,false)}
        }
        web.setDownloadListener { _,_,_,_,_ -> /* native app doesn't export bundled model */ }
        channel.setMethodCallHandler { call,result ->
            if(closed||failed){result.error("stillwater_unavailable",null,null);return@setMethodCallHandler}
            when(call.method){
                "ready" -> {
                    if(!loaded)result.success(false)
                    else web.evaluateJavascript("Boolean(window.OCF && window.OCF.status().ready"+(if(energyBar)" && window.OCF.status().energyBar" else "")+")") {
                        result.success(it=="true")
                    }
                }
                "appearance","frame" -> {
                    val guided=call.method=="frame"
                    val json=StillwaterProtocol.parse(call.arguments,guided)
                    if(json==null){result.error("invalid_stillwater_data",null,null);return@setMethodCallHandler}
                    // The only variable is a quoted JSON data string; the
                    // method name is a fixed native constant, not supplied JS.
                    val method=if(guided)"frame" else "set"
                    if(!loaded){result.success(false);return@setMethodCallHandler}
                    web.evaluateJavascript("(()=>{if(!window.OCF||!window.OCF.status().ready)return false;window.OCF.$method(JSON.parse("+JSONObject.quote(json)+"));return true})()"){
                        result.success(it=="true")
                    }
                }
                "presentationFullscreen" -> {
                    val enabled=call.arguments as? Boolean
                    if(enabled==null){result.error("invalid_stillwater_data",null,null);return@setMethodCallHandler}
                    if(!loaded){result.success(false);return@setMethodCallHandler}
                    // Fixed local presentation CSS only; no caller-supplied script or markup.
                    val script="""(()=>{const id='ocf-native-presentation';let style=document.getElementById(id);if($enabled){if(!style){style=document.createElement('style');style.id=id;style.textContent='header,aside,.toolbar,#ebLesson > :not(#ebCue):not(#ebCaption){display:none!important} main{display:block!important;min-height:100dvh!important} section{height:100dvh!important} #stage{min-height:0!important;flex:1!important} #ebLesson:not([hidden]){padding:8px!important;max-height:30dvh!important;overflow:auto!important}';document.head.appendChild(style);}}else if(style){style.remove()}return true})()"""
                    web.evaluateJavascript(script){result.success(it=="true")}
                }
                "lessonPosition","lessonReducedMotion","lessonTiming","lessonOptions","lessonGuided" -> {
                    if(!energyBar||!loaded){result.success(false);return@setMethodCallHandler}
                    val method=call.method
                    val encoded=when(method){
                        "lessonPosition" -> (call.arguments as? Number)?.toDouble()?.takeIf{it.isFinite()&&it>=0&&it<=3600000}?.toString()
                        "lessonReducedMotion","lessonGuided" -> (call.arguments as? Boolean)?.toString()
                        "lessonOptions" -> {
                            val raw=call.arguments as? String
                            try {
                                if(raw==null||raw.length>256)null
                                else {
                                    val o=JSONObject(raw)
                                    val keys=setOf("closeup","hidden","left","reduce")
                                    if(o.keys().asSequence().toSet()!=keys||keys.any{o.opt(it) !is Boolean})null
                                    else "JSON.parse("+JSONObject.quote(o.toString())+")"
                                }
                            }catch(_:Exception){null}
                        }
                        "lessonTiming" -> {
                            val raw=call.arguments as? String
                            try {
                                if(raw==null||raw.length>2048)null
                                else {
                                    val o=JSONObject(raw)
                                    val starts=o.optJSONArray("starts");val resets=o.optJSONArray("resets")
                                    val duration=o.opt("duration") as? Number
                                    if(o.keys().asSequence().toSet()!=setOf("duration","starts","resets")||
                                        starts==null||resets==null||starts.length()!=16||resets.length()!=5||
                                        duration==null||!duration.toDouble().isFinite()||duration.toDouble() !in 16.0..3600.0)null
                                    else {
                                        val a=(0 until 16).map{(starts.opt(it) as? Number)?.toDouble()}
                                        val b=(0 until 5).map{(resets.opt(it) as? Number)?.toDouble()}
                                        if(a.any{it==null||!it.isFinite()}||b.any{it==null||!it.isFinite()})null
                                        else "JSON.parse("+JSONObject.quote(o.toString())+")"
                                    }
                                }
                            } catch(_:Exception){null}
                        }
                        else -> null
                    }
                    if(encoded==null){result.error("invalid_lesson_data",null,null);return@setMethodCallHandler}
                    val fixed=when(method){"lessonPosition"->"lessonPosition";"lessonTiming"->"lessonTiming";"lessonOptions"->"lessonOptions";"lessonGuided"->"lessonGuided";else->"lessonReducedMotion"}
                    web.evaluateJavascript("Boolean(window.OCF && window.OCF.$fixed($encoded))"){result.success(it=="true")}
                }
                "snapshot","status" -> {
                    if(!loaded){result.success(null);return@setMethodCallHandler}
                    val method=if(call.method=="snapshot")"snapshot" else "status"
                    web.evaluateJavascript("window.OCF ? JSON.stringify(window.OCF.$method()) : null"){raw ->
                        val value=try{JSONTokener(raw).nextValue() as? String}catch(_:Exception){null}
                        result.success(value)
                    }
                }
                "pause" -> {
                    web.evaluateJavascript("window.OCF && window.OCF.set({play:false})",null)
                    result.success(null)
                }
                "suspend" -> {
                    remote.suspend()
                    web.evaluateJavascript("window.OCF && window.OCF.set({play:false})",null)
                    web.onPause();result.success(null)
                }
                "resume" -> {if(web.visibility==View.VISIBLE)web.onResume();result.success(null)}
                "hide" -> {
                    val hidden=call.arguments as? Boolean
                    if(hidden==null){result.error("invalid_stillwater_data",null,null);return@setMethodCallHandler}
                    if(hidden){
                        web.evaluateJavascript("window.OCF && window.OCF.set({play:false})",null)
                        web.onPause();web.visibility=View.INVISIBLE
                    }else {web.visibility=View.VISIBLE;web.onResume()}
                    result.success(null)
                }
                "manual" -> {
                    web.evaluateJavascript("window.OCF && window.OCF.manual()",null)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        web.loadUrl(VIEW_URL)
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
