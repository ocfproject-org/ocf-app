/** An original Stillwater exercise. All times are local to the visual lesson. */
function createEnergyBar(lesson){
  const {sin,cos,max,min,PI,hypot,pow}=Math, tau=2*PI;
  const limit=t=>max(0,min(1,t));
  const fade=(a,b,t)=>{const x=limit((t-a)/(b-a));return x*x*(3-2*x);};
  const add=(p,q,k=1)=>p.map((x,i)=>x+q[i]*k);
  const mix=(p,q,x)=>p.map((a,i)=>a+(q[i]-a)*x);
  const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x];
  const norm=p=>p.map(x=>x/hypot(...p));
  const rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255);
  const white=[.80,.92,1];
  const noise=i=>{const r=sin(47.57*i+2.8)*8354.22;return r-Math.floor(r);};
  // The shape curves use a reference clock. A translated or longer narration
  // can change the cue boundaries without re-authoring the animation.
  const marks=[0,3,7,11,15,18,23,28,33,38,43,48,57,65,69,74,80];
  const required=['arrive','point','line','form','hold','turn','orange','yellow',
    'green','blue','red','switch','charge','steady','release','float'];
  if(lesson.cues.length!==required.length||lesson.cues[0].start!==0||
    !Number.isFinite(lesson.duration))throw Error('Invalid lesson duration or cue count');
  const end=i=>i+1<lesson.cues.length?lesson.cues[i+1].start:lesson.duration;
  lesson.cues.forEach((c,i)=>{
    if(c.id!==required[i]||!Number.isFinite(c.start)||!(c.start<end(i)))throw Error('Invalid cue '+i);
    if(i>=6&&i<=10&&(!/^#[A-Fa-f0-9]{6}$/.test(c.color)||
       !(c.reset>c.start&&c.reset<end(i))))throw Error('Invalid color reset for '+c.id);
  });
  const cueIndex=t=>lesson.cues.reduce((k,c,i)=>t>=c.start?i:k,0);
  function sample(time,points,frame,hand='right',still=false){
    const elapsed=min(lesson.duration,max(0,time));
    const index=cueIndex(elapsed),cue=lesson.cues[index];
    const alpha=(elapsed-cue.start)/(end(index)-cue.start);
    const t=marks[index]+(marks[index+1]-marks[index])*alpha;
    const side=hand==='left'?1:-1;
    const {leftBody:X,upBody:Y,frontBody:Z}=frame;
    const local=(x,y,z)=>[0,1,2].map(i=>x*X[i]+y*Y[i]+z*Z[i]);
    const seated=frame.pose==='seated';
    const palm=points['body-'+hand+'-palm'].position;
    const outward=seated?Y:Z;
    const seed=add(add(palm,outward,.132),local(0,seated?0:.064,seated?.037:0));
    const grip=add(palm,outward,seated?.034:.032);
    const contact=fade(15,17.8,t),release=fade(69,73.6,t),free=fade(74,79,t);
    const swing=still?0:sin(PI*limit((t-18)/5));
    const settle=still?0:fade(22,25,t)*(1-release)*.003*sin(.57*t);
    let center=mix(seed,grip,contact);
    center=add(center,outward,.06*swing+settle);
    const floatPoint=add(points['chakra-heart'].position,local(.255*side,.013,.326));
    center=mix(center,floatPoint,release);
    center=add(center,local(.185*side,.11,.031),free);
    const angle=(seated?.105:.27)+(still?0:.033*sin(.57*t))+.41*release+.94*free;
    const tilt=angle+.66*sin(PI*2*limit((t-18)/5))*swing;
    const yaw=(seated?.31:.08)+swing*.71;
    const axis=norm(local(cos(tilt)*cos(yaw),-side*sin(tilt),-side*cos(tilt)*sin(yaw)));
    const up=norm(cross(Z,axis)),forward=norm(cross(axis,up));
    const stretch=fade(7,10.5,t),form=fade(11,14.65,t);
    const live=fade(2.45,3.85,t);
    // Three slow fades. The faster phase changes the interior flow, never
    // the entire display luminance. Reduced motion holds the white state.
    const accel=fade(57,65,t);
    const cycles=(t-48)/3;
    const switchLevel=!still&&t>=48&&t<57?.5+.5*cos(cycles*tau):1;
    const power=live*(.035+.965*switchLevel);
    const radius=(.0065-.0050*stretch+.0128*form+.002*accel)*(.71+.29*switchLevel)*live;
    const half=.147*stretch;
    let color=white;
    if(cue.color){
      const rise=min(.73,.4*(cue.reset-cue.start)),fall=min(.7,.55*(end(index)-cue.reset));
      const weight=fade(cue.start,cue.start+rise,elapsed)*(1-fade(cue.reset,cue.reset+fall,elapsed));
      color=mix(white,rgb(cue.color),weight);
    }
    const z=max(0,min(8,t-57));
    const stream=still?0:.22*t+.031*z*z+.496*max(0,t-65);
    const cameraMix=still?0:fade(.4,5,t)*(1-fade(66.5,74,t));
    return {t,index,cue,center,axis,up,forward,half,radius,color,power,live,accel,
            form,stretch,release,stream,still,hand,side,cameraMix,
            start:add(center,axis,-half),end:add(center,axis,half)};
  }
  // Local coordinates are axial distance and the two radial coordinates.
  // These attributes let a single immutable capsule expand from a sphere.
  function mesh(){
    const pos=[],normals=[],faces=[],rings=[];
    const sides=40;
    for(let i=0;i<=10;i++)rings.push([-1,(i-10)*PI/20]);
    rings.push([1,0]);
    for(let i=1;i<=10;i++)rings.push([1,i*PI/20]);
    for(let j=0;j<rings.length;j++){
      const [sign,angle]=rings[j];
      for(let i=0;i<sides;i++){
        const phi=tau*i/sides;
        pos.push(sign,0,0);
        normals.push(sin(angle),cos(angle)*cos(phi),cos(angle)*sin(phi));
        if(j){
          const a=(j-1)*sides+i,b=(j-1)*sides+(i+1)%sides;
          faces.push(a,b,a+sides,b,b+sides,a+sides);
        }
      }
    }
    return {pos:new Float32Array(pos),normal:new Float32Array(normals),faces:new Uint16Array(faces)};
  }
  const vs=`
attribute vec3 pos,normal;
uniform vec3 origin,axis,up,forward;
uniform float radius,halfSpan;
varying vec3 N;
varying float axial;
void main(){
  vec3 n=axis*normal.x+up*normal.y+forward*normal.z;
  N=camera*n;
  axial=pos.x*halfSpan+normal.x*radius;
  gl_Position=project(origin+axis*pos.x*halfSpan+n*radius);
}`;
  const fs=`precision highp float;
varying vec3 N;
varying float axial;
uniform vec3 hue;
uniform float intensity,flow,charge;
void main(){
  vec3 n=normalize(N);
  float face=max(0.,n.z);
  float edge=pow(1.-face,2.);
  float specular=pow(max(dot(n,normalize(vec3(-.15,.52,.84))),0.),15.);
  float ripple=.5+.5*sin(68.*axial-6.2831853*flow+n.y*2.);
  float bands=pow(.5+.5*cos(97.*axial-6.2831853*flow+n.y*4.),4.);
  vec3 base=hue*(.32+.44*face+.13*edge+.105*charge);
  vec3 core=vec3(.36)*pow(face,9.)+.18*specular+vec3(.18*edge);
  vec3 shade=base+core+hue*(.07*ripple+.16*bands)*(1.-.85*charge);
  gl_FragColor=vec4(vec3(.009,.015,.026)+shade*intensity,1.);
}`;
  function filaments(s,line,glow){
    if(s.live<=0)return;
    const {center,axis,up,forward,half,radius,color,power,stream,accel,form,stretch,release}=s;
    const local=(x,y,z)=>add(add(add(center,axis,x),up,y),forward,z);
    const at=(fraction,r,angle)=>local((fraction*2-1)*half,r*cos(angle),r*sin(angle));
    const along=(u)=>add(center,axis,(u*2-1)*half);
    const hue=mix(color,[1,1,1],.42);
    // A small corona remains around the source during the point and line steps.
    glow(center,color,.112,power*(.95-.86*stretch));
    glow(center,hue,.036,power*(1-stretch));
    const count=53;
    for(let i=0;i<count;i++){
      const u=i/(count-1),p=along(u);
      glow(p,color,.090+.084*form+.039*accel,power*stretch*.049);
      glow(p,color,.041+.013*form,power*stretch*.049);
    }
    if(stretch>.04){
      for(const p of [s.start,s.end]){
        glow(p,color,.093,power*.43);
        glow(p,hue,.027,power*.40);
      }
      // Alternating helical filaments braid tightly at full charge.
      for(let j=0;j<10;j++){
        let prev;
        for(let i=0;i<=72;i++){
          const u=i/72,angle=(u*(1.3+accel*.75)+j/10+stream*.24)*tau;
          const r=radius*(1.07+.14*sin(u*8+j*2))+.0015;
          const p=at(u,r,angle);
          if(prev)line(prev,p,j%4===0?hue:color,power*(.095+.08*accel)*form);
          prev=p;
        }
      }
    }
    // Light grains gather, travel down the tube, then blend into the steady core.
    for(let i=0;i<138;i++){
      const u=(noise(i)+stream*(.21+.48*noise(5*i+1)))%1;
      const v=sin(PI*u),a=tau*(noise(i+227)+stream*.09);
      const spread=.006+.019*(1-form)+.012*release;
      const r=radius+spread*pow(noise(i+231),1.8);
      const p=at(u,r,a);
      const intensity=power*v*v*(.16+.4*noise(i+36))*(.25+.75*stretch);
      glow(p,i%3?hue:color,.003+.007*noise(i+510),intensity);
      if(s.t>=57&&s.t<69&&stretch>.95){
        const length=.013+.035*accel;
        line(p,add(p,axis,-min(u*2*half,length)),color,
             intensity*.64*(1-accel)*fade(57,58,s.t));
      }
    }
    // A continuous braid makes the rise in speed visible without strobing.
    const field=fade(57,59.3,s.t)*(1-fade(64.5,67,s.t));
    if(field>0){
      const ice=[.32,.78,1],warm=[1,.78,.49];
      for(let j=0;j<21;j++){
        const angle=tau*j/21;
        function arc(u){
          const radial=radius+(.012+.019*noise(j*5))*sin(PI*u);
          return at(u,radial,angle+tau*(u*1.44-stream*.34));
        }
        let q=arc(0);
        for(let i=1;i<=80;i++){
          const a=i/80,p=arc(a);
          line(q,p,j%6===0?warm:ice,.22*field*pow(sin(PI*a),.5));
          q=p;
        }
        for(let i=0;i<4;i++){
          const a=(i*.25+noise(j*61)+stream*.58)%1;
          glow(arc(a),j%3?ice:warm,.0105,.66*field*sin(PI*a));
        }
      }
    }
    if(release>0){
      for(let j=0;j<7;j++){
        const rate=(j/7+stream*.055)%1;
        const radius=.025+rate*.16;
        for(let i=0;i<68;i++){
          const u=i/68;
          const orbit=k=>local(half*1.1*cos(k*tau),radius*sin(k*tau),.5*radius*cos(k*tau));
          line(orbit(u),orbit(u+1/68),color,.15*release*pow(sin(PI*rate),2));
        }
      }
    }
  }
  return {sample,mesh,vs,fs,filaments,lesson,cueIndex};
}
