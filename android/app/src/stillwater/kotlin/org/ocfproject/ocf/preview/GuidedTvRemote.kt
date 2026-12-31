// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.UiModeManager
import android.content.Context
import android.content.res.Configuration
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.inputmethod.InputMethodManager
import android.webkit.WebView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.json.JSONTokener

/** TV-only trusted host adapter. Web content stays the exact immutable offline
 * renderer; no new network, JavaScript interface, file or arbitrary script path.
 * Host controls use the actual DOM buttons, form inputs and existing picker
 * actions, and provide bounded native camera gestures for the real canvas. */
internal class GuidedTvRemote(
    private val context: Context, private val web: WebView, id: Int,
    messenger: BinaryMessenger, locale: String, private val zoom: Boolean = true, private val ready: () -> Boolean,
) {
    private val tv=(context.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager)
        ?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
    private val channel=MethodChannel(messenger,"org.ocfproject.ocf/guided-tv-remote/$id")
    private var active=false
    private var closed=false
    private var processing=false
    private var generation=0
    private val queue=ArrayDeque<Pair<String,Int>>()
    private val labels=when(locale){
        "es"->listOf("Salir de controles","Girar escena","Puntero de escena","Acercar / alejar","Atrás: controles")
        "pt"->listOf("Sair dos controles","Girar cena","Ponteiro da cena","Aproximar / afastar","Voltar: controles")
        "fr"->listOf("Quitter les commandes","Tourner la scène","Pointeur de scène","Zoom avant / arrière","Retour : commandes")
        "zh"->listOf("退出控制","旋转场景","场景指针","放大 / 缩小","返回控制")
        else->listOf("Exit controls","Rotate scene","Scene pointer","Zoom in / out","Back: controls")
    }
    init {
        if(tv){
            web.isFocusable=false;web.isFocusableInTouchMode=false
            web.setOnKeyListener { _, code, event ->
                if(!active)return@setOnKeyListener false
                val key=when(code){
                    KeyEvent.KEYCODE_DPAD_UP->"up";KeyEvent.KEYCODE_DPAD_DOWN->"down"
                    KeyEvent.KEYCODE_DPAD_LEFT->"left";KeyEvent.KEYCODE_DPAD_RIGHT->"right"
                    KeyEvent.KEYCODE_DPAD_CENTER,KeyEvent.KEYCODE_ENTER,KeyEvent.KEYCODE_NUMPAD_ENTER->"select"
                    KeyEvent.KEYCODE_BACK,KeyEvent.KEYCODE_ESCAPE->"back"
                    else->return@setOnKeyListener false
                }
                if(event.action==KeyEvent.ACTION_DOWN) enqueue(key,event.repeatCount)
                true
            }
        }
        channel.setMethodCallHandler { call,result ->
            if(!tv||closed){result.success(false);return@setMethodCallHandler}
            when(call.method){
                "enter"->{
                    if(!ready()||web.width<2||web.height<2||active){result.success(active);return@setMethodCallHandler}
                    val pass=org.json.JSONArray(labels).toString()
                    val token=++generation
                    web.evaluateJavascript("($GUIDED_TV_SCRIPT)($pass,$zoom)"){raw->
                        if(closed||generation!=token||raw!="true"){result.success(false);return@evaluateJavascript}
                        active=true;web.isFocusable=true;web.isFocusableInTouchMode=true
                        web.requestFocus();result.success(true)
                    }
                }
                "key"->{
                    val args=call.arguments as? Map<*,*>
                    val key=args?.get("key") as? String
                    val repeat=args?.get("repeat") as? Int
                    if(!active||key !in KEYS||repeat==null||repeat !in 0..100){result.success(false);return@setMethodCallHandler}
                    enqueue(key!!,repeat);result.success(true)
                }
                "leave"->{leave();result.success(true)}
                else->result.notImplemented()
            }
        }
    }
    private fun enqueue(key:String,repeat:Int){
        if(!active||closed||key !in KEYS)return
        if((key=="select"||key=="back")&&repeat>0)return
        if(key=="back"){queue.clear();queue.addFirst(key to 0)}
        else if(queue.size<12)queue.addLast(key to repeat.coerceIn(0,100))
        drain()
    }
    private fun drain(){
        if(!active||closed||processing||queue.isEmpty())return
        val (key,repeat)=queue.removeFirst();val token=generation
        processing=true
        web.evaluateJavascript("JSON.stringify(window.OCFGuidedTv && window.OCFGuidedTv.key("+JSONObject.quote(key)+","+repeat+"))"){raw->
            if(closed||token!=generation)return@evaluateJavascript
            processing=false
            try{
                val value=JSONTokener(raw).nextValue() as? String ?: throw IllegalArgumentException()
                val action=JSONObject(value)
                when(action.optString("action")){
                    "exit"->leave()
                    "tap"->gesture(action,false)
                    "drag"->gesture(action,true)
                    "none"->{}
                    else->leave()
                }
            }catch(_:Exception){leave()}
            drain()
        }
    }
    private fun gesture(action:JSONObject,drag:Boolean){
        if(!active||web.width<2||web.height<2)return
        val expected=if(drag)setOf("action","x","y","endX","endY")else setOf("action","x","y")
        if(action.keys().asSequence().toSet()!=expected)return
        fun scalar(key:String):Double?=(action.opt(key) as? Number)?.toDouble()?.takeIf{it.isFinite()&&it in 0.0..1.0}
        val x=scalar("x")?:return;val y=scalar("y")?:return
        val endX=if(drag)scalar("endX")?:return else x
        val endY=if(drag)scalar("endY")?:return else y
        if(drag&&(kotlin.math.abs(x-endX)>.3||kotlin.math.abs(y-endY)>.3))return
        val time=SystemClock.uptimeMillis()
        fun event(type:Int,px:Double,py:Double){
            val e=MotionEvent.obtain(time,SystemClock.uptimeMillis(),type,
                (px*(web.width-1)).toFloat(),(py*(web.height-1)).toFloat(),0)
            e.source=InputDevice.SOURCE_TOUCHSCREEN
            try{web.dispatchTouchEvent(e)}finally{e.recycle()}
        }
        event(MotionEvent.ACTION_DOWN,x,y)
        if(drag)for(i in 1..4)event(MotionEvent.ACTION_MOVE,x+(endX-x)*i/4,y+(endY-y)*i/4)
        event(MotionEvent.ACTION_UP,endX,endY)
    }
    private fun leave(){
        if(!tv||closed)return
        generation++;active=false;processing=false;queue.clear()
        runCatching{web.evaluateJavascript("window.OCFGuidedTv && window.OCFGuidedTv.close()",null)}
        runCatching{(context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager)?.hideSoftInputFromWindow(web.windowToken,0)}
        runCatching{web.clearFocus();web.isFocusableInTouchMode=false;web.isFocusable=false}
        channel.invokeMethod("exit",null)
    }
    fun suspend(){if(tv&&active)leave()}
    fun dispose(){
        if(closed)return
        if(tv&&active)leave()
        closed=true;generation++;queue.clear();if(tv)web.setOnKeyListener(null);channel.setMethodCallHandler(null)
    }
    companion object{private val KEYS=setOf("up","down","left","right","select","back")}
}

