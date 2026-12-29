from pathlib import Path
from PIL import Image,ImageOps,ImageDraw,ImageFont,ImageEnhance
import sys
root=Path(sys.argv[1] if len(sys.argv)>1 else ".playtest/sources")
out=root/"prepared";out.mkdir(exist_ok=True)
resample=Image.Resampling.LANCZOS
def img(name):return Image.open(root/name).convert("RGB")
# Keep actual scanned wood pores/grain and actual textile weave, not fabricated material scans.
for name,to,size in [('oak_veneer_01_Diffuse.jpg','oak.jpg',512),('oak_veneer_01_nor_gl.jpg','oak-normal.jpg',512),('terlenka_Diffuse.jpg','shade.jpg',512)]:
 i=img(name);i.thumbnail((size,size),resample);i.save(out/to,quality=88,subsampling=0,optimize=True)
tile=256;atlas=Image.new('RGB',(1024,1024),(105,100,90));normal=Image.new('RGB',atlas.size,(128,128,255))
cloth=ImageOps.grayscale(img("book_pattern_col1.jpg")).resize((tile,tile),resample)
# Equalize gently to retain woven pixel variation without darkening all cover colors.
cloth=ImageOps.autocontrast(cloth,cutoff=3)
normal_tile=img("book_pattern_nor_gl.jpg").resize((tile,tile),resample)
palette=[((43,21,22),(139,72,65)),((33,43,34),(103,129,86)),((27,43,56),(79,119,145)),((59,43,29),(167,133,87)),((39,39,43),(108,113,113))]
names=['REFERENCE','FIELD NOTES','INDEX','RECORDS','FILES']
# Atlas row positions (UV conversion is done in the mesh builder).
def paste(im,index):atlas.paste(im,((index%4)*tile,(index//4)*tile))
def paste_normal(im,index):normal.paste(im,((index%4)*tile,(index//4)*tile))
for i,(dark,light) in enumerate(palette):
 cover=ImageOps.colorize(cloth,dark,light)
 paste(cover,i);paste_normal(normal_tile,i)
 # A narrow spine painted in its real aspect ratio, then expanded in the atlas;
 # mapped back onto a narrow 3D spine, so type is not horizontally distorted.
 spine=cover.resize((76,256),resample)
 d=ImageDraw.Draw(spine); gold=(205,178,125); pale=(232,218,184)
 for y in [18,23,216,224]:d.line((8,y,67,y),fill=gold,width=1)
 d.rectangle((9,43,66,75),outline=(170,155,121),width=1)
 small=ImageFont.load_default(size=12)
 d.text((38,59),f"VOL {i+1}",font=small,anchor='mm',fill=pale)
 title=Image.new('RGBA',(126,23));td=ImageDraw.Draw(title);td.text((63,11),names[i],font=ImageFont.load_default(size=13),fill=pale,anchor='mm')
 title=title.rotate(90,expand=True);spine.paste(title,(26,83),title)
 d=ImageDraw.Draw(spine);d.line((14,239,62,239),fill=gold,width=2)
 paste(spine.resize((tile,tile),resample),5+i);paste_normal(normal_tile,5+i)
# Actual open-book page photograph: crop a single light stack (no photographed cover edges),
# gently lift brightness, rotate if needed so lines follow the actual page layers.
page=img('book_pattern_page.jpg')
w,h=page.size
page=page.crop((round(w*.05),round(h*.23),round(w*.96),round(h*.30))).resize((tile,tile),resample)
page=ImageEnhance.Brightness(page).enhance(1.18)
page=page.rotate(90)
paste(page,10)
atlas.save(out/'book-atlas.jpg',quality=92,subsampling=0,optimize=True)
normal.save(out/'book-atlas-normal.jpg',quality=86,subsampling=0,optimize=True)
print('Prepared texture bytes:',[(p.name,p.stat().st_size) for p in sorted(out.iterdir())])
