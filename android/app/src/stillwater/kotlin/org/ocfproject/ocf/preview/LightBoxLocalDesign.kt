// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.InputStream

internal object LightBoxLocalDesign {
    const val MAX_DESIGN = 16 * 1024 * 1024
    const val MAX_INPUT_IMAGE = 12 * 1024 * 1024
    private const val MAX_PERSONAL = 12
    private val originalSymbols = listOf("thought","concern","distraction","pain","physical","money",
        "work","stress","fear","time","relationship","memory")
    private val currentSymbols = originalSymbols + "expectations"
    private val hex = Regex("^#[a-fA-F0-9]{6}$")
    private val shapeId = Regex("^[a-z][a-z0-9_-]{0,31}$")
    private val symbolKeys = setOf("id","label","color","customLabel")
    private val medallionKeys = symbolKeys + setOf("glyph","image")
    private val objectKeys = medallionKeys + setOf("shape","inscription")
    fun readBounded(input: InputStream, limit: Int): ByteArray {
        val out=ByteArrayOutputStream()
        val buffer=ByteArray(32768)
        while(true) {
            val n=input.read(buffer)
            if(n<0)break
            require(n>0 && out.size()+n<=limit)
            out.write(buffer,0,n)
        }
        require(out.size()>0)
        return out.toByteArray()
    }
    private fun mime(bytes: ByteArray): String? {
        if(bytes.size<12)return null
        fun isAt(i:Int,vararg v:Int)=v.indices.all{bytes[i+it].toInt() and 255 == v[it]}
        return when {
            isAt(0,0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a)->"image/png"
            isAt(0,0xff,0xd8,0xff)->"image/jpeg"
            isAt(0,0x52,0x49,0x46,0x46)&&isAt(8,0x57,0x45,0x42,0x50)->"image/webp"
            else->null
        }
    }
    private fun bounds(bytes: ByteArray): BitmapFactory.Options {
        val type=mime(bytes)?:throw IllegalArgumentException("Unsupported raster")
        val o=BitmapFactory.Options().apply{inJustDecodeBounds=true}
        BitmapFactory.decodeByteArray(bytes,0,bytes.size,o)
        require(o.outMimeType==type && o.outWidth in 1..16384 && o.outHeight in 1..16384 &&
            o.outWidth.toLong()*o.outHeight<=64L*1024*1024)
        return o
    }
    fun reencode(bytes:ByteArray, maximum:Int):String {
        val dimensions=bounds(bytes)
        var sample=1
        while(maxOf(dimensions.outWidth,dimensions.outHeight)/sample>maximum*2)sample*=2
        val options=BitmapFactory.Options().apply{inSampleSize=sample}
        val decoded=BitmapFactory.decodeByteArray(bytes,0,bytes.size,options)
            ?:throw IllegalArgumentException("Unsupported raster")
        var scaled:Bitmap?=null
        try {
            val factor=minOf(1.0,maximum.toDouble()/maxOf(decoded.width,decoded.height))
            val bitmap=if(factor<1)Bitmap.createScaledBitmap(decoded,maxOf(1,(decoded.width*factor).toInt()),
                maxOf(1,(decoded.height*factor).toInt()),true).also{scaled=it} else decoded
            val out=ByteArrayOutputStream()
            @Suppress("DEPRECATION")
            require(bitmap.compress(Bitmap.CompressFormat.WEBP,88,out))
            require(out.size()<=3*1024*1024)
            return "data:image/webp;base64,"+Base64.encodeToString(out.toByteArray(),Base64.NO_WRAP)
        }finally{
            if(scaled!==decoded)scaled?.recycle()
            decoded.recycle()
        }
    }
    private fun picture(value:Any?, maximum:Int):Boolean {
        if(value==null||value==JSONObject.NULL||value=="")return true
        val s=value as? String?:return false
        if(s.length>5_000_000)return false
        val comma=s.indexOf(',')
        if(comma<0||s.substring(0,comma) !in setOf("data:image/webp;base64","data:image/png;base64"))return false
        return try{
            val b=Base64.decode(s.substring(comma+1),Base64.NO_WRAP)
            if(b.size>3*1024*1024||mime(b)!=s.substring(5,s.indexOf(';')))return false
            val o=bounds(b)
            o.outWidth<=maximum&&o.outHeight<=maximum
        }catch(_:Exception){false}
    }
    private fun keys(o:JSONObject)=o.keys().asSequence().toSet()
    private fun color(value:Any?)=value is String&&hex.matches(value)
    fun validDesign(raw: String):Boolean {
        if(raw.length>MAX_DESIGN||raw.toByteArray(Charsets.UTF_8).size>MAX_DESIGN)return false
        return try{
            val o=JSONObject(raw)
            if(keys(o)!=setOf("version","paint","catalog","chosen"))return false
            // In v1, index 12 is the first personal medallion. Validate the
            // original ordering here. The viewer migrates the indices once.
            val version=o.opt("version") as? Int?:return false
            val symbols=when(version){
                1 -> originalSymbols
                2 -> currentSymbols
                else -> return false
            }
            val p=o.optJSONObject("paint")?:return false
            if(keys(p)-setOf("shell","metal","inside","grain","image","title")!=emptySet<String>()||
                !color(p.opt("shell"))||!color(p.opt("metal"))||!color(p.opt("inside"))||
                p.opt("grain") !in setOf("lapis","wood","marble","custom")||
                (p.opt("title") as? String)?.length?.let{it>64}!=false||
                !picture(p.opt("image"),1024)||(p.opt("grain")=="custom"&&((p.opt("image") as? String).isNullOrEmpty())))return false
            val catalog=o.optJSONArray("catalog")?:return false
            if(catalog.length() !in symbols.size..(symbols.size+MAX_PERSONAL))return false
            for(i in 0 until catalog.length()){
                val it=catalog.optJSONObject(i)?:return false
                val allowedKeys=when{
                    i<symbols.size -> symbolKeys
                    version==1 -> medallionKeys
                    else -> objectKeys
                }
                if(!allowedKeys.containsAll(keys(it))||
                    it.opt("id")!=(symbols.getOrNull(i)?:"personal")||
                    (it.opt("label") as? String)?.length !in 1..32||
                    (it.opt("color")!=null&&it.opt("color")!=JSONObject.NULL&&!color(it.opt("color"))))return false
                if(it.has("customLabel")&&it.opt("customLabel") !is Boolean)return false
                if(i>=symbols.size){
                    if((it.opt("glyph") as? String)?.length !in 0..4||!picture(it.opt("image"),320))return false
                    // Accept future shape identifiers as data. Restrict custom
                    // text to the same UTF-16 bounds as the viewer's input.
                    if(it.has("shape")){
                        val shape=it.opt("shape") as? String?:return false
                        if(!shapeId.matches(shape))return false
                    }
                    if(it.has("inscription")){
                        val inscription=it.opt("inscription") as? String?:return false
                        if(inscription.length>32||inscription.any{ch->ch<' '})return false
                    }
                }
            }
            val chosen=o.optJSONArray("chosen")?:return false
            if(chosen.length()>symbols.size)return false
            val indexes=mutableSetOf<Int>()
            for(i in 0 until chosen.length()){
                val index=chosen.opt(i) as? Int?:return false
                if(index !in 0 until catalog.length()||!indexes.add(index))return false
            }
            true
        }catch(_:Exception){false}
    }
}
