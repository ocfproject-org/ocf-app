// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.net.http.SslError
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.AtomicFile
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
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import org.json.JSONTokener
import java.io.ByteArrayInputStream
import java.io.File
import java.util.concurrent.Executors

private const val TYPE="org.ocfproject.ocf.labs/light-and-box"
private const val HOST="light-box.ocf.invalid"
private const val PATH="/index.html"
private const val URL="https://$HOST$PATH"
private const val REQUEST=19731
private const val CHUNK=24576
private const val CSP="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'none'; img-src data:; font-src data:; media-src 'none'; worker-src 'none'; object-src 'none'; frame-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"

internal fun registerLightBoxView(engine:FlutterEngine) {
    if(BuildConfig.OCF_MAIN_GUIDED_VISUALS && !BuildConfig.OCF_PRIVATE_LABS)
        if(!engine.plugins.has(LightBoxPlugin::class.java))engine.plugins.add(LightBoxPlugin())
}

private class LightBoxPlugin:FlutterPlugin,ActivityAware,PluginRegistry.ActivityResultListener {
    private var binding:ActivityPluginBinding?=null
    private var callback:((Uri?)->Unit)?=null
    override fun onAttachedToEngine(b:FlutterPlugin.FlutterPluginBinding){
        b.platformViewRegistry.registerViewFactory(TYPE,LightBoxFactory(b.binaryMessenger,this))
    }
    override fun onDetachedFromEngine(b:FlutterPlugin.FlutterPluginBinding){cancel()}
    override fun onAttachedToActivity(b:ActivityPluginBinding){
        binding=b;b.addActivityResultListener(this)
    }
    override fun onReattachedToActivityForConfigChanges(b:ActivityPluginBinding)=onAttachedToActivity(b)
    override fun onDetachedFromActivityForConfigChanges(){
        binding?.removeActivityResultListener(this);binding=null
    }
    override fun onDetachedFromActivity(){
        onDetachedFromActivityForConfigChanges();cancel()
    }
    private fun cancel(){val cb=callback;callback=null;cb?.invoke(null)}
    fun choose(intent:Intent,result:(Uri?)->Unit):Boolean{
        val activity=binding?.activity?:return false
        if(callback!=null)return false
        callback=result
        return try{
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent,REQUEST)
            true
        }catch(_:Exception){callback=null;false}
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?):Boolean{
        if(requestCode!=REQUEST)return false
        val cb=callback?:return false
        callback=null
        cb(if(resultCode==Activity.RESULT_OK)data?.data?.takeIf{it.scheme=="content"} else null)
        return true
    }
}
private class LightBoxFactory(private val messenger:BinaryMessenger,private val picker:LightBoxPlugin):
    PlatformViewFactory(StandardMessageCodec.INSTANCE){
    override fun create(context:Context,id:Int,args:Any?):PlatformView{
        require(context.packageName in setOf("org.ocfproject.ocf", "org.ocfproject.ocf.preview") && BuildConfig.OCF_MAIN_GUIDED_VISUALS)
        val mode=(args as? Map<*,*>)?.get("mode") as? String
        require(mode in setOf("trip","box"))
        val locale=((args as? Map<*,*>)?.get("locale") as? String)?.lowercase()?.take(2)
            ?.takeIf{it in setOf("en","es","pt","fr","zh")} ?: "en"
        return LightBoxView(context,id,messenger,picker,mode!!,locale)
    }
}

