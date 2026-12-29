// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import java.util.concurrent.Executors

// Only the app-private Paths settings schema, never a WebView URL/path or
// arbitrary script, crosses this explicit Storage Access Framework channel.
private const val CHANNEL="org.ocfproject.ocf.labs/paths-files"
private const val REQUEST=19732
private const val LIMIT=65536
internal fun registerPathsDocuments(engine:FlutterEngine){
    if (!BuildConfig.OCF_MAIN_GUIDED_VISUALS || BuildConfig.OCF_PRIVATE_LABS) return
    if(!engine.plugins.has(PathsDocumentsPlugin::class.java))engine.plugins.add(PathsDocumentsPlugin())
}
private class PathsDocumentsPlugin:FlutterPlugin,ActivityAware,PluginRegistry.ActivityResultListener{
    private data class Pending(val result:MethodChannel.Result,val export:String?)
    private var binding:ActivityPluginBinding?=null
    private var channel:MethodChannel?=null
    private var pending:Pending?=null
    private var context:android.content.Context?=null
    private val worker=Executors.newSingleThreadExecutor()
    private val main=Handler(Looper.getMainLooper())
    override fun onAttachedToEngine(b:FlutterPlugin.FlutterPluginBinding){
        require(b.applicationContext.packageName in setOf("org.ocfproject.ocf", "org.ocfproject.ocf.preview") && BuildConfig.OCF_MAIN_GUIDED_VISUALS)
        context=b.applicationContext
        channel=MethodChannel(b.binaryMessenger,CHANNEL).also{ch->
            ch.setMethodCallHandler{call,result->
                val activity=binding?.activity
                if(activity==null||pending!=null){result.error("paths_picker_unavailable",null,null);return@setMethodCallHandler}
                val export=when(call.method){
                    "import"->null
                    "export"->{
                        val value=call.arguments as? String
                        if(value==null||!validExport(value)){result.error("invalid_paths_map",null,null);return@setMethodCallHandler}
                        value
                    }
                    else->{result.notImplemented();return@setMethodCallHandler}
                }
                val intent=Intent(if(export==null)Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT).apply{
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type="application/json"
                    if(export!=null)putExtra(Intent.EXTRA_TITLE,"OCF-Paths-map.json")
                    addFlags(if(export==null)Intent.FLAG_GRANT_READ_URI_PERMISSION else Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                }
                pending=Pending(result,export)
                try{
                    @Suppress("DEPRECATION")
                    activity.startActivityForResult(intent,REQUEST)
                }catch(_:Exception){pending=null;result.error("paths_picker_unavailable",null,null)}
            }
        }
    }
    private fun validExport(raw:String):Boolean{
        if(raw.toByteArray(Charsets.UTF_8).size>LIMIT)return false
        return try{
            val o=JSONObject(raw)
            if(o.keys().asSequence().toSet()!=setOf("schema","map","off","foreground")||
                o.opt("schema")!="ocf-paths-private-v1"||PathsProtocol.map(o.optJSONObject("map")?.toString())==null)return false
            val off=o.optJSONArray("off")?:return false
            if(off.length()>PathsProtocol.slots.size)return false
            val seen=mutableSetOf<String>()
            for(i in 0 until off.length()){
                val slot=off.opt(i) as? String?:return false
                if(slot !in PathsProtocol.slots||!seen.add(slot))return false
            }
            val foreground=o.optJSONObject("foreground")?:return false
            val choices=setOf("off","saved","surf","beach","forest","meadow","cave","passage","falls","aurora")
            foreground.keys().asSequence().all{it in PathsProtocol.slots&&foreground.opt(it) in choices}
        }catch(_:Exception){false}
    }
    override fun onAttachedToActivity(b:ActivityPluginBinding){binding=b;b.addActivityResultListener(this)}
    override fun onReattachedToActivityForConfigChanges(b:ActivityPluginBinding)=onAttachedToActivity(b)
    override fun onDetachedFromActivityForConfigChanges(){binding?.removeActivityResultListener(this);binding=null}
    override fun onDetachedFromActivity(){
        onDetachedFromActivityForConfigChanges();cancel()
    }
    override fun onDetachedFromEngine(b:FlutterPlugin.FlutterPluginBinding){
        cancel();channel?.setMethodCallHandler(null);channel=null;context=null;worker.shutdownNow()
    }
    private fun cancel(){val p=pending;pending=null;p?.result?.success(if(p.export==null)null else false)}
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?):Boolean{
        if(requestCode!=REQUEST)return false
        val p=pending?:return false
        val uri=data?.data?.takeIf{it.scheme=="content"}
        if(resultCode!=Activity.RESULT_OK||uri==null){cancel();return true}
        val resolver=context?.contentResolver
        if(resolver==null){cancel();return true}
        worker.execute{
            try{
                val value:Any=if(p.export==null){
                    val raw=resolver.openInputStream(uri)?.use{input->
                        val out=ByteArrayOutputStream();val buffer=ByteArray(8192)
                        while(true){
                            val n=input.read(buffer);if(n<0)break
                            require(n>0&&out.size()+n<=LIMIT);out.write(buffer,0,n)
                        }
                        require(out.size()>0);out.toByteArray()
                    }?:throw IllegalArgumentException()
                    Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                        .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(raw)).toString()
                }else{
                    resolver.openOutputStream(uri,"wt")?.use{it.write(p.export.toByteArray(Charsets.UTF_8))}
                        ?:throw IllegalArgumentException()
                    true
                }
                main.post{if(pending===p){pending=null;p.result.success(value)}}
            }catch(_:Exception){
                main.post{if(pending===p){pending=null;p.result.error("paths_document_failed",null,null)}}
            }
        }
        return true
    }
}
