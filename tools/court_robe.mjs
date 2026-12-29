// Tailor the existing CC0 formal outfit into the silhouette of a judicial
// robe (broad yoke, gathered sleeves, broad dark cloth folds). Source rig,
// garment topology/UV/weights and trousers remain, with no new cloth sim,
// texture, material surface or downloaded asset.
export function tailorCourtRobe(T,meta,rig,part,height){
 const V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z);
 const names=meta.bones.map(b=>b.name.split(':').pop()),index=n=>names.indexOf(n);
 const joints={};for(const side of ['Left','Right'])for(const segment of ['Arm','ForeArm','Hand'])joints[side+segment]=V().setFromMatrixPosition(rig.world[index(side+segment)]);
 const smooth=t=>{t=Math.max(0,Math.min(1,t));return t*t*(3-2*t)};
 function sleeve(p,a,b,kind){
  const axis=b.clone().sub(a),t=Math.max(0,Math.min(1,p.clone().sub(a).dot(axis)/axis.lengthSq())),center=a.clone().addScaledVector(axis,t);
  const radial=p.clone().sub(center);if(radial.lengthSq()<1e-9)return V();
  // Gathered upper sleeve and a heavier drape near the elbow gradually
  // narrows to a fitted cuff so fingers remain fully visible.
  const amplitude=kind==='Arm'?.024+.012*Math.sin(Math.PI*t):.014+.025*(1-t);
  return radial.normalize().multiplyScalar(amplitude);
 }
 const result=new Float32Array(part.pos);
 for(let i=0;i<result.length/3;i++){
  const p=V().fromArray(part.pos,i*3),delta=V();let armWeight=0;
  for(let k=0;k<4;k++){
   const weight=part.w[i*4+k],b=names[part.j[i*4+k]];
   const match=/^(Left|Right)(Arm|ForeArm)$/.exec(b);if(!match||weight<=0)continue;
   const [_,side,kind]=match,a=joints[side+kind],z=joints[side+(kind==='Arm'?'ForeArm':'Hand')];
   delta.addScaledVector(sleeve(p,a,z,kind),weight);armWeight+=weight;
  }
  const mid=height*.69,lo=height*.56,hi=height*.845;
  const bodyMask=smooth((p.y-lo)/.09)*smooth((hi-p.y)/.09)*Math.max(0,1-armWeight);
  if(bodyMask>0){
   // Broad shoulder/yoke silhouette and hanging cloth rather than a
   // tight lapel suit. Preserve the throat and the fitted lower garment.
   const drape=Math.max(0,1-Math.abs(p.y-mid)/.24);
   delta.x+=p.x*(.11+.09*drape)*bodyMask;
   const fold=.006*Math.cos(p.x*55+.7*Math.sin(p.y*12));
   delta.z+=Math.sign(p.z)*(.014+.013*drape+fold)*bodyMask;
  }
  result[i*3]+=delta.x;result[i*3+1]+=delta.y;result[i*3+2]+=delta.z;
 }
 const geometry=new T.BufferGeometry();geometry.setAttribute('position',new T.BufferAttribute(result,3));geometry.setIndex(Array.from(part.index));geometry.computeVertexNormals();
 part.pos=result;part.normal=geometry.getAttribute('normal').array;
}