/** Static code, injected only while the owner explicitly enters TV controls.
 * Inputs remain the viewer's real enabled controls. Up/Down always leave a
 * slider/select/text field; no DOM control or hidden scroll pane traps focus. */
internal const val GUIDED_TV_SCRIPT = """
(function(labels,allowZoom){
  if(innerWidth<2||innerHeight<2)return false;
  if(window.OCFGuidedTv)window.OCFGuidedTv.close();
  const root=document.createElement('div'), style=document.createElement('style');
  root.id='ocf-tv-remote'; root.style.pointerEvents='none'; root.setAttribute('aria-label',labels[0]);
  style.textContent='#ocf-tv-remote{position:fixed;top:4px;left:4px;z-index:2147483647;display:flex;gap:4px;flex-wrap:wrap;max-width:calc(100vw - 8px);padding:3px;background:#07111c;color:#fff;border:1px solid #b6efff;border-radius:6px}#ocf-tv-remote button{padding:6px;background:#182a39;color:#fff;font-size:14px}html [data-ocf-tv-active]{outline:3px solid #ffde66!important;outline-offset:2px!important}#ocf-tv-pointer{position:fixed;z-index:2147483646;pointer-events:none;width:22px;height:22px;margin:-11px;outline:3px solid #ffde66;border-radius:50%;box-shadow:0 0 0 2px #07111c}';
  document.head.appendChild(style);document.body.appendChild(root);
  const modes=['exit','drag','pointer','zoom'];
  const buttons=modes.map((mode,i)=>{const b=document.createElement('button');b.type='button';b.textContent=labels[i];b.dataset.ocfTvMode=mode;root.appendChild(b);return b;});
  if(!allowZoom)buttons[3].hidden=true;
  let selected=null,mode='controls',pointer=null,px=0,py=0;
  const none=()=>({action:'none'});
  const visible=e=>{if(!e||e.disabled||e.hidden||e.closest('[hidden],[inert],[aria-hidden="true"]'))return false;for(let a=e;a;a=a.parentElement){const s=getComputedStyle(a);if(s.display==='none'||s.visibility==='hidden')return false;}const r=e.getBoundingClientRect();return r.width>0&&r.height>0;};
  const canvas=()=>Array.from(document.querySelectorAll('canvas')).filter(visible).sort((a,b)=>b.clientWidth*b.clientHeight-a.clientWidth*a.clientHeight)[0];
  function choices(){const dialog=Array.from(document.querySelectorAll('dialog[open]')).filter(visible).pop();const scope=dialog||document;return Array.from(scope.querySelectorAll('button,input,select,textarea,a[href],[role="button"],[tabindex]')).filter(e=>visible(e)&&!(e.tagName==='INPUT'&&['hidden','file'].includes(e.type))&&e.tabIndex>=0);}
  function focus(e){if(selected)selected.removeAttribute('data-ocf-tv-active');selected=e;if(!e)return;e.setAttribute('data-ocf-tv-active','');e.focus({preventScroll:true});e.scrollIntoView({block:'nearest',inline:'nearest'});}
  function normal(){mode='controls';if(pointer){pointer.remove();pointer=null;}root.setAttribute('aria-label',labels[0]);focus(buttons[0]);}
  function coords(x,y){return {x:Math.max(0,Math.min(1,x/innerWidth)),y:Math.max(0,Math.min(1,y/innerHeight))};}
  function begin(next){const c=canvas();if(!c)return none();c.scrollIntoView({block:'nearest',inline:'nearest'});const r=c.getBoundingClientRect();px=(Math.max(0,r.left)+Math.min(innerWidth,r.right))/2;py=(Math.max(0,r.top)+Math.min(innerHeight,r.bottom))/2;mode=next;root.setAttribute('aria-label',labels[4]);pointer=document.createElement('div');pointer.id='ocf-tv-pointer';document.body.appendChild(pointer);pointer.style.left=px+'px';pointer.style.top=py+'px';return none();}
  function scene(key){if(key==='back'){normal();return none();}const c=canvas();if(!c){normal();return none();}const r=c.getBoundingClientRect();if(key==='select'){if(mode==='pointer')return {action:'tap',...coords(px,py)};normal();return none();}
    const dx=key==='left'?-1:key==='right'?1:0,dy=key==='up'?-1:key==='down'?1:0;
    if(mode==='zoom'){const delta=(dx||dy)*100;c.dispatchEvent(new WheelEvent('wheel',{deltaY:delta,bubbles:true,cancelable:true}));return none();}
    const left=Math.max(0,r.left)+8,right=Math.min(innerWidth,r.right)-8,top=Math.max(0,r.top)+8,bottom=Math.min(innerHeight,r.bottom)-8;
    if(left>=right||top>=bottom){normal();return none();}
    const x=Math.max(left,Math.min(right,px+dx*Math.max(14,r.width*.08))),y=Math.max(top,Math.min(bottom,py+dy*Math.max(14,r.height*.08)));
    if(mode==='drag'){const start=coords(px,py),end=coords(x,y);return {action:'drag',...start,endX:end.x,endY:end.y};}
    px=x;py=y;pointer.style.left=px+'px';pointer.style.top=py+'px';return none();
  }
  function key(key,repeat){if(mode!=='controls')return scene(key);if(key==='back')return {action:'exit'};const list=choices();if(!list.length)return {action:'exit'};if(!list.includes(selected))focus(list[0]);const e=selected;if(key==='select'){
    if(e.dataset.ocfTvMode){const next=e.dataset.ocfTvMode;return next==='exit'?{action:'exit'}:begin(next);}
    const r=e.getBoundingClientRect();if(r.right<=0||r.bottom<=0||r.left>=innerWidth||r.top>=innerHeight)return none();return {action:'tap',...coords((Math.max(0,r.left)+Math.min(innerWidth,r.right))/2,(Math.max(0,r.top)+Math.min(innerHeight,r.bottom))/2)};
  }
  if((key==='left'||key==='right')&&(e.tagName==='INPUT'&&(e.type==='range'||e.type==='number')||e.tagName==='SELECT')){const dir=key==='left'?-1:1;if(e.tagName==='SELECT'){let i=e.selectedIndex+dir;while(i>=0&&i<e.options.length&&e.options[i].disabled)i+=dir;if(i>=0&&i<e.options.length)e.selectedIndex=i;}else{try{const steps=repeat>5&&e.type==='range'?Math.max(1,Math.ceil((Number(e.max)-Number(e.min))/(Number(e.step)||1)/50)):1;dir<0?e.stepDown(steps):e.stepUp(steps);}catch(_){return none();}}e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}));return none();}
  if((key==='left'||key==='right')&&e.tagName==='INPUT'&&['text','search','password','email','url','tel'].includes(e.type)){try{const next=Math.max(0,Math.min(e.value.length,(e.selectionStart||0)+(key==='left'?-1:1)));e.setSelectionRange(next,next);}catch(_){}return none();}
  const direction=key==='left'||key==='up'?-1:1;const i=list.indexOf(e);focus(list[(i+direction+list.length)%list.length]);return none();}
  window.OCFGuidedTv={key,close:()=>{if(selected)selected.removeAttribute('data-ocf-tv-active');if(pointer)pointer.remove();root.remove();style.remove();delete window.OCFGuidedTv;}};
  focus(buttons[0]);return true;
})
"""
