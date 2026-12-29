const sharp=require(process.argv[3] || 'sharp');
const path=require('node:path');const fs=require('node:fs');
if(!process.argv[2])throw new Error('Usage: node prepare-textures.cjs SOURCE_DIRECTORY [installed sharp module]'); const root=path.resolve(process.argv[2]),out=path.join(root,'prepared-textures');fs.mkdirSync(out,{recursive:true});
(async()=>{
 for(const id of ['fern_02']){
  const folder=path.join(root,id,'textures'),diff=path.join(folder,id+'_diff_1k.jpg'),a=path.join(folder,id+'_alpha_1k.png');
  const dm=await sharp(diff).metadata(),am=await sharp(a).metadata();const scale=512/Math.max(dm.width,dm.height),w=Math.round(dm.width*scale),h=Math.round(dm.height*scale);
  const alpha=await sharp(a).greyscale().resize(w,h,{fit:'fill'}).raw().toBuffer();const rgb=await sharp(diff).removeAlpha().resize(w,h,{fit:'fill'}).raw().toBuffer();const rgba=Buffer.alloc(w*h*4);let trans=0;
  for(let i=0;i<w*h;i++){rgba[i*4]=rgb[i*3];rgba[i*4+1]=rgb[i*3+1];rgba[i*4+2]=rgb[i*3+2];rgba[i*4+3]=alpha[i];if(alpha[i]<128)trans++}
  await sharp(rgba,{raw:{width:w,height:h,channels:4}}).png({compressionLevel:9}).toFile(path.join(out,id+'_rgba.png'));
  await sharp(path.join(folder,id+'_nor_gl_1k.jpg')).resize(w,h,{fit:'fill'}).jpeg({quality:86}).toFile(path.join(out,id+'_normal.jpg'));
  console.log(id,dm.width,dm.height,am.width,am.height,w,h,'transparent fraction',trans/(w*h));
 }
 await sharp(path.join(root,'palm_tree_bark/textures/palm_tree_bark_diff_1k.jpg')).resize({width:512,height:1024,fit:'inside',withoutEnlargement:true}).jpeg({quality:85}).toFile(path.join(out,'palm_bark.jpg'));
})().catch(e=>{console.error(e);process.exitCode=1});