@SuppressLint("SetJavaScriptEnabled")
private class LightBoxView(private val context:Context,id:Int,messenger:BinaryMessenger,
    private val picker:LightBoxPlugin,private val mode:String, private val locale:String):PlatformView{
    private val web=WebView(context)
    private val channel=MethodChannel(messenger,"$TYPE/$id")
    private val ui=Handler(Looper.getMainLooper())
    private val io=Executors.newSingleThreadExecutor()
    private val designFile=AtomicFile(File(context.noBackupFilesDir,"stillwater-light-box-v1.json"))
    private var closed=false
    private var failed=false
    private var loaded=false
    private val remote=GuidedTvRemote(context,web,id,messenger,locale,mode=="box"){loaded&&!closed&&!failed}
    private var suspended=false
    private var operation=false
    private var operationCompletion:MethodChannel.Result?=null
    private var pickerActive=false
    private val poll=object:Runnable{
        override fun run(){
            if(closed||failed)return
            if(loaded&&!suspended&&!operation&&mode=="box")
                eval("window.OCFLightBox.takeRequest()"){raw->
                    val command=asString(raw)
                    if(command in setOf("texture","picture","save","restore","import","export"))operate(command!!)
                }
            ui.postDelayed(this,250)
        }
    }
    init{
        web.setBackgroundColor(Color.rgb(7,17,28))
        web.settings.apply{
            javaScriptEnabled=true;domStorageEnabled=false
            allowFileAccess=false;allowContentAccess=false
            @Suppress("DEPRECATION") allowFileAccessFromFileURLs=false
            @Suppress("DEPRECATION") allowUniversalAccessFromFileURLs=false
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
                if(request.method=="GET"&&u.scheme=="https"&&u.host==HOST&&u.port==-1&&u.path==PATH&&
                    u.query==null&&u.fragment==null&&u.userInfo==null&&request.isForMainFrame){
                    return try{
                        WebResourceResponse("text/html","UTF-8",200,"OK",
                            mapOf("Cache-Control" to "no-store","X-Content-Type-Options" to "nosniff",
                                "Content-Security-Policy" to CSP),
                            LightBoxDocumentTitle.localized(
                                context.assets.open("stillwater-light-box/index.html"),
                                mode, locale))
                    }catch(_:Exception){denied()}
                }
                return denied()
            }
            override fun onPageFinished(view:WebView,url:String){
                if(url!=URL||closed||failed)return
                val title=LightBoxDocumentTitle.title(mode,locale)
                eval("(()=>{document.title="+JSONObject.quote(title)+";return Boolean(window.OCFLightBox && window.OCFLightBox.init("+JSONObject.quote(mode)+","+JSONObject.quote(locale)+"))})()"){raw->
                    loaded=raw=="true"
                    if(!loaded)unavailable()
                }
            }
            override fun onReceivedSslError(view:WebView,handler:SslErrorHandler,error:SslError){
                handler.cancel();unavailable()
            }
            override fun onRenderProcessGone(view:WebView,detail:RenderProcessGoneDetail):Boolean{
                remote.suspend()
                failed=true;loaded=false;ui.removeCallbacks(poll)
                completeOperation(false)
                (view.parent as? ViewGroup)?.removeView(view)
                channel.invokeMethod("unavailable",null)
                return true
            }
        }
        web.webChromeClient=object:WebChromeClient(){
            override fun onPermissionRequest(request:PermissionRequest){request.deny()}
            override fun onGeolocationPermissionsShowPrompt(origin:String,callback:android.webkit.GeolocationPermissions.Callback){
                callback.invoke(origin,false,false)
            }
            override fun onShowFileChooser(w:WebView,callback:android.webkit.ValueCallback<Array<Uri>>,
                params:FileChooserParams):Boolean{callback.onReceiveValue(null);return true}
        }
        web.setDownloadListener{_,_,_,_,_->}
        channel.setMethodCallHandler{call,result->
            if(closed||failed){result.error("light_box_unavailable",null,null);return@setMethodCallHandler}
            when(call.method){
                "ready"->if(!loaded)result.success(false)else eval("Boolean(window.OCFLightBox.status().ready)"){
                    result.success(it=="true")
                }
                "status"->if(!loaded)result.success(null)else eval("JSON.stringify(window.OCFLightBox.status())"){raw->
                    val value=try{
                        JSONObject(asString(raw)?:throw IllegalArgumentException()).apply{put("pickerActive",pickerActive)}.toString()
                    }catch(_:Exception){null}
                    result.success(value)
                }
                "duration","position"->{
                    val n=(call.arguments as? Number)?.toDouble()
                    val range=if(call.method=="duration")15.0..3600.0 else 0.0..3600.0
                    if(n==null||!n.isFinite()||n !in range){invalid(result);return@setMethodCallHandler}
                    val fixed=if(call.method=="duration")"duration" else "position"
                    command(fixed,n.toString(),result)
                }
                "loop","motion","presentationFullscreen"->{
                    val b=call.arguments as? Boolean
                    if(b==null){invalid(result);return@setMethodCallHandler}
                    val fixed=when(call.method){"loop"->"loop";"motion"->"motion";else->"presentationFullscreen"}
                    command(fixed,b.toString(),result)
                }
                "step"->{
                    val n=call.arguments as? Int
                    if(n !in setOf(-1,1)){invalid(result);return@setMethodCallHandler}
                    command("step",n.toString(),result)
                }
                "focus"->{
                    val args=call.arguments as? Map<*,*>
                    val level=args?.get("level") as? Int
                    val progress=(args?.get("progress") as? Number)?.toDouble()
                    if(level !in 15..21||progress==null||!progress.isFinite()||progress !in 0.0..1.0){
                        invalid(result);return@setMethodCallHandler
                    }
                    command("focus","$level,$progress",result)
                }
                "play"->if(suspended||operation)result.success(false)else command("play","",result)
                "pause"->command("pause","",result)
                "resetCamera"->command("resetCamera","",result)
                "suspend"->{remote.suspend();suspended=true;eval("window.OCFLightBox && window.OCFLightBox.pause()"){
                    if(suspended&&!closed&&!failed)web.onPause();result.success(true)
                }}
                "resume"->{suspended=false;web.onResume();result.success(true)}
                "saveDesignAndWait","restoreDesignAndWait"->{
                    if(operation||operationCompletion!=null){result.success(false);return@setMethodCallHandler}
                    operationCompletion=result
                    if(!operate(if(call.method=="saveDesignAndWait")"save" else "restore"))
                        completeOperation(false)
                }
                "saveDesign","restoreDesign","exportDesign","importDesign"->{
                    val fixed=when(call.method){"saveDesign"->"save";"restoreDesign"->"restore";"exportDesign"->"export";else->"import"}
                    result.success(operate(fixed))
                }
                else->result.notImplemented()
            }
        }
        web.loadUrl(URL);ui.post(poll)
    }
    private fun unavailable(){
        failed=true;loaded=false;ui.removeCallbacks(poll);completeOperation(false);channel.invokeMethod("unavailable",null)
    }
    private fun invalid(result:MethodChannel.Result)=result.error("invalid_light_box_data",null,null)
    private fun command(method:String,args:String,result:MethodChannel.Result){
        if(!loaded){result.success(false);return}
        eval("Boolean(window.OCFLightBox.$method($args))"){result.success(it=="true")}
    }
    private fun eval(script:String,cb:(String?)->Unit={}){
        if(closed||failed){cb(null);return}
        web.evaluateJavascript(script){raw->cb(if(closed||failed)null else raw)}
    }
    private fun asString(raw:String?):String?=try{JSONTokener(raw?:"null").nextValue() as? String}catch(_:Exception){null}
    private fun active(value:Boolean){
        pickerActive=value;channel.invokeMethod("pickerActive",value)
    }
    private fun completeOperation(ok:Boolean){
        val completion=operationCompletion
        operationCompletion=null
        completion?.success(ok)
    }
    private fun finish(ok:Boolean,message:String){
        if(closed||failed)return
        if(pickerActive)active(false)
        eval("window.OCFLightBox.operationDone("+ok+","+JSONObject.quote(message)+")"){
            operation=false;completeOperation(ok)
        }
    }
    private fun background(work:()->String?,complete:(String?)->Unit){
        io.execute{
            val result=try{work()}catch(_:Exception){null}
            ui.post{if(!closed&&!failed)complete(result)}
        }
    }
    private fun operate(kind:String):Boolean{
        if(!loaded||closed||failed||operation||mode!="box")return false
        operation=true
        eval("window.OCFLightBox.pause()")
        channel.invokeMethod("manual",null)
        when(kind){
            "texture","picture","import"->chooseInput(kind)
            "save","export"->snapshot{spec->
                if(spec==null){finish(false,"design_save_failed");return@snapshot}
                background({if(LightBoxLocalDesign.validDesign(spec))spec else null}){valid->
                    if(valid==null){finish(false,"design_unsupported");return@background}
                    if(kind=="save")saveLocal(valid) else export(valid)
                }
            }
            "restore"->background({
                designFile.openRead().use{LightBoxLocalDesign.readBounded(it,LightBoxLocalDesign.MAX_DESIGN)}
                    .toString(Charsets.UTF_8).takeIf{LightBoxLocalDesign.validDesign(it)}
            }){spec->
                if(spec==null)finish(false,"no_private_design")
                else receive("design",spec,"private_restored")
            }
            else->{finish(false,"unsupported_operation");return false}
        }
        return true
    }
    private fun chooseInput(kind:String){
        val image=kind!="import"
        val intent=Intent(Intent.ACTION_OPEN_DOCUMENT).apply{
            addCategory(Intent.CATEGORY_OPENABLE)
            type=if(image)"image/*" else "application/json"
            if(image)putExtra(Intent.EXTRA_MIME_TYPES,arrayOf("image/jpeg","image/png","image/webp"))
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        active(true)
        if(!picker.choose(intent){uri->
            if(closed||failed)return@choose
            if(uri==null){finish(false,"no_file");return@choose}
            background({
                val cap=if(image)LightBoxLocalDesign.MAX_INPUT_IMAGE else LightBoxLocalDesign.MAX_DESIGN
                val bytes=context.contentResolver.openInputStream(uri)?.use{LightBoxLocalDesign.readBounded(it,cap)}
                    ?:throw IllegalArgumentException()
                if(image)LightBoxLocalDesign.reencode(bytes,if(kind=="texture")1024 else 320)
                else bytes.toString(Charsets.UTF_8).takeIf{LightBoxLocalDesign.validDesign(it)}
            }){data->
                if(data==null)finish(false,"choose_supported")
                else receive(if(image)kind else "design",data,if(image)"picture_loaded" else "design_imported")
            }
        })finish(false,"picker_failed")
    }
    private fun saveLocal(spec:String)=background({
        val stream=designFile.startWrite()
        try{stream.write(spec.toByteArray(Charsets.UTF_8));designFile.finishWrite(stream);""}
        catch(e:Exception){designFile.failWrite(stream);throw e}
    }){if(it!=null)finish(true,"private_saved")else finish(false,"design_save_failed")}
    private fun export(spec:String){
        val intent=Intent(Intent.ACTION_CREATE_DOCUMENT).apply{
            addCategory(Intent.CATEGORY_OPENABLE);type="application/json"
            putExtra(Intent.EXTRA_TITLE,"My-Conversion-Box.json")
            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
        }
        active(true)
        if(!picker.choose(intent){uri->
            if(closed||failed)return@choose
            if(uri==null){finish(false,"no_export");return@choose}
            background({
                context.contentResolver.openOutputStream(uri,"wt")?.use{it.write(spec.toByteArray(Charsets.UTF_8))}
                    ?:throw IllegalArgumentException()
                ""
            }){if(it!=null)finish(true,"exported")else finish(false,"export_failed")}
        })finish(false,"picker_failed")
    }
    private fun snapshot(complete:(String?)->Unit){
        eval("window.OCFLightBox.snapshotDesign()"){raw->
            val length=raw?.toIntOrNull()
            if(length==null||length !in 1..LightBoxLocalDesign.MAX_DESIGN){
                eval("window.OCFLightBox.clearSnapshot()");complete(null);return@eval
            }
            val packed=StringBuilder(length)
            fun next(offset:Int){
                if(offset==length){eval("window.OCFLightBox.clearSnapshot()");complete(packed.toString());return}
                val count=minOf(CHUNK,length-offset)
                eval("window.OCFLightBox.designChunk($offset,$count)"){reply->
                    val chunk=asString(reply)
                    if(chunk==null||chunk.length!=count){
                        eval("window.OCFLightBox.clearSnapshot()");complete(null)
                    }else{packed.append(chunk);next(offset+count)}
                }
            }
            next(0)
        }
    }
    private fun receive(kind:String,data:String,message:String){
        // The callback chunks prevent oversized WebView binder requests.
        eval("Boolean(window.OCFLightBox.receiveStart("+JSONObject.quote(kind)+"))"){raw->
            if(raw!="true"){finish(false,"load_failed");return@eval}
            fun next(offset:Int){
                if(offset==data.length){
                    eval("Boolean(window.OCFLightBox.receiveFinish())"){reply->
                        if(reply=="true")awaitReceive(message,0)else finish(false,"load_failed")
                    };return
                }
                var end=minOf(offset+CHUNK,data.length)
                if(end<data.length&&Character.isHighSurrogate(data[end-1]))end--
                eval("Boolean(window.OCFLightBox.receiveChunk("+JSONObject.quote(data.substring(offset,end))+"))"){reply->
                    if(reply=="true")next(end)else finish(false,"load_failed")
                }
            }
            next(0)
        }
    }
    private fun awaitReceive(message:String,attempt:Int){
        if(closed||failed)return
        eval("window.OCFLightBox.receiveResult()"){reply->
            when(asString(reply)){
                "ok"->finish(true,message)
                "pending"->if(attempt<240)ui.postDelayed({awaitReceive(message,attempt+1)},250)
                    else finish(false,"load_timeout")
                else->finish(false,"load_failed")
            }
        }
    }
    private fun denied()=WebResourceResponse("text/plain","UTF-8",403,"Forbidden",
        mapOf("Cache-Control" to "no-store"),ByteArrayInputStream(ByteArray(0)))
    override fun getView():View=web
    override fun dispose(){
        if(closed)return
        remote.dispose()
        closed=true;completeOperation(false);ui.removeCallbacksAndMessages(null);channel.setMethodCallHandler(null)
        io.shutdownNow()
        if(!failed){web.stopLoading();web.onPause()}
        web.destroy()
    }
}
