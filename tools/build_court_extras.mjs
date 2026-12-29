// Build with: THREE_MODULE_PATH=<installed three/build/three.module.js> node tools/build_cast.mjs --court-extras
// Same pinned CC0 anatomy and fitting as the main cast; new fictional profiles.
// All seven poses are baked once. Runtime: static geometry, existing shared textures, no bones or frames.
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import {poseCourt} from './court_pose.mjs';
import {tailorCourtRobe} from './court_robe.mjs';
export async function buildCourt({T,root,modulePath,meta,poses,generate,highCourt=false,geometryOnly=false,jurorsOnly=false}){
 // High authoring is an explicit offline operation, never a Low asset rewrite.
 const dir=path.join(root,geometryOnly?'.playtest/high-court-counsel/raw':highCourt?'.playtest/high-court-authoring/raw':'assets/court-extras'), profiles=JSON.parse(fs.readFileSync(path.join(root,jurorsOnly?'art-source/cast/court-jurors-v16.json':'art-source/cast/court-extras.json')));
 const {MeshoptSimplifier:s}=await import(pathToFileURL(path.resolve(path.dirname(modulePath),'../examples/jsm/libs/meshopt_simplifier.module.js')));
 await s.ready; fs.mkdirSync(dir,{recursive:true});
 // Bend in bind-world axes converted to parent space, rather than assuming all mirrored joints share local axes.
 function bake(profile,parts,rig){
  const [hip,knee,leftElbow,rightElbow,lean,look,tilt]=profile.pose;
  const r=poses(rig,profile,0),V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z);
  const restLocals=meta.bones.map((bone,i)=>{
   const b=bone.name.split(':').pop(),q=new T.Quaternion().fromArray(r[i].rotation);
   const rotate=(axis,angle)=>{
    const parent=new T.Quaternion();if(bone.parent>=0)rig.world[bone.parent].decompose(V(),parent,V());
    q.premultiply(parent.clone().invert().multiply(new T.Quaternion().setFromAxisAngle(axis,angle)).multiply(parent));
   };
   if(b.endsWith('UpLeg'))rotate(V(1,0,0),hip);
   if(b==='LeftLeg'||b==='RightLeg')rotate(V(1,0,0),knee);
   if(b==='LeftForeArm'||b==='RightForeArm')rotate(V(1,0,0),b==='LeftForeArm'?leftElbow:rightElbow);
   if(b==='Spine1')rotate(V(1,0,0),lean);
   if(b==='Head'){rotate(V(0,1,0),look);rotate(V(0,0,1),tilt);}
   const m=new T.Matrix4().compose(V().fromArray(r[i].translation),q,V().fromArray(r[i].scale));
   return m;
  });
  const {world,matrices,floor,proof}=poseCourt(T,meta,rig,restLocals,parts,profile);
  if(process.env.COURT_POSE_AUDIT){
   const wanted=/^(Hips|Spine2|Neck|Head|(Left|Right)(Arm|ForeArm|Hand|UpLeg|Leg|Foot|HandMiddle1|HandMiddle3))$/;
   const local={};for(let i=0;i<meta.bones.length;i++){const name=meta.bones[i].name.split(':').pop();if(wanted.test(name))local[name]={posed:V().setFromMatrixPosition(world[i]).toArray(),bind:V().setFromMatrixPosition(rig.world[i]).toArray()};}
   console.log(JSON.stringify({id:profile.id,floor,proof,joints:local,surfaces:parts.map(p=>({material:p.material.name,triangles:p.index.length/3,vertices:p.pos.length/3}))}));
  }
  const surfaces=new Map();
  if(profile.uniform || profile.robe){
   const shell=parts.find(p=>p.material.name===(profile.uniform?'shirt':'formal-suit'));
   if(profile.robe)tailorCourtRobe(T,meta,rig,shell,profile.height);
   const chest=meta.bones.findIndex(b=>b.name.endsWith(':Spine2'));
   function patch(name, tint, points){
    const xyz=[];for(const [x,y] of points){
     let nearest=Infinity,z=0;
     for(let i=0;i<shell.pos.length;i+=3){if(shell.pos[i+2]<0)continue;const d=(shell.pos[i]-x)**2+(shell.pos[i+1]-y)**2;if(d<nearest){nearest=d;z=shell.pos[i+2];}}
     xyz.push(x,y,z+.009);
    }
    const index=[];for(let i=1;i<points.length-1;i++)index.push(0,i,i+1);
    parts.push({pos:new Float32Array(xyz),normal:Float32Array.from(xyz,(_,i)=>i%3===2?1:0),uv:new Float32Array(points.length*2),j:Uint16Array.from({length:points.length*4},(_,i)=>i%4===0?chest:0),w:Float32Array.from({length:points.length*4},(_,i)=>i%4===0?1:0),index:new Uint16Array(index),material:{name,doubleSided:true,pbrMetallicRoughness:{baseColorFactor:[...new T.Color(tint).toArray(),1],roughnessFactor:.85,metallicFactor:0}}});
   }
   const h=profile.height;
   if(profile.uniform){
    for(const side of [-1,1]){
     const x=side*.104,y=h*.771;
     patch('uniform-pocket','#45535e',[[x-.050,y-.052],[x,y-.066],[x+.050,y-.052],[x+.050,y+.036],[x-.050,y+.036]]);
     patch('pocket-flap','#384650',[[x-.053,y+.039],[x-.049,y+.018],[x,y+.006],[x+.049,y+.018],[x+.053,y+.039]]);
    }
    patch('court-service-insignia','#b6a382',[[.077,h*.805],[.080,h*.794],[.101,h*.786],[.121,h*.795],[.126,h*.806],[.102,h*.813]]);
    patch('name-strip','#b6a382',[[-.146,h*.800],[-.146,h*.793],[-.084,h*.793],[-.084,h*.800]]);
   }else{
    patch('bench-collar','#dbd8c9',[[-.056,h*.84],[-.014,h*.80],[.004,h*.807],[-.030,h*.848]]);
    patch('bench-collar','#dbd8c9',[[.056,h*.84],[.014,h*.80],[-.004,h*.807],[.030,h*.848]]);
   }
  }
  for(const p of parts){
   const mat=structuredClone(p.material),name=mat.name;
   if(profile.robe&&name==='formal-suit'){delete mat.texture;mat.pbrMetallicRoughness.baseColorFactor=[.084,.088,.092,1];}
   // Preserve the actual posed silhouette/normal/UV seams rather than
   // simplifying a straight bind pose before bending fingers and elbows.
   const posed=new Float32Array(p.pos.length), shading=new Float32Array(p.normal.length), attributes=new Float32Array(p.pos.length/3*5);
   const active=new Set(p.index), extrema=Array.from({length:6},()=>({index:-1,value:0}));
   for(const i of active){
    let x=0,y=0,z=0,nx=0,ny=0,nz=0;const [px,py,pz]=p.pos.subarray(i*3,i*3+3),[ax,ay,az]=p.normal.subarray(i*3,i*3+3);
    for(let k=0;k<4;k++){const w=p.w[i*4+k];if(!w)continue;const m=matrices[p.j[i*4+k]];
     x+=w*(m[0]*px+m[4]*py+m[8]*pz+m[12]);y+=w*(m[1]*px+m[5]*py+m[9]*pz+m[13]);z+=w*(m[2]*px+m[6]*py+m[10]*pz+m[14]);
     nx+=w*(m[0]*ax+m[4]*ay+m[8]*az);ny+=w*(m[1]*ax+m[5]*ay+m[9]*az);nz+=w*(m[2]*ax+m[6]*ay+m[10]*az);
    }
    const len=Math.hypot(nx,ny,nz)||1,normal=[nx/len,ny/len,nz/len];
    posed.set([x,y,z],i*3);shading.set(normal,i*3);attributes.set([...p.uv.subarray(i*2,i*2+2),...normal],i*5);
    for(const [axis,v] of [x,y,z].entries()){
     const lo=extrema[axis*2],hi=extrema[axis*2+1];
     if(lo.index<0||v<lo.value){lo.index=i;lo.value=v;}
     if(hi.index<0||v>hi.value){hi.index=i;hi.value=v;}
    }
   }
   // Both LODs retain the exact same ground and six extreme points, and
   // spend geometry on heads/hands and cloth silhouette instead of shoes
   // and trousers obscured behind tables. Same single mesh/material count.
   const lock=new Uint8Array(p.pos.length/3);for(const e of extrema)if(e.index>=0)lock[e.index]=1;
   const near=['CourtOfficer','Mercer','Judge'].includes(profile.id);
   const ratio=jurorsOnly?(name==='skin'?.16:name==='eyes'?.09:name==='hair'?.24:name==='shoes'?.055:name==='trousers'?.075:.105):geometryOnly?(name==='skin'?.52:name==='eyes'?.30:name==='hair'?.80:name==='shoes'?.10:.52):highCourt?(profile.id==='Judge'?(name==='skin'?.70:name==='eyes'?.45:name==='hair'?.80:name==='shoes'?.26:.52):(name==='skin'?.48:name==='eyes'?.30:name==='hair'?.62:name==='shoes'?.14:name==='trousers'?.18:.30)):
    (name==='skin'?(near?.35:.235):name==='eyes'?(near?.16:.12):name==='hair'?(near?.50:.32):name==='shoes'?(near?.12:.075):name==='trousers'?(near?.13:.09):(near?.22:.135));
   const target=Math.min(p.index.length,Math.max(48,Math.floor(p.index.length*ratio/3)*3));
   const idx=p.index.length>target?s.simplifyWithAttributes(p.index,posed,3,attributes,5,[.055,.055,.11,.11,.11],lock,target,.035)[0]:p.index;
   let dst=surfaces.get(name);if(!dst){dst={material:mat,positions:[],normals:[],uvs:[],colors:[],ix:[]};surfaces.set(name,dst);}
   const used=new Map();
   for(const i of idx){
    let n=used.get(i);
    if(n===undefined){
     const [px,py,pz]=p.pos.subarray(i*3,i*3+3);
     n=dst.positions.length/3;used.set(i,n);dst.positions.push(...posed.subarray(i*3,i*3+3));dst.normals.push(...shading.subarray(i*3,i*3+3));dst.uvs.push(...p.uv.subarray(i*2,i*2+2));
     if(profile.robe&&name==='formal-suit'){
      // Dark charcoal judicial cloth, subtle vertical gathers, with a light collar at the throat.
      const v=.76+.19*(.5+.5*Math.cos(px*51+.6*Math.sin(py*13)));
      const collar=pz>.01&&py>profile.height*.79&&Math.abs(px)<.052*(1+Math.max(0,py-profile.height*.79)*5);
      dst.colors.push(...(collar?[.72,.69,.59]:[v*.98,v,v*1.025]));
     }
    }
    dst.ix.push(n);
   }
  }
  const doc={asset:{version:'2.0',generator:'Dexter static court portrait bake; CC0/MPFB core geometry'},scene:0,scenes:[{nodes:[0]}],nodes:[{name:profile.id,mesh:0}],meshes:[{name:profile.id,primitives:[]}],materials:[],images:[],textures:[],buffers:[{byteLength:0}],bufferViews:[],accessors:[]},chunks=[];
  function acc(t,kind,target,minmax=false){
   let o=doc.buffers[0].byteLength;const pad=(4-o%4)%4;if(pad){chunks.push(Buffer.alloc(pad));o+=pad;}
   const bytes=Buffer.from(t.buffer,t.byteOffset,t.byteLength);chunks.push(bytes);doc.buffers[0].byteLength=o+bytes.length;
   const a={bufferView:doc.bufferViews.length,count:t.length/({SCALAR:1,VEC2:2,VEC3:3}[kind]),type:kind,componentType:t instanceof Uint16Array?5123:5126};
   doc.bufferViews.push({buffer:0,byteOffset:o,byteLength:bytes.length,target});
   if(minmax){a.min=[Infinity,Infinity,Infinity];a.max=[-Infinity,-Infinity,-Infinity];t.forEach((v,i)=>{a.min[i%3]=Math.min(a.min[i%3],v);a.max[i%3]=Math.max(a.max[i%3],v);});}
   doc.accessors.push(a);return doc.accessors.length-1;
  }
  let tris=0;
  for(const q of surfaces.values()){
   if(q.positions.length/3>=65536)throw Error('Court mesh exceeds small-index budget');
   const mat=q.material;
   if(geometryOnly)delete mat.texture;
   if(mat.texture){const uri='../cast/textures/'+mat.texture;
    if(!fs.existsSync(path.resolve(root,'assets/cast/textures',mat.texture)))throw Error('Not an approved shipped texture: '+uri);
    let ti=doc.images.findIndex(img=>img.uri===uri);if(ti<0){ti=doc.images.length;doc.images.push({uri});doc.textures.push({source:ti});}
    mat.pbrMetallicRoughness.baseColorTexture={index:ti};delete mat.texture;
   }
   const pri={attributes:{POSITION:acc(new Float32Array(q.positions),'VEC3',34962,true),NORMAL:acc(new Float32Array(q.normals),'VEC3',34962),TEXCOORD_0:acc(new Float32Array(q.uvs),'VEC2',34962)},indices:acc(new Uint16Array(q.ix),'SCALAR',34963),material:doc.materials.length};
   if(q.colors.length)pri.attributes.COLOR_0=acc(new Float32Array(q.colors),'VEC3',34962);
   doc.materials.push(mat);doc.meshes[0].primitives.push(pri);tris+=q.ix.length/3;
  }
  const json0=Buffer.from(JSON.stringify(doc)),json=Buffer.concat([json0,Buffer.alloc((4-json0.length%4)%4,32)]);
  const bin=Buffer.concat([...chunks,Buffer.alloc((4-doc.buffers[0].byteLength%4)%4)]),h=Buffer.alloc(20),bh=Buffer.alloc(8);
  h.write('glTF');h.writeUInt32LE(2,4);h.writeUInt32LE(28+json.length+bin.length,8);h.writeUInt32LE(json.length,12);h.write('JSON',16);bh.writeUInt32LE(bin.length);bh.write('BIN\0',4);
  const out=Buffer.concat([h,json,bh,bin]);fs.writeFileSync(path.join(dir,profile.id+'.glb'),out);
  return {bytes:out.length,triangles:tris};
 }
 for(const p of geometryOnly?profiles.filter(p=>p.id==='CounselAttorney'):highCourt?profiles.filter(p=>['Judge','GalleryObserver2'].includes(p.id)):profiles)generate({badge:'none',arm:.75,elbow:0,phase:0,eyes:'brown',shoes:'shoes01',shirt:'#ffffff',pants:'#454c4d',...p},bake);
}
