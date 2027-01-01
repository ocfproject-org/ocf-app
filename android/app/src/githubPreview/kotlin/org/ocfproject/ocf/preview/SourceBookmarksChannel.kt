// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/** Encrypted aggregate, private preview factory only. No SDK or link processing.
 *  Ordinary builds must never attach this channel. Data stays under noBackupFilesDir.
 */
internal class SourceBookmarksChannel(engine: FlutterEngine, context: Context) : AutoCloseable {
    private val methods=MethodChannel(engine.dartExecutor.binaryMessenger,"ocf/private-audio-source-bookmarks")
    private val store=SourcePrivateStore(context.applicationContext)
    private val queue=Executors.newSingleThreadExecutor()
    private val main=Handler(Looper.getMainLooper())
    private val record="00000000-0000-4000-8000-000000000001"
    private val limit=4*1024*1024
    @Volatile private var closed=false
    init {
        check(Build.VERSION.SDK_INT>=28)
        methods.setMethodCallHandler { call,result ->
            if(closed) {result.error("UNAVAILABLE",null,null);return@setMethodCallHandler}
            if(call.method !in setOf("read","replace","sealBackup","openBackup")) {result.notImplemented();return@setMethodCallHandler}
            val input=call.arguments
            if(call.method=="replace" && (input !is ByteArray || input.size>limit || input.isEmpty())) {
                result.error("INVALID_INPUT",null,null);return@setMethodCallHandler
            }
            val backup=call.method=="sealBackup" || call.method=="openBackup"
            val backupBytes=if(backup) (input as? Map<*,*>)?.get("bytes") as? ByteArray else null
            val password=if(backup) (input as? Map<*,*>)?.get("password") as? String else null
            if(backup && (backupBytes==null || password==null || password.length !in 12..256 ||
                    backupBytes.size !in 1..(limit+52))) {
                result.error("INVALID_INPUT",null,null);return@setMethodCallHandler
            }
            try {
                queue.execute {
                    try {
                        val value=when(call.method) {
                            "read" -> store.read(record)
                            "replace" -> {store.write(record,input as ByteArray);null}
                            else -> {
                                val chars=password!!.toCharArray()
                                try {
                                    if(call.method=="sealBackup") PortableSourceBackupCipher.seal(backupBytes!!,chars)
                                    else PortableSourceBackupCipher.open(backupBytes!!,chars)
                                } finally {chars.fill('\u0000')}
                            }
                        }
                        main.post {if(closed)result.error("UNAVAILABLE",null,null)else result.success(value)}
                    } catch(_:Exception) {main.post{result.error("UNAVAILABLE",null,null)}}
                }
            } catch(_:RejectedExecutionException) {result.error("UNAVAILABLE",null,null)}
        }
    }
    override fun close() {
        closed=true
        methods.setMethodCallHandler(null)
        queue.shutdown()
    }
}
