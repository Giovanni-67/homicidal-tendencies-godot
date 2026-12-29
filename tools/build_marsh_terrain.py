#!/usr/bin/env python3
"""Original Mile Nine material fields, exact under-water depth and soft sky cover.

No external image pixels, generative service, model or downloaded assets are
used. The authored value fields are periodic; depth is the exact triangulated
terrain function from scripts/wetland.gd sampled at texel centres. All outputs
are deterministic and shipped as small, ordinary PNG resources.
"""
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
DEFAULT=ROOT/'assets/wetland/terrain-v10'
SEED=901610

def smooth(lo,hi,v):
    t=np.clip((v-lo)/(hi-lo),0.,1.);return t*t*(3.-2.*t)

def value_noise(rng,u,v,nx,ny):
    grid=rng.random((ny,nx),dtype=np.float64)
    x=u*nx;y=v*ny;i=np.floor(x).astype(np.int32);j=np.floor(y).astype(np.int32)
    a=x-i;b=y-j;a=a*a*(3.-2.*a);b=b*b*(3.-2.*b)
    return (grid[j%ny,i%nx]*(1-a)+grid[j%ny,(i+1)%nx]*a)*(1-b)+(grid[(j+1)%ny,i%nx]*(1-a)+grid[(j+1)%ny,(i+1)%nx]*a)*b

def fields(out):
    rng=np.random.default_rng(SEED);n=256
    y,x=np.mgrid[0:n,0:n];u=(x+.5)/n;v=(y+.5)/n
    warp_u=u+.09*(value_noise(rng,u,v,5,5)-.5)
    warp_v=v+.09*(value_noise(rng,u,v,4,5)-.5)
    broad=value_noise(rng,warp_u,warp_v,6,5)
    mottled=value_noise(rng,warp_u,warp_v,13,10)
    chips=value_noise(rng,warp_u,warp_v,32,26)
    grit=value_noise(rng,u,v,82,77)
    grain=value_noise(rng,u,v,128,123)
    # Peat/silt colour strata, small broken mineral granules, and a sparse
    # organic floating-mat / leaf-litter mask. Multiscale cells are warped so
    # this reads as naturally broken deposits, not a regular wave or grid.
    peat=np.clip(.54*broad+.31*mottled+.15*chips,0,1)
    micro=np.clip(.26*mottled+.35*chips+.28*grit+.11*grain,0,1)
    organic=smooth(.43,.66,.65*broad+.35*mottled)*(.30+.70*smooth(.35,.70,chips))
    # Small irregular flattened decomposing leaf/silt fragments, generated
    # in model texture space. Toroidal distance means edges tile exactly.
    flecks=np.zeros((n,n),np.float64)
    for _ in range(235):
        cx,cy=rng.random(2)*n;rx=rng.uniform(.6,2.8);ry=rng.uniform(.4,1.8)
        angle=rng.uniform(0,2*math.pi);ca,sa=math.cos(angle),math.sin(angle)
        dx=(x-cx+n/2)%n-n/2;dy=(y-cy+n/2)%n-n/2
        distance=((dx*ca+dy*sa)/rx)**2+((-dx*sa+dy*ca)/ry)**2
        flecks=np.maximum(flecks,(1.-smooth(.45,1.15,distance))*rng.uniform(.35,1.))
    organic=np.clip(organic*.80+flecks*.56,0,1)
    packed=np.round(np.stack((peat,micro,organic),axis=-1)*255.).astype(np.uint8)
    Image.fromarray(packed,'RGB').save(out/'marsh_fields.png',optimize=True,compress_level=9)

def bank_edge(z,side,inner):
    phase=np.where(side<0,.95,3.1)
    coves=.52*np.sin(z*.52+phase)+.31*np.sin(z*.93-phase)+.17*np.sin(z*1.62+phase)
    return 2.72+coves*.59 if inner else 11.72+coves*.95

def dry_footprint(x,z,center,width,lo,hi):
    lateral=1.-smooth(width-.36,width+.43,np.abs(x-center))
    longitudinal=smooth(lo-.45,lo+.45,z)*(1-smooth(hi-.45,hi+.45,z))
    return np.minimum(lateral,longitudinal)

