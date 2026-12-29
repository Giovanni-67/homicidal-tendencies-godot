// Offline court-only posing; no runtime IK or new animation systems.
// The existing fitted anatomical rig is used once to bake a static scene.
// Desk/lap/at-ease wrist targets are in the actor's ground-relative metre
// frame. Two-bone IK preserves humerus/forearm lengths, unlike mesh stretching.
export function poseCourt(T,meta,rig,locals,parts,profile){
 const V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z),bones=new Map(meta.bones.map((b,i)=>[b.name.split(':').pop(),i]));
 const world=[];
 function fk(){for(let i=0;i<locals.length;i++){world[i]=locals[i].clone();const parent=meta.bones[i].parent;if(parent>=0)world[i].premultiply(world[parent]);}}
 const pos=i=>V().setFromMatrixPosition(world[i]);
 const quat=i=>new T.Quaternion().setFromRotationMatrix(world[i]);
 const namePos=name=>pos(bones.get(name));
 function setWorldRotation(i,q){
  const parent=meta.bones[i].parent,localQ=parent>=0?quat(parent).invert().multiply(q):q;
  const t=V(),s=V(),old=new T.Quaternion();locals[i].decompose(t,old,s);locals[i].compose(t,localQ,s);fk();
 }
 const rotateWorld=(i,delta)=>setWorldRotation(i,delta.multiply(quat(i)).normalize());
 const align=(i,old,target)=>rotateWorld(i,new T.Quaternion().setFromUnitVectors(old.normalize(),target.normalize()));
 fk();
 // Shoe soles are unaffected by the upper-body pose. Compute the actual
 // full fitted geometry ground, then preserve this datum in both mesh LODs.
 const matrices=()=>world.map((m,i)=>m.clone().multiply(rig.world[i].clone().invert()));
 const init=matrices();let floor=Infinity;
 for(const shoe of parts.filter(p=>p.material.name==='shoes')){
  for(const i of new Set(shoe.index)){
   const src=V().fromArray(shoe.pos,i*3),p=V();
   for(let k=0;k<4;k++){const w=shoe.w[i*4+k];if(w)p.addScaledVector(src.clone().applyMatrix4(init[shoe.j[i*4+k]]),w);}
   floor=Math.min(floor,p.y);
  }
 }
 if(!Number.isFinite(floor))throw Error(profile.id+' missing fitted shoe floor');
 const proof={};
 for(const [side,sign] of [['Left',1],['Right',-1]]){
  const pose=profile.handPlacement?.[side.toLowerCase()];if(!pose)continue;
  const a=bones.get(side+'Arm'),e=bones.get(side+'ForeArm'),w=bones.get(side+'Hand');
  const shoulder=pos(a),oldElbow=pos(e),oldWrist=pos(w),target=V().fromArray(pose.wrist);target.y+=floor;
  const l1=shoulder.distanceTo(oldElbow),l2=oldElbow.distanceTo(oldWrist);
  const delta=target.clone().sub(shoulder),rawDist=delta.length(),distance=Math.max(Math.abs(l1-l2)+.005,Math.min(l1+l2-.005,rawDist));
  if(Math.abs(rawDist-distance)>.045)throw Error(profile.id+' '+side+' hand target unreachable '+(rawDist-distance).toFixed(3)+'m');
  const direction=delta.normalize(),reachable=shoulder.clone().addScaledVector(direction,distance);
  // Elbow stays below and a little outside/behind the shoulder-to-wrist
  // line, giving continuous natural relaxed silhouettes in seated figures.
  const pole=V().fromArray(pose.pole||[sign*.30,-1,-.32]);
  pole.addScaledVector(direction,-pole.dot(direction)).normalize();
  const aT=(l1*l1-l2*l2+distance*distance)/(2*distance),bT=Math.sqrt(Math.max(0,l1*l1-aT*aT));
  const elbow=shoulder.clone().addScaledVector(direction,aT).addScaledVector(pole,bT);
  align(a,oldElbow.clone().sub(shoulder),elbow.clone().sub(shoulder));
  align(e,pos(w).sub(pos(e)),reachable.clone().sub(pos(e)));
  const solved=pos(w);if(solved.distanceTo(reachable)>.001)throw Error(profile.id+' wrist solving error');
  // Fit the *actual* knuckle plane, not a guessed hand-bone axis. This
  // keeps palm down on desk/lap and facing the side of a resting thigh.
  const fingerFrame=(across,long)=>{const y=long.clone().normalize(),x=across.clone().addScaledVector(y,-across.dot(y)).normalize();return new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,x.clone().cross(y).normalize()))};
  const oldLong=namePos(side+'HandMiddle1').sub(solved),oldAcross=namePos(side+'HandIndex1').sub(namePos(side+'HandPinky1'));
  const long=V().fromArray(pose.direction),across=V().fromArray(pose.across);
  rotateWorld(w,fingerFrame(across,long).multiply(fingerFrame(oldAcross,oldLong).invert()));
  // Subtle curl toward the palm gives a human at-rest hand without
  // exaggerated fists. The real per-digit bones already exist in source.
  const inward=V().fromArray(pose.palmInward).normalize();
  for(const digit of ['Index','Middle','Ring','Pinky']){
   for(const n of [1,2]){
    const j=bones.get(side+'Hand'+digit+n),next=bones.get(side+'Hand'+digit+(n+1));
    const dir=pos(next).sub(pos(j)).normalize(),axis=dir.clone().cross(inward);
    if(axis.lengthSq()<1e-6)continue;
    const degrees=(pose.curl||[7,9])[n-1]*(digit==='Pinky'?1.18:digit==='Ring'?1.08:1);
    rotateWorld(j,new T.Quaternion().setFromAxisAngle(axis.normalize(),degrees*Math.PI/180));
   }
  }
  proof[side]={wrist:solved.clone().sub(V(0,floor,0)).toArray(),target:pose.wrist,elbow:pos(e).sub(V(0,floor,0)).toArray(),middle:pos(bones.get(side+'HandMiddle3')).sub(V(0,floor,0)).toArray(),boneLengths:[l1,l2],reachClamp:Math.abs(rawDist-distance)};
 }
 return {world,matrices:matrices().map(m=>m.elements),floor,proof};
}
