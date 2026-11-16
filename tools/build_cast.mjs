// Offline authoring only. Uses the existing Three.js math/geometry library;
// no downloaded generator/SDK code runs, and the game itself remains Godot.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import {fileURLToPath,pathToFileURL} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const modulePath=process.env.THREE_MODULE_PATH || path.resolve(root,'../homicidal-tendencies/node_modules/three/build/three.module.js');
const T=await import(pathToFileURL(modulePath));
const source=path.join(root,'art-source/cast'), output=path.join(root,'assets/cast');
const meta=JSON.parse(fs.readFileSync(path.join(source,'manifest.json')));
const prepareOnly=process.argv.includes('--prepare-edits');
const profiles=JSON.parse(fs.readFileSync(path.join(source,'profiles.json')));
const shape=zlib.gunzipSync(fs.readFileSync(path.join(source,'inputs',meta.shapes.file)));
const N=meta.vertexCount, V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z);
const color=hex=>new T.Color(hex).toArray(), sha=b=>crypto.createHash('sha256').update(b).digest('hex');
fs.mkdirSync(output,{recursive:true});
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
function normals(pos,indices){
  const geom=new T.BufferGeometry();geom.setAttribute('position',new T.BufferAttribute(pos,3));geom.setIndex(Array.from(indices));geom.computeVertexNormals();return geom.getAttribute('normal').array;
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
function poses(rig,profile,time,walk=false){
  const wave=Math.sin(time*Math.PI*2),breath=Math.sin(time*Math.PI/2+profile.phase);
  return meta.bones.map((b,i)=>{
    const pos=V(),q=new T.Quaternion(),scale=V();rig.local[i].decompose(pos,q,scale);
    let axis=null,angle=0;const side=b.name.includes('Left')?1:-1;
    if(/:(Left|Right)Arm$/.test(b.name)){axis=V(0,0,1);angle=-side*profile.arm;}
    if(/:(Left|Right)ForeArm$/.test(b.name)){axis=V(1,0,0);angle=profile.elbow+(walk?Math.max(0,wave*side)*.3:breath*.015);}
    if(walk&&/:(Left|Right)UpLeg$/.test(b.name)){axis=V(1,0,0);angle=side*wave*.40;}
    if(walk&&/:(Left|Right)Leg$/.test(b.name)){axis=V(1,0,0);angle=-Math.max(0,side*wave)*.50;}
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
function generate(profile){
  const p=shaped(profile),rig=makeRig(p),parts=[],outfit=fitted(profile.outfit,p),eye=fitted('high-poly',p),shoes=fitted('shoes02',p);
  const hidden=new Set();for(const [a,b] of outfit.record.deleteVerts||[])for(let i=a;i<=b;i++)hidden.add(i);
  for(const [a,b] of shoes.record.deleteVerts||[])for(let i=a;i<=b;i++)hidden.add(i);
  const pos=new Float32Array(bodyMap.length*3);for(let i=0;i<bodyMap.length;i++)pos.set(p.subarray(bodyMap[i]*3,bodyMap[i]*3+3),i*3);
  let longest=0;for(let i=0;i<bodyI.length;i+=3)for(let k=0;k<3;k++){const a=bodyI[i+k]*3,b=bodyI[i+(k+1)%3]*3;longest=Math.max(longest,Math.hypot(pos[a]-pos[b],pos[a+1]-pos[b+1],pos[a+2]-pos[b+2]));}
  if(longest>.2)throw Error('Decoded body topology is discontinuous: '+longest);
  const visible=[];for(let i=0;i<bodyI.length;i+=3)if(![0,1,2].some(k=>hidden.has(bodyMap[bodyI[i+k]])))visible.push(bodyI[i],bodyI[i+1],bodyI[i+2]);
  const paintSkin=profile.beard||profile.id==='doakes'||profile.id==='masuka';
  parts.push(part(pos,bodyUV,bodyJ,bodyW,visible,material('skin',(paintSkin?profile.id+'_skin':profile.skin)+'.webp',profile.skinTint||'#ffffff')));
  // Tint the upper and lower garment regions; preserve the fitted source geometry.
  const sets=[[],[],[]];for(let i=0;i<outfit.indices.length;i+=3){const y=(outfit.pos[outfit.indices[i]*3+1]+outfit.pos[outfit.indices[i+1]*3+1]+outfit.pos[outfit.indices[i+2]*3+1])/3;const group=y>profile.height*.56?0:y<profile.height*.12?2:1;sets[group].push(...outfit.indices.subarray(i,i+3));}
  const normal=normals(outfit.pos,outfit.indices);
  for(let k=0;k<3;k++)if(sets[k].length)parts.push(part(outfit.pos,outfit.uv,outfit.j,outfit.w,sets[k],material(['shirt','trousers','shoes'][k],profile.id==='masuka'&&k===0?outfit.record.texture.replace('.webp','_white.webp'):outfit.record.texture,[profile.shirt,profile.pants,'#37302b'][k]),normal));
  const attach=(id,mat)=>{const q=fitted(id,p);parts.push(part(q.pos,q.uv,q.j,q.w,q.indices,mat||material(id,q.record.texture,'#ffffff',q.record.transparent)));return q;};
  const eyesMaterial=material('eyes','brown.webp','#ffffff',true);eyesMaterial.alphaMode='BLEND';
  attach('high-poly',eyesMaterial);
  const brow=profile.id==='debra'?'eyebrow003':'eyebrow002';attach(brow,material('eyebrows',proxy(brow).record.texture,profile.browColor||profile.hairColor||'#514436',true));
  attach('shoes02',material('shoes',shoes.record.texture,'#55504b'));
  if(profile.hair)attach(profile.hair,material('hair',proxy(profile.hair).record.texture,profile.hairColor,true));
  if(profile.hat)attach(profile.hat);
  const head=meta.bones.findIndex(b=>b.name.endsWith(':Head')),chest=meta.bones.findIndex(b=>b.name.endsWith(':Spine2'));
  const eyecenter=V();let en=0;for(let i=0;i<eye.pos.length;i+=3){eyecenter.add(V(eye.pos[i],eye.pos[i+1],eye.pos[i+2]));en++;}eyecenter.multiplyScalar(1/en);
  if(paintSkin){
    const triangles=[];
    for(let i=0;i<bodyI.length;i+=3){const tri=[bodyI[i],bodyI[i+1],bodyI[i+2]];if(tri.every(v=>pos[v*3+1]>eyecenter.y-.19))triangles.push(tri.flatMap(v=>[bodyUV[v*2],bodyUV[v*2+1],pos[v*3],pos[v*3+1],pos[v*3+2]]));}
    skinEdits.push({id:profile.id,source:profile.skin+'.png',eye:eyecenter.toArray(),bald:!profile.hair&&!profile.hat,beard:!!profile.beard,triangles});
  }
  const face=[];for(let i=0;i<pos.length;i+=3)if(pos[i+1]>eyecenter.y-.19&&pos[i+1]<eyecenter.y+.10&&pos[i+2]>eyecenter.z-.02)face.push(V(pos[i],pos[i+1],pos[i+2]));
  function front(x,y){let best=Infinity,z=eyecenter.z;for(const v of face){const d=(v.x-x)**2+(v.y-y)**2;if(d<best){best=d;z=v.z;}}return z+.002;}
  if(profile.glasses){
    const dark=material('glasses-frame',null,'#39332c');dark.pbrMetallicRoughness.metallicFactor=.55;
    const z=front(.035,eyecenter.y)+.012;
    for(const sign of [-1,1]){
      parts.push(rigidGeometry(new T.TorusGeometry(1,.05,6,32),matrix(V(sign*.034,eyecenter.y,z),V(.031,.020,.016)),head,dark));
      const curve=new T.CatmullRomCurve3([V(sign*.064,eyecenter.y,z),V(sign*.075,eyecenter.y-.002,z-.035),V(sign*.074,eyecenter.y-.01,z-.075)]);
      parts.push(rigidGeometry(new T.TubeGeometry(curve,10,.0014,5,false),new T.Matrix4(),head,dark));
    }
    const bridge=new T.CatmullRomCurve3([V(-.005,eyecenter.y+.003,z),V(0,eyecenter.y+.008,z-.002),V(.005,eyecenter.y+.003,z)]);
    parts.push(rigidGeometry(new T.TubeGeometry(bridge,8,.0014,5,false),new T.Matrix4(),head,dark));
  }
  // A small modeled card/shield is attached to the real shirt, not a floating label.
  const badgeY=profile.height*(profile.badge==='forensic'?.76:.57),badgeX=profile.badge==='forensic'?-.105:-.10;
  let garmentZ=-Infinity;for(let i=0;i<outfit.pos.length;i+=3)if(Math.abs(outfit.pos[i]-badgeX)<.06&&Math.abs(outfit.pos[i+1]-badgeY)<.06)garmentZ=Math.max(garmentZ,outfit.pos[i+2]);
  const badgeZ=(Number.isFinite(garmentZ)?garmentZ:.12)+.007;
  const badgeGeo=profile.badge==='forensic'?new T.BoxGeometry(.046,.068,.003):new T.CircleGeometry(.029,7);
  parts.push(rigidGeometry(badgeGeo,matrix(V(badgeX,badgeY,badgeZ)),profile.badge==='forensic'?chest:0,material(profile.badge==='forensic'?'forensic-ID':'detective-shield',null,profile.badge==='forensic'?'#e4e6db':'#bda05a')));
  const result=write(profile,parts,rig);console.log(profile.id,result.bytes,'bytes',result.triangles,'triangles');return result;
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
    return {name:p.material.name,primitives:[{attributes:{POSITION:acc(p.pos,'VEC3'),NORMAL:acc(p.normal,'VEC3'),TEXCOORD_0:acc(p.uv,'VEC2'),JOINTS_0:acc(p.j,'VEC4'),WEIGHTS_0:acc(p.w,'VEC4')},indices:acc(p.index,'SCALAR'),material:mi}]};
  });
  const inverse=new Float32Array(meta.bones.length*16);rig.world.forEach((m,i)=>inverse.set(m.clone().invert().elements,i*16));
  const skins=[{name:'Shared-Metro-Rig',joints:meta.bones.map((_,i)=>i),skeleton:0,inverseBindMatrices:acc(inverse,'MAT4')}];
  const animations=[];
  for(const walk of [false,true]){
    const frames=walk?17:9,duration=walk?1:4,times=Float32Array.from({length:frames},(_,i)=>i*duration/(frames-1));
    const samplers=[],channels=[];
    for(let bi=0;bi<meta.bones.length;bi++){
      const name=meta.bones[bi].name;if(!/:(Head|Spine1|LeftArm|RightArm|LeftForeArm|RightForeArm|LeftUpLeg|RightUpLeg|LeftLeg|RightLeg)$/.test(name))continue;
      const values=new Float32Array(frames*4);for(let f=0;f<frames;f++)values.set(poses(rig,profile,times[f],walk)[bi].rotation,f*4);
      samplers.push({input:acc(times,'SCALAR'),output:acc(values,'VEC4'),interpolation:'LINEAR'});channels.push({sampler:samplers.length-1,target:{node:bi,path:'rotation'}});
    }
    animations.push({name:walk?'Walk':'Idle',samplers,channels});
  }
  nodes.push({name:profile.name,children:[0,...parts.map((_,i)=>meta.bones.length+i)]});
  if(!prepareOnly)for(const image of images)fs.copyFileSync(path.join(source,'prepared-textures',path.basename(image.uri)),path.join(output,image.uri));
  const bin=Buffer.concat(chunks),doc={asset:{version:'2.0',generator:'Homicidal Tendencies CC0 cast authoring',copyright:'MakeHuman/MPFB core assets CC0; authored cast styling and animation'},extras:{textureHashes:prepareOnly?{}:Object.fromEntries(images.map(i=>[i.uri,sha(fs.readFileSync(path.join(output,i.uri)))]))},scene:0,scenes:[{nodes:[nodes.length-1]}],nodes,meshes,skins,materials,images,textures,samplers:[{magFilter:9729,minFilter:9987,wrapS:10497,wrapT:10497}],animations,accessors,bufferViews:views,buffers:[{byteLength:bin.length}]};
  let json=Buffer.from(JSON.stringify(doc));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);const data=Buffer.concat([bin,Buffer.alloc((4-bin.length%4)%4)]),header=Buffer.alloc(20),binHeader=Buffer.alloc(8);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+data.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);binHeader.writeUInt32LE(data.length);binHeader.writeUInt32LE(0x004e4942,4);
  const out=Buffer.concat([header,json,binHeader,data]);if(!prepareOnly)fs.writeFileSync(path.join(output,profile.id+'.glb'),out);
  return {id:profile.id,name:profile.name,height:profile.height,role:profile.role,path:'assets/cast/'+profile.id+'.glb',bytes:out.length,sha256:sha(out),triangles:parts.reduce((s,p)=>s+p.index.length/3,0),joints:meta.bones.length,clips:['Idle','Walk']};
}
const results=profiles.map(generate);
fs.writeFileSync(path.join(source,'skin-edits.json'),JSON.stringify(skinEdits));
if(prepareOnly)process.exit(0);
fs.writeFileSync(path.join(root,'data/cast.json'),JSON.stringify(results.map(({id,name,height,role,path})=>({id,name,height,role,model:'res://'+path})),null,2)+'\n');
const usedTextures=new Set();for(const model of results){const b=fs.readFileSync(path.join(root,model.path));const g=JSON.parse(b.subarray(20,20+b.readUInt32LE(12)));for(const image of g.images)usedTextures.add(image.uri);}
const textureFiles=[...usedTextures].sort().map(uri=>{const b=fs.readFileSync(path.join(output,uri));return {path:'assets/cast/'+uri,bytes:b.length,sha256:sha(b)};});
fs.writeFileSync(path.join(output,'manifest.json'),JSON.stringify({license:'CC0-1.0',sourceRecord:'art-source/cast/selected-inputs.json',models:results,textures:textureFiles},null,2)+'\n');
