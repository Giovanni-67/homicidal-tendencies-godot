// Offline authoring only. Uses the existing Three.js math/geometry library;
// no downloaded generator/SDK code runs, and the game itself remains Godot.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import os from 'node:os';
import {fileURLToPath,pathToFileURL} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const modulePath=process.env.THREE_MODULE_PATH || path.resolve(root,'../homicidal-tendencies/node_modules/three/build/three.module.js');
const args=process.argv.slice(2), mode=args[0]||'';
if(!['','--prepare-edits','--court-extras','--court-jurors','--court-high-pilot','--court-high-counsel','--portrait-audit','--portrait-trial'].includes(mode))throw Error('Unknown cast command; no output written');
if(mode==='--prepare-edits'&&args.length!==1)throw Error('Unexpected cast build arguments');
const source=path.join(root,'art-source/cast'), shipped=path.join(root,'assets/cast');
let output=shipped;
const meta=JSON.parse(fs.readFileSync(path.join(source,'manifest.json')));
const prepareOnly=process.argv.includes('--prepare-edits');
const profiles=JSON.parse(fs.readFileSync(path.join(source,'profiles.json')));
const portrait=mode.startsWith('--portrait-'), subject=profiles.find(p=>p.id===args[1]);
if(portrait&&!subject)throw Error('Pass one existing cast id: '+profiles.map(p=>p.id).join(', '));
if(mode==='--portrait-audit'){
  if(args.length!==2)throw Error('Usage: --portrait-audit <cast-id>');
  const raw=fs.readFileSync(path.join(shipped,subject.id+'.glb')), doc=JSON.parse(raw.subarray(20,20+raw.readUInt32LE(12)));
  console.log(JSON.stringify({id:subject.id,bytes:raw.length,rigJoints:doc.skins[0].joints.length,clips:doc.animations.map(a=>a.name),
    runtimeBlendTargets:Math.max(0,...doc.meshes.flatMap(m=>m.primitives.map(p=>p.targets?.length||0))),
    authoredMorphs:subject.morphs,availableOfflineMorphs:meta.shapes.morphs.length,sourceExpressionTargets:meta.shapes.morphs.filter(m=>m.name.startsWith('expr/')).length,
    hair:subject.hair||null,hairColor:subject.hairColor||null,browColor:subject.browColor||null,hairScale:subject.hairShape||[1,1,1],hairSweepMm:subject.hairSweepMm||0,hairFringeLiftMm:subject.hairFringeLiftMm||0,hairTempleRecedeMm:subject.hairTempleRecedeMm||0,hairTailCompress:subject.hairTailCompress??1,hat:subject.hat||null,hatBandTint:subject.hatBandTint||null,rimlessGlasses:!!subject.rimlessGlasses,glassesColor:subject.glassesColor||null,cleanPoloCollar:!!subject.cleanPoloCollar},null,2));
  process.exit(0);
}
const T=await import(pathToFileURL(modulePath));
const shape=zlib.gunzipSync(fs.readFileSync(path.join(source,'inputs',meta.shapes.file)));
const N=meta.vertexCount, V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z);
const color=hex=>new T.Color(hex).toArray(), sha=b=>crypto.createHash('sha256').update(b).digest('hex');
if(!portrait)fs.mkdirSync(output,{recursive:true});
const decodedPlanes=new Map();
function plane(bits,offset,count){
	const key=`${bits}/${offset}/${count}`;
	if(decodedPlanes.has(key))return decodedPlanes.get(key);
	const result=new Uint16Array(count),mask=bits===8?255:65535;let previous=0;
	// The data catalogue delta-encodes values before separating byte planes.
	for(let i=0;i<count;i++){const delta=shape[offset+i]|(bits===16?shape[offset+count+i]<<8:0);previous=(previous+delta)&mask;result[i]=previous;}
	decodedPlanes.set(key,result);return result;
}
function plane16(offset,count,i,signed=false){const n=plane(16,offset,count)[i];return signed&&n>32767?n-65536:n;}
function shaped(profile){
  const p=new Float32Array(N*3);
  for(let a=0;a<3;a++)for(let i=0;i<N;i++)p[i*3+a]=meta.shapes.baseMin[a]+plane16(meta.shapes.baseOffset+a*N*2,N,i)*meta.shapes.baseScale[a];
  for(const [name,weight] of Object.entries(profile.morphs)){
    const m=meta.shapes.morphs.find(v=>v.name===name);if(!m)throw Error('Unknown morph '+name);
    for(let i=0;i<m.count;i++){
      const v=plane16(m.offset,m.count,i);if(v>=N)throw Error('Morph outside base mesh');
      for(let a=0;a<3;a++){
        const off=m.offset+2*m.count+a*m.count*(m.bits/8);
        const raw=plane(m.bits,off,m.count)[i];const q=m.bits===8?(raw>127?raw-256:raw):(raw>32767?raw-65536:raw);
        p[v*3+a]+=q*m.scale*weight;
      }
    }
  }
  const ground=meta.groundVerts.reduce((s,i)=>s+p[i*3+1],0)/meta.groundVerts.length;
  let top=-Infinity;for(let i=0;i<13380;i++)top=Math.max(top,p[i*3+1]);
  const scale=profile.height/(top-ground);
  for(let i=0;i<N;i++){p[i*3]*=scale;p[i*3+1]=(p[i*3+1]-ground)*scale;p[i*3+2]*=scale;}
  return p;
}
function glb(rel){
  const b=zlib.gunzipSync(fs.readFileSync(path.join(source,'inputs',rel)));
  if(b.length>8000000||b.toString('ascii',0,4)!=='glTF'||b.readUInt32LE(4)!==2||b.readUInt32LE(8)!==b.length)throw Error('Invalid model');
  const n=b.readUInt32LE(12), g=JSON.parse(b.subarray(20,20+n));
  if(g.buffers.length!==1||g.buffers[0].uri)throw Error('Embedded model data required');
  return {g,b:b.subarray(28+n)};
}
function attr(doc,id){
  const a=doc.g.accessors[id],v=doc.g.bufferViews[a.bufferView];
  const size={SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}[a.type];
  const types={5120:[1,'readInt8',127],5121:[1,'readUInt8',255],5122:[2,'readInt16LE',32767],5123:[2,'readUInt16LE',65535],5125:[4,'readUInt32LE',4294967295],5126:[4,'readFloatLE',1]};
  const [bytes,method,max]=types[a.componentType];const result=new Float32Array(a.count*size),start=(v.byteOffset||0)+(a.byteOffset||0),stride=v.byteStride||size*bytes;
  if(start+(a.count-1)*stride+size*bytes>doc.b.length)throw Error('Accessor outside buffer');
  for(let i=0;i<a.count;i++)for(let j=0;j<size;j++){const value=doc.b[method](start+i*stride+j*bytes);result[i*size+j]=a.normalized?Math.max(-1,value/max):value;}
  return result;
}
const bodySource=glb(meta.body.file), bodyPrimitive=bodySource.g.meshes[0].primitives[0];
const bodyMap=attr(bodySource,bodyPrimitive.attributes._MH), bodyUV=attr(bodySource,bodyPrimitive.attributes.TEXCOORD_0), bodyJ=attr(bodySource,bodyPrimitive.attributes.JOINTS_0), bodyW=attr(bodySource,bodyPrimitive.attributes.WEIGHTS_0), bodyI=attr(bodySource,bodyPrimitive.indices);
const proxyCache=new Map();
const skinEdits=[];
function proxy(id){
  if(proxyCache.has(id))return proxyCache.get(id);
  const record=meta.proxies.find(v=>v.id===id);if(!record)throw Error('Missing proxy '+id);
  const d=glb(record.file),p=d.g.meshes[0].primitives[0],get=k=>attr(d,p.attributes[k]);
  const value={record,refs:get('_REFS'),weights:get('_REFW'),offsets:get('_OFFS'),j:get('_JOINTS'),w:get('_WEIGHTS'),uv:get('TEXCOORD_0'),indices:attr(d,p.indices)};
  proxyCache.set(id,value);return value;
}
const mean=(p,ids)=>{const v=V();for(const i of ids)v.add(V(p[i*3],p[i*3+1],p[i*3+2]));return v.multiplyScalar(1/ids.length);};
function fitted(id,p){
  const q=proxy(id),pos=new Float32Array(q.refs.length),s=q.record.scale.map(([a,b,ref],axis)=>Math.abs(p[a*3+axis]-p[b*3+axis])/ref);
  for(let i=0;i<pos.length/3;i++)for(let a=0;a<3;a++){
    pos[i*3+a]=q.offsets[i*3+a]*s[a];
    for(let k=0;k<3;k++)pos[i*3+a]+=p[q.refs[i*3+k]*3+a]*q.weights[i*3+k];
  }
  return {...q,pos};
}
// Clip fitted garment triangles in bind space, interpolating UVs and skin weights.
// This produces continuous sleeve cuffs and mix-and-match waist seams without
// moving vertices into an unrelated body shape or leaving bare-body holes.
function clipGarment(q, limits){
  const out={...q,pos:[],uv:[],j:[],w:[],indices:[]},unique=new Map();
  const vertex=i=>({p:Array.from(q.pos.subarray(i*3,i*3+3)),uv:Array.from(q.uv.subarray(i*2,i*2+2)),j:Array.from(q.j.subarray(i*4,i*4+4)),w:Array.from(q.w.subarray(i*4,i*4+4))});
  const mix=(a,b,t)=>{
    const influences=new Map();for(const [v,f] of [[a,1-t],[b,t]])for(let k=0;k<4;k++)influences.set(v.j[k],(influences.get(v.j[k])||0)+v.w[k]*f);
    const weights=[...influences].sort((a,b)=>b[1]-a[1]).slice(0,4);while(weights.length<4)weights.push([0,0]);const sum=weights.reduce((a,b)=>a+b[1],0);
    return {p:a.p.map((v,k)=>v+(b.p[k]-v)*t),uv:a.uv.map((v,k)=>v+(b.uv[k]-v)*t),j:weights.map(v=>v[0]),w:weights.map(v=>v[1]/sum)};
  };
  for(let i=0;i<q.indices.length;i+=3){
    let polygon=[0,1,2].map(k=>vertex(q.indices[i+k]));
    for(const [axis,edge,sign] of limits){
      const next=[];
      for(let k=0;k<polygon.length;k++){
        const a=polygon[k],b=polygon[(k+1)%polygon.length],inside=(a.p[axis]-edge)*sign>=0,other=(b.p[axis]-edge)*sign>=0;
        if(inside)next.push(a);
        if(inside!==other)next.push(mix(a,b,(edge-a.p[axis])/(b.p[axis]-a.p[axis])));
      }
      polygon=next;
    }
    for(let k=1;k+1<polygon.length;k++)for(const v of [polygon[0],polygon[k],polygon[k+1]]){
      const key=[...v.p,...v.uv,...v.j,...v.w].map(n=>Math.round(n*1000000)).join('/');
      let id=unique.get(key);if(id===undefined){id=out.pos.length/3;unique.set(key,id);out.pos.push(...v.p);out.uv.push(...v.uv);out.j.push(...v.j);out.w.push(...v.w);}out.indices.push(id);
    }
  }
  for(const key of ['pos','uv','j','w','indices'])out[key]=new Float32Array(out[key]);
  return out;
}
function fabricUV(q){const uv=new Float32Array(q.pos.length/3*2);for(let i=0;i<uv.length/2;i++){uv[i*2]=q.pos[i*3]*2;uv[i*2+1]=q.pos[i*3+1]*2;}return uv;}
function normals(pos,indices){
  const geom=new T.BufferGeometry();geom.setAttribute('position',new T.BufferAttribute(pos,3));geom.setIndex(Array.from(indices));geom.computeVertexNormals();return geom.getAttribute('normal').array;
}
function tuckShoeUpper(shoe,trousers,profile){
  const out=new Float32Array(shoe.pos),begin=profile.height*.060,full=profile.height*.075,margin=.012;
  const legs={};
  for(const sign of [-1,1]){
    const triangles=[];for(let i=0;i<trousers.indices.length;i+=3){
      const tri=[0,1,2].map(k=>{const j=trousers.indices[i+k]*3;return Array.from(trousers.pos.subarray(j,j+3))});
      if(tri.some(v=>v[0]*sign<=0)||Math.max(...tri.map(v=>v[1]))<begin||Math.min(...tri.map(v=>v[1]))>profile.height*.15)continue;
      triangles.push(tri);
    }
    legs[sign]=triangles;
  }
  let changed=0,peak=0;
  const cross=(ax,az,bx,bz)=>ax*bz-az*bx;
  for(let i=0;i<out.length;i+=3){
    const [x,y,z]=out.subarray(i,i+3);if(y<=begin)continue;
    const segments=[];
    for(const tri of legs[Math.sign(x)||1]){
      const hits=[];
      for(let k=0;k<3;k++){
        const a=tri[k],b=tri[(k+1)%3],ay=a[1]-y,by=b[1]-y;
        if((ay<=0&&by>0)||(by<=0&&ay>0)){
          const t=ay/(ay-by);hits.push([a[0]+(b[0]-a[0])*t,a[2]+(b[2]-a[2])*t]);
        }
      }
      if(hits.length===2)segments.push(hits);
    }
    if(!segments.length)continue;
    const pts=segments.flat(),cx=(Math.min(...pts.map(v=>v[0]))+Math.max(...pts.map(v=>v[0])))*.5,
      cz=(Math.min(...pts.map(v=>v[1]))+Math.max(...pts.map(v=>v[1])))*.5;
    const radius=Math.hypot(x-cx,z-cz);if(radius<1e-8)continue;
    const dx=(x-cx)/radius,dz=(z-cz)/radius;
    let hit=Infinity;
    for(const [a,b] of segments){
      const ex=b[0]-a[0],ez=b[1]-a[1],ax=a[0]-cx,az=a[1]-cz,den=cross(dx,dz,ex,ez);
      if(Math.abs(den)<1e-10)continue;
      const r=cross(ax,az,ex,ez)/den,t=cross(ax,az,dx,dz)/den;
      if(r>0&&t>=0&&t<=1)hit=Math.min(hit,r);
    }
    if(!Number.isFinite(hit))continue;
    const t=Math.min(1,(y-begin)/(full-begin)),smooth=t*t*(3-2*t),move=Math.max(0,radius-Math.max(.012,hit-margin))*smooth;
    if(move<=1e-7)continue;
    out[i]=x-dx*move;out[i+2]=z-dz*move;changed++;peak=Math.max(peak,move);
  }
  const oldN=normals(shoe.pos,shoe.indices),newN=normals(out,shoe.indices);
  for(let i=0;i<out.length;i+=3)if(out[i+1]<=begin)newN.set(oldN.subarray(i,i+3),i);
  // Reproducible fit must leave soles planted and touch only a bounded upper region.
  if(!changed||peak>.016||profile.outfit!=='male_casualsuit01'||profile.shoes!=='shoes02')throw Error('Unsupported or excessive shoe-upper fit: '+profile.id);
  for(let i=0;i<out.length;i+=3){
    if(out[i+1]!==shoe.pos[i+1]||Math.hypot(out[i]-shoe.pos[i],out[i+2]-shoe.pos[i+2])>.016)throw Error('Shoe fit changed planted height or exceeded limit');
    if(out[i+1]<=begin&&[0,1,2].some(k=>out[i+k]!==shoe.pos[i+k]||newN[i+k]!==oldN[i+k]))throw Error('Shoe fit changed sole geometry');
  }
  console.log(JSON.stringify({cuffFit:profile.id,changed,peakMm:peak*1000,preserveUntil:begin,marginMm:margin*1000}));
  return {...shoe,pos:out,normal:newN};
}
function indices(values){let max=0;for(const value of values)max=Math.max(max,value);return max>65535?new Uint32Array(values):new Uint16Array(values);}
function part(pos,uv,j,w,index,material,normal){
  const weights=new Float32Array(w);for(let i=0;i<w.length;i+=4){const sum=w[i]+w[i+1]+w[i+2]+w[i+3]||1;for(let k=0;k<4;k++)weights[i+k]/=sum;}
  return {pos,uv,j:new Uint16Array(j),w:weights,index:indices(index),normal:normal||normals(pos,index),material};
}
function material(name,texture,tint='#ffffff',alpha=false){return {name,pbrMetallicRoughness:{baseColorFactor:[...color(tint),1],metallicFactor:0,roughnessFactor:name==='eyes'?.25:.82},...(texture?{texture:path.basename(texture,'.webp')+'.png'}:{}),...(alpha?{alphaMode:'MASK',alphaCutoff:.32,doubleSided:true}:{} )};}
function rigidGeometry(geometry,transform,bone,mat){
  geometry.applyMatrix4(transform);if(!geometry.index)geometry=geometry.toNonIndexed();
  const pos=geometry.getAttribute('position').array,uv=geometry.getAttribute('uv')?.array||new Float32Array(pos.length/3*2),j=new Uint16Array(pos.length/3*4),w=new Float32Array(j.length);
  for(let i=0;i<j.length;i+=4){j[i]=bone;w[i]=1;}
  return part(pos,uv,j,w,geometry.index?.array||Uint16Array.from({length:pos.length/3},(_,i)=>i),mat);
}
const matrix=(pos,scale=V(1,1,1))=>new T.Matrix4().compose(pos,new T.Quaternion(),scale);
function makeRig(p){
  const world=meta.bones.map(b=>{const h=mean(p,b.head),dir=mean(p,b.tail).sub(h).normalize();return new T.Matrix4().compose(h,new T.Quaternion().setFromUnitVectors(V(0,1,0),dir),V(1,1,1));});
  const local=world.map((m,i)=>meta.bones[i].parent<0?m.clone():world[meta.bones[i].parent].clone().invert().multiply(m));
  return {world,local};
}
function poses(rig,profile,time,walk=false,activity="Idle"){
  const wave=Math.sin(time*Math.PI*2),breath=Math.sin(time*Math.PI/2+profile.phase);
  return meta.bones.map((b,i)=>{
    const pos=V(),q=new T.Quaternion(),scale=V();rig.local[i].decompose(pos,q,scale);
    let axis=null,angle=0;const side=b.name.includes('Left')?1:-1;
    if(/:(Left|Right)Arm$/.test(b.name)){axis=V(0,0,1);angle=-side*profile.arm;}
    if(/:(Left|Right)ForeArm$/.test(b.name)){axis=V(1,0,0);angle=profile.elbow+(walk?Math.max(0,wave*side)*.3:breath*.015);}
    if(walk&&/:(Left|Right)UpLeg$/.test(b.name)){axis=V(1,0,0);angle=side*wave*.40;}
    if(walk&&/:(Left|Right)Leg$/.test(b.name)){axis=V(1,0,0);angle=-Math.max(0,side*wave)*.50;}
    if(activity==="Review"&&/:(Left|Right)ForeArm$/.test(b.name)){axis=V(1,0,0);angle=-1.08+breath*.025;}
    if(activity==="Work"&&/:(Left|Right)ForeArm$/.test(b.name)){axis=V(1,0,0);angle=-.85+wave*.045;}
    if(activity==="Talk"&&/:(Left|Right)ForeArm$/.test(b.name)){axis=V(1,0,0);angle=-.25+(side===1?breath*.1:0);}
    if(axis){
      const parentQ=new T.Quaternion();if(b.parent>=0)rig.world[b.parent].decompose(V(),parentQ,V());
      const extra=parentQ.clone().invert().multiply(new T.Quaternion().setFromAxisAngle(axis,angle)).multiply(parentQ);
      q.premultiply(extra);
    }
    if(walk&&/:(Left|Right)Arm$/.test(b.name))q.multiply(new T.Quaternion().setFromAxisAngle(V(1,0,0),-side*wave*.22));
    if(b.name.endsWith(':Spine1'))q.multiply(new T.Quaternion().setFromAxisAngle(V(1,0,0),profile.id==='masuka'?.035:0));
    if(b.name.endsWith(':Head'))q.multiply(new T.Quaternion().setFromAxisAngle(V(0,1,0),breath*.018));
    return {translation:pos.toArray(),rotation:q.toArray(),scale:scale.toArray()};
  });
}
function generate(profile, writer=write){
  const p=shaped(profile),rig=makeRig(p),parts=[],outfit=fitted(profile.outfit,p),eye=fitted('high-poly',p),shoes=fitted(profile.shoes||'shoes02',p),lower=fitted(profile.lowerOutfit||profile.outfit,p);
  const hidden=new Set();for(const [a,b] of outfit.record.deleteVerts||[])for(let i=a;i<=b;i++)hidden.add(i);
  for(const [a,b] of lower.record.deleteVerts||[])for(let i=a;i<=b;i++)hidden.add(i);
  for(const [a,b] of shoes.record.deleteVerts||[])for(let i=a;i<=b;i++)hidden.add(i);
  const pos=new Float32Array(bodyMap.length*3);for(let i=0;i<bodyMap.length;i++)pos.set(p.subarray(bodyMap[i]*3,bodyMap[i]*3+3),i*3);
  let longest=0;for(let i=0;i<bodyI.length;i+=3)for(let k=0;k<3;k++){const a=bodyI[i+k]*3,b=bodyI[i+(k+1)%3]*3;longest=Math.max(longest,Math.hypot(pos[a]-pos[b],pos[a+1]-pos[b+1],pos[a+2]-pos[b+2]));}
  if(longest>.2)throw Error('Decoded body topology is discontinuous: '+longest);
  const sleeveEnd=profile.shortSleeve?profile.height*profile.shortSleeve:Infinity;
  const covered=v=>hidden.has(bodyMap[v])&&!(profile.shortSleeve&&Math.abs(pos[v*3])>sleeveEnd-.012);
  const visible=[];for(let i=0;i<bodyI.length;i+=3)if(![0,1,2].some(k=>covered(bodyI[i+k])))visible.push(bodyI[i],bodyI[i+1],bodyI[i+2]);
  const paintSkin=profile.beard||profile.scalpClean||profile.id==='doakes'||profile.id==='masuka';
  parts.push(part(pos,bodyUV,bodyJ,bodyW,visible,material('skin',(paintSkin?profile.id+'_skin':profile.skin)+'.webp',profile.skinTint||'#ffffff')));
  if(profile.blinkTarget){
    // Opt-in per reviewed cast profile: bilateral pinned eyelid-closure
    // targets on the fitted skin only. Preserve rest geometry and rig,
    // combine deltas into one named target with a neutral default.
    const variant=structuredClone(profile);
    variant.morphs['expr/eye-left-closure']=1;
    variant.morphs['expr/eye-right-closure']=1;
    const closed=shaped(variant),closedPos=new Float32Array(pos.length),delta=new Float32Array(pos.length);
    let affected=0,max=0,lo=[Infinity,Infinity,Infinity],hi=[-Infinity,-Infinity,-Infinity];
    for(let i=0;i<bodyMap.length;i++){
      closedPos.set(closed.subarray(bodyMap[i]*3,bodyMap[i]*3+3),i*3);
      const k=i*3;for(let a=0;a<3;a++)delta[k+a]=closedPos[k+a]-pos[k+a];
      const d=Math.hypot(delta[k],delta[k+1],delta[k+2]);
      if(d>1e-7){affected++;max=Math.max(max,d);for(let a=0;a<3;a++){lo[a]=Math.min(lo[a],pos[k+a]);hi[a]=Math.max(hi[a],pos[k+a]);}}
    }
    if(!affected||max>.02||lo[1]<profile.height*.9||Math.max(Math.abs(lo[0]),Math.abs(hi[0]))>.10)throw Error('Blink morph is not localized to the fitted eye region');
    const normal=normals(closedPos,visible),diffNormal=new Float32Array(normal.length);
    for(let i=0;i<normal.length;i++)diffNormal[i]=normal[i]-parts[0].normal[i];
    parts[0].blink={delta,diffNormal};
  }
  if(profile.suit||profile.dress){
    parts.push(part(outfit.pos,profile.pattern?fabricUV(outfit):outfit.uv,outfit.j,outfit.w,outfit.indices,material(profile.suit?'formal-suit':'dress',profile.pattern?profile.pattern+'.webp':profile.whiteTop?outfit.record.texture.replace('.webp','_white.webp'):outfit.record.texture,'#ffffff')));
  }else{
    const waist=profile.height*.56;
    const top=clipGarment(outfit,[[1,waist-.015,1],...(profile.shortSleeve?[[0,-sleeveEnd,1],[0,sleeveEnd,-1]]:[])]);
    const pants=clipGarment(lower,[[1,waist,-1]]);
    parts.push(part(top.pos,profile.pattern?fabricUV(top):top.uv,top.j,top.w,top.indices,material('shirt',profile.pattern?profile.pattern+'.webp':profile.whiteTop?outfit.record.texture.replace('.webp','_white.webp'):outfit.record.texture,profile.pattern?'#ffffff':profile.shirt)));
    parts.push(part(pants.pos,profile.pantsLight?fabricUV(pants):pants.uv,pants.j,pants.w,pants.indices,material('trousers',profile.pantsLight?'fabric_stone.webp':lower.record.texture,profile.pants)));
  }
  const attach=(id,mat)=>{const q=fitted(id,p);parts.push(part(q.pos,q.uv,q.j,q.w,q.indices,mat||material(id,q.record.texture,'#ffffff',q.record.transparent)));return q;};
  const eyesMaterial=material('eyes',(profile.eyes||'brown')+'.webp','#ffffff',true);eyesMaterial.alphaMode='BLEND';
  attach('high-poly',eyesMaterial);
  const brow=profile.id==='debra'?'eyebrow003':'eyebrow002';attach(brow,material('eyebrows',proxy(brow).record.texture,profile.browColor||profile.hairColor||'#514436',true));
  if(profile.trouserShoeFit){
    const q=tuckShoeUpper(shoes,lower,profile);
    parts.push(part(q.pos,q.uv,q.j,q.w,q.indices,material('shoes',q.record.texture,'#55504b'),q.normal));
  }else attach(profile.shoes||'shoes02',material('shoes',shoes.record.texture,'#55504b'));
  if(profile.hair){
    const hair=fitted(profile.hair,p);let index=hair.indices;
    if(profile.hairShape)for(let i=0;i<hair.pos.length;i+=3){hair.pos[i]*=profile.hairShape[0];hair.pos[i+1]=profile.height*.94+(hair.pos[i+1]-profile.height*.94)*profile.hairShape[1];hair.pos[i+2]*=profile.hairShape[2];}
    // Long hair proxy lengths are editable independently of the scalp fit.
    // Compress only the hanging portion below jaw/neck; preserve its texture,
    // vertex skinning and the fitted head/part mesh.
    if(profile.hairTailCompress!==undefined){
      const anchor=profile.height*.86,factor=profile.hairTailCompress;
      const upper=meta.bones.findIndex(b=>b.name.endsWith(':Spine2'));
      const low=new Set(meta.bones.map((b,i)=>/:(Hips|Spine|Spine1|LeftUpLeg|RightUpLeg|LeftLeg|RightLeg)$/.test(b.name)?i:-1).filter(i=>i>=0));
      // Sample the fitted shirt's rear envelope in its bind pose. The
      // compressed tail should follow the upper back, not retain the old
      // waist-level depth or break through the garment.
      const rearTriangles=[];
      if(factor<.85)for(let k=0;k<outfit.indices.length;k+=3){
        const [a,b,c]=Array.from(outfit.indices.subarray(k,k+3),i=>i*3);
        const ax=outfit.pos[a],ay=outfit.pos[a+1],az=outfit.pos[a+2],bx=outfit.pos[b],by=outfit.pos[b+1],bz=outfit.pos[b+2],cx=outfit.pos[c],cy=outfit.pos[c+1],cz=outfit.pos[c+2];
        if(Math.max(ay,by,cy)<profile.height*.69||Math.min(ay,by,cy)>anchor||Math.min(az,bz,cz)>-.02)continue;
        const den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy);
        if(Math.abs(den)>1e-9)rearTriangles.push([ax,ay,az,bx,by,bz,cx,cy,cz,den]);
      }
      const rearAt=(x,y)=>{
        let rear=Infinity;
        for(const [ax,ay,az,bx,by,bz,cx,cy,cz,den] of rearTriangles){
          const u=((by-cy)*(x-cx)+(cx-bx)*(y-cy))/den,v=((cy-ay)*(x-cx)+(ax-cx)*(y-cy))/den,w=1-u-v;
          if(u>=0&&v>=0&&w>=0)rear=Math.min(rear,u*az+v*bz+w*cz);
        }
        return rear;
      };
      // Fitted waist-length hair can carry hip/thigh/lower-spine weights.
      // Once the ends sit at the shoulder, those joints must stop driving them.
      hair.j=new Float32Array(hair.j);hair.w=new Float32Array(hair.w);
      for(let i=0;i<hair.pos.length;i+=3){
        const d=anchor-hair.pos[i+1];if(d<=0)continue;
        const t=Math.min(1,d/.06),smooth=t*t*(3-2*t);
        hair.pos[i+1]+=d*(1-factor)*smooth;
        if(factor<.85){
          if(hair.pos[i+2]<-.02){
            const rear=rearAt(hair.pos[i],hair.pos[i+1]);
            const depth=hair.pos[i+2],cap=-profile.height*(.044+.018*Math.min(1,(anchor-hair.pos[i+1])/.15));
            // Gradually taper the old swept-back width even between garment
            // triangles, but never move the fitted hair inside a sampled shirt.
            const target=Number.isFinite(rear)?Math.min(rear-.004,Math.max(cap,rear-.027,depth)):Math.max(cap,depth);
            hair.pos[i+2]=depth+(target-depth)*smooth;
          }
          const start=i/3*4,weights=new Map();
          for(let k=0;k<4;k++){
            const j=hair.j[start+k],w=hair.w[start+k],joint=low.has(j)?upper:j;
            if(w>0)weights.set(joint,(weights.get(joint)||0)+w);
          }
          const entries=[...weights.entries()].sort((a,b)=>b[1]-a[1]);
          for(let k=0;k<4;k++){hair.j[start+k]=entries[k]?.[0]||0;hair.w[start+k]=entries[k]?.[1]||0;}
        }
      }
    }
    // Signed model-space sweep in mm. Keep nape/ear roots anchored; deform the
    // upper front of the existing hair cards together (no new cards or textures).
    if(profile.hairSweepMm||profile.hairFringeLiftMm){
      let ymin=Infinity,ymax=-Infinity,zmin=Infinity,zmax=-Infinity,xmax=0;
      for(let i=0;i<hair.pos.length;i+=3){const [x,y,z]=hair.pos.subarray(i,i+3);
        ymin=Math.min(ymin,y);ymax=Math.max(ymax,y);zmin=Math.min(zmin,z);zmax=Math.max(zmax,z);xmax=Math.max(xmax,Math.abs(x));}
      const ease=t=>{t=Math.max(0,Math.min(1,t));return t*t*(3-2*t);};
      const sweep=(profile.hairSweepMm||0)/1000, lift=(profile.hairFringeLiftMm||0)/1000;
      for(let i=0;i<hair.pos.length;i+=3){const [x,y,z]=hair.pos.subarray(i,i+3);
        const mask=ease(((y-ymin)/(ymax-ymin||1)-.40)/.34)*ease(((z-zmin)/(zmax-zmin||1)-.38)/.38);
        const lateral=x/(xmax||1), edge=1-ease((Math.abs(lateral)-.55)/.45);
        hair.pos[i]+=sweep*mask*edge;
        hair.pos[i+1]-=sweep*lateral*.9*mask*edge;
        // Lift the hanging front fringe without moving the temples, nape, or crown.
        const yn=(y-ymin)/(ymax-ymin||1), zn=(z-zmin)/(zmax-zmin||1);
        const fringe=ease((zn-.58)/.26)*ease((yn-.17)/.24)*(1-ease((yn-.64)/.29))*(1-ease((Math.abs(lateral)-.70)/.30));
        hair.pos[i+1]+=lift*fringe;
      }
    }
    if(profile.recedingHair){const kept=[];for(let i=0;i<index.length;i+=3){const ids=[index[i],index[i+1],index[i+2]],x=ids.reduce((s,v)=>s+Math.abs(hair.pos[v*3]),0)/3,y=ids.reduce((s,v)=>s+hair.pos[v*3+1],0)/3,z=ids.reduce((s,v)=>s+hair.pos[v*3+2],0)/3;if(!(x<.045&&z>.10&&y<profile.height-.08))kept.push(...ids);}index=new Float32Array(kept);}
    // Raise the front temples while retaining the central hairline, ear roots
    // and rear crown. Pull toward the curved scalp rather than opening a hole.
    if(profile.hairTempleRecedeMm){
      const t=profile.hairTempleRecedeMm/1000,ease=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x);};
      let ymin=Infinity,ymax=-Infinity,zmin=Infinity,zmax=-Infinity,xmax=0;
      for(let i=0;i<hair.pos.length;i+=3){const [x,y,z]=hair.pos.subarray(i,i+3);
        ymin=Math.min(ymin,y);ymax=Math.max(ymax,y);zmin=Math.min(zmin,z);zmax=Math.max(zmax,z);xmax=Math.max(xmax,Math.abs(x));}
      for(let i=0;i<hair.pos.length;i+=3){const [x,y,z]=hair.pos.subarray(i,i+3);
        const nx=Math.abs(x)/(xmax||1),ny=(y-ymin)/(ymax-ymin||1),nz=(z-zmin)/(zmax-zmin||1);
        const mask=ease((nx-.18)/.36)*(1-ease((nx-.79)/.21))*ease((nz-.56)/.27)*ease((ny-.36)/.22)*(1-ease((ny-.73)/.23));
        hair.pos[i]+=Math.sign(x)*t*.16*mask;
        hair.pos[i+1]+=t*mask;
        hair.pos[i+2]-=t*.40*mask;
      }
    }
    parts.push(part(hair.pos,hair.uv,hair.j,hair.w,index,material('hair',hair.record.texture,profile.hairColor,true)));
  }
  if(profile.hat){
    const hat=fitted(profile.hat,p);if(profile.hatShape)for(let i=0;i<hat.pos.length;i+=3){hat.pos[i]*=profile.hatShape[0];hat.pos[i+2]*=profile.hatShape[2];}
    const mat=material('hat',hat.record.texture,profile.hatColor||'#ffffff');
    if(profile.hatBandTint){
      // Color an actual strip of the fitted crown, not a second floating hat
      // or ribbon. Split existing triangles at the two band edges, retaining
      // UVs and skinned weights, then put all sections in one hat mesh.
      let ymin=Infinity,ymax=-Infinity;
      for(let i=1;i<hat.pos.length;i+=3){ymin=Math.min(ymin,hat.pos[i]);ymax=Math.max(ymax,hat.pos[i]);}
      const lo=ymin+(ymax-ymin)*.22,hi=ymin+(ymax-ymin)*.43;
      const sections=[clipGarment(hat,[[1,lo,-1]]),clipGarment(hat,[[1,lo,1],[1,hi,-1]]),clipGarment(hat,[[1,hi,1]])];
      const pos=[],uv=[],j=[],w=[],idx=[],normal=[],tints=[],band=color(profile.hatBandTint);
      for(let k=0;k<sections.length;k++){
        const q=sections[k],start=pos.length/3;
        pos.push(...q.pos);uv.push(...q.uv);j.push(...q.j);w.push(...q.w);
        for(const i of q.indices)idx.push(i+start);
        normal.push(...normals(q.pos,q.indices));
        const tint=k===1?band:[1,1,1];for(let i=0;i<q.pos.length/3;i++)tints.push(...tint);
      }
      const q=part(new Float32Array(pos),new Float32Array(uv),new Float32Array(j),new Float32Array(w),idx,mat,new Float32Array(normal));
      q.colors=new Float32Array(tints);parts.push(q);
    }else{
      parts.push(part(hat.pos,hat.uv,hat.j,hat.w,hat.indices,mat));
    }
  }
  const head=meta.bones.findIndex(b=>b.name.endsWith(':Head')),chest=meta.bones.findIndex(b=>b.name.endsWith(':Spine2'));
  const eyecenter=V();let en=0;for(let i=0;i<eye.pos.length;i+=3){eyecenter.add(V(eye.pos[i],eye.pos[i+1],eye.pos[i+2]));en++;}eyecenter.multiplyScalar(1/en);
  if(paintSkin){
    const triangles=[];
    for(let i=0;i<bodyI.length;i+=3){const tri=[bodyI[i],bodyI[i+1],bodyI[i+2]];if(tri.every(v=>pos[v*3+1]>eyecenter.y-.19))triangles.push(tri.flatMap(v=>[bodyUV[v*2],bodyUV[v*2+1],pos[v*3],pos[v*3+1],pos[v*3+2]]));}
    skinEdits.push({id:profile.id,source:profile.skin+'.png',eye:eyecenter.toArray(),bald:!!profile.scalpClean||(!profile.hair&&!profile.hat),beard:!!profile.beard,stubble:!!profile.stubble,triangles});
  }
  const face=[];for(let i=0;i<pos.length;i+=3)if(pos[i+1]>eyecenter.y-.19&&pos[i+1]<eyecenter.y+.10&&pos[i+2]>eyecenter.z-.02)face.push(V(pos[i],pos[i+1],pos[i+2]));
  function front(x,y){let best=Infinity,z=eyecenter.z;for(const v of face){const d=(v.x-x)**2+(v.y-y)**2;if(d<best){best=d;z=v.z;}}return z+.002;}
  if(profile.glasses){
    const dark=material('glasses-frame',null,profile.glassesColor||'#39332c');dark.pbrMetallicRoughness.metallicFactor=.55;
    const z=front(.035,eyecenter.y)+.012;
    for(const sign of [-1,1]){
      if(profile.rimlessGlasses){
        // Fine lens edge, small rounded-rectangle silhouette, no opaque lenses.
        // All parts stay head-bound and use the same existing optical material.
        const points=[];for(let i=0;i<32;i++){
          const a=i*Math.PI/16,c=Math.cos(a),s=Math.sin(a);
          points.push(V(sign*.032+Math.sign(c)*.0245*Math.pow(Math.abs(c),.64),
            eyecenter.y+Math.sign(s)*.0127*Math.pow(Math.abs(s),.64),z));
        }
        const rim=new T.CatmullRomCurve3(points,true,'centripetal');
        parts.push(rigidGeometry(new T.TubeGeometry(rim,32,.00055,6,true),new T.Matrix4(),head,dark));
      }else{
        parts.push(rigidGeometry(new T.TorusGeometry(1,.05,6,32),matrix(V(sign*.034,eyecenter.y,z),V(.031,.020,.016).multiplyScalar(profile.glassesScale||1)),head,dark));
      }
      let temple;
      if(profile.rimlessGlasses){
        // Locate the fitted ear rather than leaving the thin temple floating
        // in front of it. Sample the lateral head/ear in the fitted eye band.
        let ear=V(sign*.084,eyecenter.y,z-.118);
        for(let i=0;i<pos.length;i+=3){const x=pos[i],y=pos[i+1],depth=pos[i+2];
          if(sign*x>sign*ear.x&&Math.abs(y-eyecenter.y)<.026&&depth<z-.085&&depth>z-.16)ear=V(x,y,depth);
        }
        temple=[V(sign*.0565,eyecenter.y,z),V(ear.x-sign*.012,eyecenter.y+.001,z-.057),
          V(ear.x-sign*.009,eyecenter.y+.003,ear.z+.008),V(ear.x-sign*.013,eyecenter.y-.014,ear.z-.012)];
      }else{
        temple=[V(sign*.064,eyecenter.y,z),V(sign*.075,eyecenter.y-.002,z-.035),V(sign*.074,eyecenter.y-.01,z-.075)];
      }
      const curve=new T.CatmullRomCurve3(temple);
      parts.push(rigidGeometry(new T.TubeGeometry(curve,10,profile.rimlessGlasses?.00085:.0014,5,false),new T.Matrix4(),head,dark));
    }
    const half=profile.rimlessGlasses?.0075:.005,bridge=new T.CatmullRomCurve3([V(-half,eyecenter.y+.003,z),V(0,eyecenter.y+.008,z-.002),V(half,eyecenter.y+.003,z)]);
    parts.push(rigidGeometry(new T.TubeGeometry(bridge,8,profile.rimlessGlasses?.001:.0014,5,false),new T.Matrix4(),head,dark));
  }
  function garmentFront(x,y){let best=Infinity,z=.1;for(let i=0;i<outfit.pos.length;i+=3){if(outfit.pos[i+2]<0)continue;const distance=(outfit.pos[i]-x)**2+(outfit.pos[i+1]-y)**2;if(distance<best){best=distance;z=outfit.pos[i+2];}}return z+.007;}
  if(profile.henley||profile.polo){
    const y=profile.height*.81,z=garmentFront(0,y);
    parts.push(rigidGeometry(new T.BoxGeometry(.018,.11,.002),matrix(V(0,y,z)),chest,material('shirt-placket',null,profile.henley?'#5e5c3e':'#173959')));
    for(let k=0;k<3;k++)parts.push(rigidGeometry(new T.CircleGeometry(.0035,8),matrix(V(0,y+.036-k*.032,z+.002)),chest,material('shirt-button',null,'#bcb99c')));
  }
  if(profile.tieColor){
    const y=profile.height*.76,z=garmentFront(0,y),g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute([0,.105,0,-.023,.07,0,-.02,-.11,0,0,-.14,0,.02,-.11,0,.023,.07,0],3));g.setIndex([0,1,2,0,2,3,0,3,4,0,4,5]);g.computeVertexNormals();
    parts.push(rigidGeometry(g,matrix(V(0,y,z)),chest,material('tie',null,profile.tieColor)));
  }
  if(profile.undershirt||profile.polo){
    if(profile.polo&&profile.cleanPoloCollar){
      // A fitted inset should meet the opening with a cut edge, not the
      // sawtooth perimeter of triangles selected only by their centroids.
      const q=clipGarment({pos,uv:bodyUV,j:bodyJ,w:bodyW,indices:bodyI},[
        [0,-.07,1],[0,.07,-1],[1,profile.height*.79,1],[1,profile.height*.847,-1],[2,.05,1]
      ]);
      for(let i=2;i<q.pos.length;i+=3)q.pos[i]+=.003;
      if(q.indices.length)parts.push(part(q.pos,new Float32Array(q.pos.length/3*2),q.j,q.w,q.indices,material('undershirt',null,'#17476a')));
    }else{
      const uv=[],vertices=[],j=[],w=[],index=[];
      for(let i=0;i<bodyI.length;i+=3){const tri=[bodyI[i],bodyI[i+1],bodyI[i+2]],c=tri.map(v=>V(pos[v*3],pos[v*3+1],pos[v*3+2])).reduce((s,v)=>s.add(v),V()).multiplyScalar(1/3);if(Math.abs(c.x)>.07||c.y<profile.height*.79||c.y>profile.height*(profile.polo?.855:.84)||c.z<.05)continue;for(const v of tri){index.push(vertices.length/3);vertices.push(pos[v*3],pos[v*3+1],pos[v*3+2]+.003);uv.push(0,0);j.push(...bodyJ.subarray(v*4,v*4+4));w.push(...bodyW.subarray(v*4,v*4+4));}}
      if(index.length)parts.push(part(new Float32Array(vertices),new Float32Array(uv),j,w,index,material('undershirt',null,profile.polo?'#17476a':'#d9dcd1')));
    }
  }
  if(profile.badge!=='none'){
    const neck=profile.badge==='neck_shield',hanging=profile.badge==='lanyard'||neck,forensic=profile.badge==='forensic',card=!neck&&(hanging||forensic);
    const badgeY=profile.height*(hanging?.70:forensic?.76:.57),badgeX=hanging?0:forensic?-.105:-.10,badgeZ=garmentFront(badgeX,badgeY)+.003;
    if(card){
      parts.push(rigidGeometry(new T.BoxGeometry(.068,.096,.004),matrix(V(badgeX,badgeY,badgeZ)),chest,material('ID-holder',null,'#25272a')));
      parts.push(rigidGeometry(new T.BoxGeometry(.052,.077,.001),matrix(V(badgeX,badgeY,badgeZ+.003)),chest,material('ID-card',null,'#e9e5d6')));
      parts.push(rigidGeometry(new T.BoxGeometry(.038,.007,.001),matrix(V(badgeX,badgeY+.023,badgeZ+.004)),chest,material('ID-header',null,'#31566a')));
      parts.push(rigidGeometry(new T.BoxGeometry(.018,.024,.001),matrix(V(badgeX-.008,badgeY-.002,badgeZ+.004)),chest,material('ID-photo-field',null,'#8a9292')));
    }else{
      parts.push(rigidGeometry(new T.CircleGeometry(.029,7),matrix(V(badgeX,badgeY,badgeZ)),neck?chest:0,material('detective-shield',null,'#bda05a')));
    }
    if(hanging)for(const sign of [-1,1]){const y=profile.height*.85;const curve=new T.CatmullRomCurve3([V(sign*.055,y,garmentFront(sign*.055,y)),V(sign*.032,badgeY+.08,badgeZ+.004),V(0,badgeY+.04,badgeZ+.002)]);parts.push(rigidGeometry(new T.TubeGeometry(curve,10,neck?.0012:.0022,5,false),new T.Matrix4(),chest,material('ID-lanyard',null,neck?'#968059':'#202329')));}
  }
  const result=writer(profile,parts,rig);console.log(profile.id,result.bytes,'bytes',result.triangles,'triangles');return result;
}
function write(profile,parts,rig){
  const chunks=[],views=[],accessors=[],materials=[],images=[],textures=[],cache=new WeakMap();let length=0;
  function add(data){const pad=(4-length%4)%4;if(pad){chunks.push(Buffer.alloc(pad));length+=pad;}const offset=length;chunks.push(Buffer.from(data.buffer,data.byteOffset,data.byteLength));length+=data.byteLength;views.push({buffer:0,byteOffset:offset,byteLength:data.byteLength});return views.length-1;}
  function acc(data,type){
    if(cache.has(data))return cache.get(data);
    const componentType=data instanceof Float32Array?5126:data instanceof Uint16Array?5123:5125;
    const size={SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}[type],a={bufferView:add(data),componentType,count:data.length/size,type};
    if(type==='VEC3'){a.min=[Infinity,Infinity,Infinity];a.max=[-Infinity,-Infinity,-Infinity];for(let i=0;i<data.length;i++) {a.min[i%3]=Math.min(a.min[i%3],data[i]);a.max[i%3]=Math.max(a.max[i%3],data[i]);}}
    if(type==='SCALAR'&&componentType===5126){a.min=[Math.min(...data)];a.max=[Math.max(...data)];}
    accessors.push(a);const index=accessors.length-1;cache.set(data,index);return index;
  }
  const poses0=poses(rig,profile,0),nodes=meta.bones.map((b,i)=>({name:b.name,...poses0[i],children:[]}));
  meta.bones.forEach((b,i)=>{if(b.parent>=0)nodes[b.parent].children.push(i);});
  const meshes=parts.map((p,i)=>{
    const mat={...p.material,pbrMetallicRoughness:{...p.material.pbrMetallicRoughness}};
    if(mat.texture){let ti=images.findIndex(v=>v.uri==='textures/'+mat.texture);if(ti<0){ti=images.length;images.push({uri:'textures/'+mat.texture});textures.push({source:ti,sampler:0});}mat.pbrMetallicRoughness.baseColorTexture={index:ti};delete mat.texture;}
    const mi=materials.length;materials.push(mat);nodes.push({name:p.material.name,mesh:i,skin:0});
    return {name:p.material.name,...(p.blink?{weights:[0],extras:{targetNames:['Blink']}}:{}),primitives:[{attributes:{POSITION:acc(p.pos,'VEC3'),NORMAL:acc(p.normal,'VEC3'),TEXCOORD_0:acc(p.uv,'VEC2'),JOINTS_0:acc(p.j,'VEC4'),WEIGHTS_0:acc(p.w,'VEC4'),...(p.colors?{COLOR_0:acc(p.colors,'VEC3')}:{} )},indices:acc(p.index,'SCALAR'),material:mi,...(p.blink?{targets:[{POSITION:acc(p.blink.delta,'VEC3'),NORMAL:acc(p.blink.diffNormal,'VEC3')}]}:{})}]};
  });
  const inverse=new Float32Array(meta.bones.length*16);rig.world.forEach((m,i)=>inverse.set(m.clone().invert().elements,i*16));
  const skins=[{name:'Shared-Metro-Rig',joints:meta.bones.map((_,i)=>i),skeleton:0,inverseBindMatrices:acc(inverse,'MAT4')}];
  const animations=[];
  for(const activity of ["Idle","Walk","Work","Review","Talk"]){
    const walk=activity==="Walk";
    const frames=walk?17:9,duration=walk?1:4,times=Float32Array.from({length:frames},(_,i)=>i*duration/(frames-1));
    const samplers=[],channels=[];
    for(let bi=0;bi<meta.bones.length;bi++){
      const name=meta.bones[bi].name;if(!/:(Head|Spine1|LeftArm|RightArm|LeftForeArm|RightForeArm|LeftUpLeg|RightUpLeg|LeftLeg|RightLeg)$/.test(name))continue;
      const values=new Float32Array(frames*4);for(let f=0;f<frames;f++)values.set(poses(rig,profile,times[f],walk,activity)[bi].rotation,f*4);
      samplers.push({input:acc(times,'SCALAR'),output:acc(values,'VEC4'),interpolation:'LINEAR'});channels.push({sampler:samplers.length-1,target:{node:bi,path:'rotation'}});
    }
    animations.push({name:activity,samplers,channels});
  }
  nodes.push({name:profile.name,children:[0,...parts.map((_,i)=>meta.bones.length+i)]});
  if(!prepareOnly)for(const image of images)fs.copyFileSync(path.join(source,'prepared-textures',path.basename(image.uri)),path.join(output,image.uri));
  const bin=Buffer.concat(chunks),doc={asset:{version:'2.0',generator:'Homicidal Tendencies CC0 cast authoring',copyright:'MakeHuman/MPFB core assets CC0; authored cast styling and animation'},extras:{textureHashes:prepareOnly?{}:Object.fromEntries(images.map(i=>[i.uri,sha(fs.readFileSync(path.join(output,i.uri)))]))},scene:0,scenes:[{nodes:[nodes.length-1]}],nodes,meshes,skins,materials,images,textures,samplers:[{magFilter:9729,minFilter:9987,wrapS:10497,wrapT:10497}],animations,accessors,bufferViews:views,buffers:[{byteLength:bin.length}]};
  let json=Buffer.from(JSON.stringify(doc));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);const data=Buffer.concat([bin,Buffer.alloc((4-bin.length%4)%4)]),header=Buffer.alloc(20),binHeader=Buffer.alloc(8);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+data.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);binHeader.writeUInt32LE(data.length);binHeader.writeUInt32LE(0x004e4942,4);
  const out=Buffer.concat([header,json,binHeader,data]);if(!prepareOnly)fs.writeFileSync(path.join(output,profile.id+'.glb'),out);
  return {id:profile.id,name:profile.name,height:profile.height,role:profile.role,story_role:profile.story_role,cast_group:profile.cast_group,location:profile.location,path:'assets/cast/'+profile.id+'.glb',bytes:out.length,sha256:sha(out),triangles:parts.reduce((s,p)=>s+p.index.length/3,0),joints:meta.bones.length,clips:['Idle','Walk','Work','Review','Talk']};
}
// Single-character A/B for authoring. Never write under the project or refresh Godot imports.
if(mode==='--portrait-trial'){
  if(args.length<3)throw Error('Usage: --portrait-trial <cast-id> <morph-name>=<0..1> | hairProxy=id | hairScale=x,y,z | hairSweepMm=mm | hairFringeLiftMm=mm | hairTempleRecedeMm=mm | hairTailCompress=factor | hairTint=#RRGGBB | browTint=#RRGGBB | hatBandTint=#RRGGBB | rimlessGlasses=true | glassesTint=#RRGGBB | cleanPoloCollar=true | trouserShoeFit=true [more edits ...]');
  const variant=structuredClone(subject), used=new Set();
  for(const edit of args.slice(2)){
    const match=/^([^=]+)=(.+)$/.exec(edit);
    if(!match||used.has(match[1]))throw Error('Invalid or repeated edit: '+edit);
    const [,name,value]=match;used.add(name);
    if(name==='trouserShoeFit'){
      if(subject.outfit!=='male_casualsuit01'||subject.shoes!=='shoes02'||!['true','false'].includes(value))throw Error('Shoe-upper fit requires the pinned trousers and shoes02 plus boolean trouserShoeFit');
      variant.trouserShoeFit=value==='true';
    }else if(name==='cleanPoloCollar'){
      if(!subject.polo||!['true','false'].includes(value))throw Error('Collar trial requires an existing polo profile and a boolean cleanPoloCollar');
      variant.cleanPoloCollar=value==='true';
    }else if(name==='rimlessGlasses'){
      if(!subject.glasses||!['true','false'].includes(value))throw Error('Rimless trial requires an existing glasses profile and a boolean rimlessGlasses');
      variant.rimlessGlasses=value==='true';
    }else if(name==='glassesTint'){
      if(!subject.glasses||!/^#[0-9a-f]{6}$/i.test(value))throw Error('Glasses tint requires an existing glasses profile and #RRGGBB');
      variant.glassesColor=value;
    }else if(name==='hatBandTint'){
      if(subject.hat!=='fedora01'||!/^#[0-9a-f]{6}$/i.test(value))throw Error('Hat band requires the pinned fedora01 and #RRGGBB');
      variant.hatBandTint=value;
    }else if(name==='hairTint'||name==='browTint'){
      if(!/^#[0-9a-f]{6}$/i.test(value)||name==='hairTint'&&!subject.hair)throw Error('Tint requires an existing hair or brow material and #RRGGBB');
      variant[name==='hairTint'?'hairColor':'browColor']=value;
    }else if(name==='hairProxy'){
      const record=meta.proxies.find(m=>m.id===value&&/^hair-/.test(path.basename(m.texture)));
      if(!subject.hair||!record||!fs.existsSync(path.join(source,'prepared-textures',path.basename(record.texture,'.webp')+'.png')))throw Error('Hair proxy requires an existing hair mesh and a prepared pinned hair asset');
      variant.hair=value;
    }else if(name==='hairTailCompress'){
      const factor=Number(value);
      if(subject.hair!=='long01'||!value.trim()||!Number.isFinite(factor)||factor<.22||factor>1)throw Error('Tail compression requires the pinned long01 proxy and a .22..1 factor');
      variant.hairTailCompress=factor;
    }else if(name==='hairSweepMm'||name==='hairFringeLiftMm'||name==='hairTempleRecedeMm'){
      const mm=Number(value), limit=name==='hairFringeLiftMm'?48:24;
      if(!subject.hair||!value.trim()||!Number.isFinite(mm)||Math.abs(mm)>limit)throw Error('Hair edit requires a hair mesh and -'+limit+'..'+limit+' mm');
      variant[name]=mm;
    }else if(name==='hairScale'){
      const scales=value.split(',').map(Number);
      if(!subject.hair||scales.length!==3||!scales.every(n=>n>=.85&&n<=1.15))throw Error('Hair scales require a hair mesh and three values from .85 to 1.15');
      variant.hairShape=scales;
    }else{
      if(!meta.shapes.morphs.some(m=>m.name===name)||!/^(head|chin|cheek|nose|mouth|eyes|eyebrows)\//.test(name))
        throw Error('Not a pinned resting-face morph: '+name);
      const n=Number(value);if(!value.trim()||!Number.isFinite(n)||n<0||n>1)throw Error('Invalid morph weight: '+edit);
      variant.morphs[name]=n;
    }
  }
  if(JSON.stringify(variant)===JSON.stringify(subject))throw Error('No profile change');
  const temp=fs.realpathSync(os.tmpdir()), rel=path.relative(fs.realpathSync(root),temp);
  if(!(rel==='..'||rel.startsWith('..'+path.sep)||path.isAbsolute(rel)))throw Error('Trial scratch directory must be outside the project');
  output=fs.mkdtempSync(path.join(temp,'dexter-portrait-'));fs.mkdirSync(path.join(output,'textures'));
  const baseline=generate(subject), disk=sha(fs.readFileSync(path.join(shipped,subject.id+'.glb')));
  if(baseline.sha256!==disk)throw Error('Generated baseline differs from shipped asset; do not evaluate the trial. Scratch: '+output);
  fs.renameSync(path.join(output,subject.id+'.glb'),path.join(output,'baseline.glb'));
  const comparison=generate(variant);
  if(comparison.sha256===baseline.sha256)throw Error('Variation did not change exported mesh');
  fs.renameSync(path.join(output,subject.id+'.glb'),path.join(output,'trial.glb'));
  const loadTrial=name=>{const bytes=fs.readFileSync(path.join(output,name)),len=bytes.readUInt32LE(12);
    return {g:JSON.parse(bytes.subarray(20,20+len)),b:bytes.subarray(28+len)};};
  const before=loadTrial('baseline.glb'),after=loadTrial('trial.glb');
  const sameHair=variant.hair===subject.hair;
  const hairUri=g=>{
    const tex=g.materials.find(m=>m.name==='hair')?.pbrMetallicRoughness.baseColorTexture?.index;
    return tex===undefined?null:g.images[g.textures[tex].source].uri;
  };
  const layout=g=>JSON.stringify([g.nodes.map(n=>[n.name,n.children,n.mesh,n.skin]),g.skins.map(s=>s.joints),
    g.animations.map(a=>[a.name,a.channels]),g.meshes.map(m=>[m.name,m.primitives.map(p=>!sameHair&&g.materials[p.material].name==='hair'?'hair':used.has('hatBandTint')&&g.materials[p.material].name==='hat'?'hat':used.has('cleanPoloCollar')&&g.materials[p.material].name==='undershirt'?'undershirt':[g.accessors[p.indices].count,g.accessors[p.attributes.POSITION].count])]),
    g.materials.map(m=>{
      if((used.has('hairTint')&&m.name==='hair')||(used.has('browTint')&&m.name==='eyebrows')||(used.has('glassesTint')&&m.name==='glasses-frame')){
        return {...m,pbrMetallicRoughness:{...m.pbrMetallicRoughness,baseColorFactor:'trial tint'}};
      }
      return m;
    }),g.images.map(image=>!sameHair&&image.uri===hairUri(g)?'trial hair':image),
    Object.entries(g.extras.textureHashes).filter(([k])=>sameHair||k!==hairUri(g))]);
  if(layout(before.g)!==layout(after.g))throw Error('Trial altered cast structure, topology counts, materials, animation channels or texture dependencies');
  const h=before.g.meshes.findIndex(m=>m.primitives.some(p=>before.g.materials[p.material].name==='hair'));let hairRegion=null;
  if(h>=0&&sameHair){
    const coords=d=>attr(d,d.g.meshes[h].primitives[0].attributes.POSITION),x=coords(before),y=coords(after);let peak=0,squared=0;
    for(let i=0;i<x.length;i+=3){const mm=1000*Math.hypot(y[i]-x[i],y[i+1]-x[i+1],y[i+2]-x[i+2]);peak=Math.max(peak,mm);squared+=mm*mm;}
    hairRegion={vertices:x.length/3,rmsMm:Math.sqrt(squared/(x.length/3)),maxMm:peak};
  }
  const base=shaped(subject), next=shaped(variant), visible=new Set(Array.from(bodyMap));
  let max=0,sum=0,count=0;
  for(const v of visible){const i=v*3;if(base[i+1]<subject.height*.86)continue;
    const mm=1000*Math.hypot(next[i]-base[i],next[i+1]-base[i+1],next[i+2]-base[i+2]);max=Math.max(max,mm);sum+=mm*mm;count++;}
  const report={id:subject.id,edits:args.slice(2),baseline:{sha256:disk,bytes:baseline.bytes,hair:subject.hair||null,texture:hairUri(before.g)},trial:{sha256:comparison.sha256,bytes:comparison.bytes,hair:variant.hair||null,texture:hairUri(after.g)},
    headRegion:{vertices:count,rmsMm:Math.sqrt(sum/count),maxMm:max},hairRegion,triangles:comparison.triangles,joints:comparison.joints,clips:comparison.clips,
    qualification:'Resting head region (top 14% of authored height); excludes hair. Existing textures reused, including any skin paint. Not a likeness score.'};
  fs.writeFileSync(path.join(output,'comparison.json'),JSON.stringify(report,null,2)+'\n');
  console.log('Scratch comparison:',output,'\n'+JSON.stringify(report,null,2));process.exit(0);
}
if(mode==='--court-extras'||mode==='--court-jurors'||mode==='--court-high-pilot'||mode==='--court-high-counsel'){
  if(args.length!==1)throw Error('Usage: --court-extras, --court-jurors, --court-high-pilot or --court-high-counsel');
  const {buildCourt}=await import('./build_court_extras.mjs');
  await buildCourt({T,root,modulePath,meta,poses,generate,highCourt:mode==='--court-high-pilot',geometryOnly:mode==='--court-high-counsel',jurorsOnly:mode==='--court-jurors'});
  process.exit(0); // Never rewrite main cast assets, roster or skin data in this mode.
}
const results=profiles.map(p=>generate(p));
fs.writeFileSync(path.join(source,'skin-edits.json'),JSON.stringify(skinEdits));
if(prepareOnly)process.exit(0);
fs.writeFileSync(path.join(root,'data/cast.json'),JSON.stringify(results.map(({id,name,height,role,story_role,cast_group,location,path})=>({id,name,height,role,story_role,cast_group,location,model:'res://'+path})),null,2)+'\n');
const usedTextures=new Set();for(const model of results){const b=fs.readFileSync(path.join(root,model.path));const g=JSON.parse(b.subarray(20,20+b.readUInt32LE(12)));for(const image of g.images)usedTextures.add(image.uri);}
const textureFiles=[...usedTextures].sort().map(uri=>{const b=fs.readFileSync(path.join(output,uri));return {path:'assets/cast/'+uri,bytes:b.length,sha256:sha(b)};});
fs.writeFileSync(path.join(output,'manifest.json'),JSON.stringify({license:'CC0-1.0',sourceRecord:'art-source/cast/selected-inputs.json',models:results,textures:textureFiles},null,2)+'\n');