def ground(x,z):
    side=np.where(x<0,-1,1);inner=bank_edge(z,side,True)
    center=1-smooth(inner-.50,inner+.36,np.abs(x))
    pad=1-smooth(2.4,3.75,np.abs(z-4.8))
    west=dry_footprint(x,z,-2.0-.65*pad+.11*np.sin(z*.73),1.50+.76*pad+.11*np.sin(z*.92),-4.5,10.5)
    north=dry_footprint(x,z,-.5+.12*np.sin(z*.87),3.0+.10*np.cos(z*.66),-13.5,-6.5)
    east=dry_footprint(x,z,5.0+.16*np.sin(z*.68),3.0+.13*np.cos(z*.71),-11.5,-.5)
    east=np.maximum(east,dry_footprint(x,z,7.,1.18,-12.9,-10.))
    dry=np.maximum(center,np.maximum(west,np.maximum(north,east)))
    land=-.028+(.018+.003*np.sin(x*.78+z*.47)*np.cos(z*.69)+.028)*dry
    lip=bank_edge(z,side,False);outer=smooth(np.maximum(11.25,lip-.45),lip+.70,np.abs(x))
    return land+((.10+.024*np.cos(z*.82+side))-land)*outer

def depth_map(out):
    # Eight texels per metre. Encode original mesh height over [-.04,.14]m.
    # The two triangles are interpolated exactly, rather than generating a
    # different ground or assuming all water near x=2.72 is shallow.
    w,h=224,288;cols,rows=40,48
    xx,zz=np.meshgrid(-14.+np.arange(cols+1)*28./cols,-18.+np.arange(rows+1)*36./rows)
    vertices=ground(xx,zz)
    iy,ix=np.mgrid[0:h,0:w];fx=(ix+.5)/w*cols;fz=(iy+.5)/h*rows
    cx=np.minimum(np.floor(fx).astype(int),cols-1);cz=np.minimum(np.floor(fz).astype(int),rows-1)
    tx=fx-cx;tz=fz-cz;a=vertices[cz,cx];b=vertices[cz,cx+1];c=vertices[cz+1,cx];d=vertices[cz+1,cx+1]
    level=np.where(tx+tz<=1,a+(b-a)*tx+(c-a)*tz,d+(c-d)*(1.-tx)+(b-d)*(1.-tz))
    assert level.min()>=-.04 and level.max()<=.14
    encoded=np.round((level+.04)/.18*255.).astype(np.uint8)
    Image.fromarray(encoded,'L').save(out/'marsh_depth.png',optimize=True,compress_level=9)

def clouds(out):
    # One small equirectangular additive cloud cover, static and low contrast.
    # Broad soft wisps in a humid Florida sky, no HDR/SSR/animated cloud pass.
    rng=np.random.default_rng(SEED+27);w,h=512,256
    y,x=np.mgrid[0:h,0:w];u=(x+.5)/w;v=(y+.5)/h
    warp=u+.032*(value_noise(rng,u,v,10,6)-.5)
    base=.59*value_noise(rng,warp,v,12,5)+.28*value_noise(rng,warp,v,25,11)+.13*value_noise(rng,warp,v,50,21)
    wisps=smooth(.46,.73,base)
    horizon=smooth(.04,.15,v)*(1.-smooth(.38,.50,v))
    # The sky material adds this small luminance to its own sky gradient.
    value=np.clip(wisps*horizon*.49,0,.49)
    img=np.round(value*255.).astype(np.uint8)
    Image.fromarray(img,'L').save(out/'marsh_clouds.png',optimize=True,compress_level=9)

def main():
    a=argparse.ArgumentParser();a.add_argument('--out',type=Path,default=DEFAULT);args=a.parse_args();out=args.out;out.mkdir(parents=True,exist_ok=True)
    fields(out);depth_map(out);clouds(out)
    records=[]
    for filename in ['marsh_fields.png','marsh_depth.png','marsh_clouds.png']:
        p=out/filename;data=p.read_bytes();records.append({'file':filename,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'size':list(Image.open(p).size),'origin':'original deterministic procedural data; no third-party image pixels','license':'CC0-1.0'})
    assert sum(r['bytes'] for r in records)<=250000,records
    manifest={'schema':1,'method':'tools/build_marsh_terrain.py','base_geometry_sha':'1e074c725d284c64995d0f5b26828bf6da4aa534','reference_only':['https://www.nps.gov/bicy/planyourvisit/kirby-storter-roadside-park.htm','https://www.nps.gov/ever/learn/nature/freshwaterslough.htm','https://www.nps.gov/thingstodo/walk-the-anhinga-trail.htm','https://www.nps.gov/ever/learn/nature/marlprairie.htm'],'assets':records,'total_bytes':sum(r['bytes'] for r in records)}
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf8');print(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
