"""Rebuild the apartment's two CC0-derived upholstery maps and original rug.
Offline art-source tool; needs existing Pillow/NumPy, never called by game/CI.
Run from any directory, against this checkout's already-reviewed inputs.
"""
from pathlib import Path
import hashlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/materials/apartment"
OUT.mkdir(parents=True, exist_ok=True)
INPUTS = [
    ("sofa_02/textures/sofa_02_diff_2k.jpg", "home_sofa_taupe.jpg",
     "d37c3c65d2bc4dfb9c61b8355cc0e5e0e92e34ae6affa819daa1cabe03d9e135",
     (133, 114, 91), True),
    ("modern_arm_chair_01/textures/modern_arm_chair_01_pillow_diff_2k.jpg", "home_chair_sage.jpg",
     "20a8b41bd14552643c1355587ec1198cb8c5f1f7dea50dc71dbb0f6a826adfc1",
     (112, 132, 120), False),
]

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def upholstery():
    for rel, name, expected, tone, preserve_wood in INPUTS:
        source = ROOT / "assets/props/interiors" / rel
        if sha(source) != expected:
            raise RuntimeError(f"Source digest changed: {source}")
        rgb = np.asarray(Image.open(source).convert("RGB").resize((768, 768), Image.Resampling.LANCZOS), dtype=np.float32)
        lum = 0.2126*rgb[..., 0]+0.7152*rgb[..., 1]+0.0722*rgb[..., 2]
        # Lift extremely dark dyed leather while retaining actual seam and
        # creased surface contrast. Old UVs, original normal and AO stay.
        factor = np.clip((np.maximum(lum, 0.5)/16.0)**0.45, 0.38, 1.65)
        y, x = np.indices(lum.shape)
        grain = 1.2*np.sin(x*np.pi/2)+1.4*np.sin(y*np.pi/2)
        recolor = np.asarray(tone)[None, None, :]*factor[..., None]+grain[..., None]
        if preserve_wood:
            # The sofa's original UV atlas also contains reddish timber.
            # Preserve those pixels with a gradual chromatic mask. The two
            # actual sofa meshes share this atlas (base includes back/arms).
            mask = np.clip((rgb[..., 0]-rgb[..., 1]-4)/12, 0, 1)*np.clip((rgb[..., 0]-rgb[..., 2]-4)/12, 0, 1)
            recolor = rgb*mask[..., None]+recolor*(1-mask[..., None])
        softened = np.asarray(Image.fromarray(np.uint8(np.clip(recolor, 0, 255))).filter(ImageFilter.GaussianBlur(0.28)))
        Image.fromarray(softened).save(OUT/name, quality=88, subsampling=0, optimize=True)

def rug():
    w,h=768,608
    mat=Image.new("RGB",(w,h),"#baac91")
    d=ImageDraw.Draw(mat)
    # Original coastal flatweave: wide weathered blue-green binding, subtle
    # twin ivory inset bands and restrained repeat of small woven lozenges.
    d.rectangle((0,0,w-1,h-1),fill="#5a7371")
    d.rectangle((6,6,w-7,h-7),outline="#d2c3a5",width=4)
    d.rectangle((18,18,w-19,h-19),outline="#9da9a0",width=2)
    d.rectangle((27,27,w-28,h-28),fill="#788b82")
    d.rectangle((34,34,w-35,h-35),outline="#cfc0a4",width=3)
    d.rectangle((49,49,w-50,h-50),fill="#c7b999")
    d.rectangle((56,56,w-57,h-57),outline="#899a8e",width=2)
    # Discreet woven stripes give a real rug's edge and field distinct scale.
    for a,b in ((75,79),(84,85),(h-85,h-84),(h-80,h-76)):
        d.rectangle((62,a,w-63,b),fill="#83978e")
    for cy in (102,h-103):
        for cx in range(94,w-90,48):
            d.polygon([(cx,cy-7),(cx+14,cy),(cx,cy+7),(cx-14,cy)],fill="#8b9b8d")
            d.polygon([(cx,cy-4),(cx+8,cy),(cx,cy+4),(cx-8,cy)],fill="#cfc0a2")
    # Open center with a barely contrasting pair of broad, alternating
    # heather bands. Avoid a rug that looks like another UI overlay.
    for y in range(140,h-140,38):
        d.rectangle((64,y,w-65,y+12),fill="#c2b392")
    arr=np.asarray(mat,dtype=np.float32)
    rng=np.random.default_rng(7128)
    y,x=np.indices((h,w))
    fiber=1.5*np.cos(x*np.pi)+1.1*np.cos(y*np.pi/2)+rng.normal(0,1.3,(h,w))
    mottled=Image.fromarray(np.uint8(rng.integers(86,170,(28,34)))).resize((w,h),Image.Resampling.BICUBIC)
    fiber+=(np.asarray(mottled,dtype=np.float32)-128.0)/11.0
    Image.fromarray(np.uint8(np.clip(arr+fiber[...,None],0,255))).save(OUT/"home_living_rug.jpg",quality=87,subsampling=0,optimize=True)

if __name__ == "__main__":
    upholstery()
    rug()
    for p in sorted(OUT.glob("*.jpg")):
        with Image.open(p) as im:
            print(p.relative_to(ROOT), im.size, p.stat().st_size, sha(p))
