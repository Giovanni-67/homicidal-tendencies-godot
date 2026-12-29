"""Original tiny weathered dock grain. No photographs or source assets.
The PNG is periodic and contains no plank seams; the dock shader lays out
staggered world-scale boards, so a seam never repeats with the wood grain.
"""
import math, random, struct, sys, zlib, hashlib
from pathlib import Path
OUT=Path(__file__).resolve().parents[1]/'assets/materials/polish/harbor_dock_grain.png'
N=256

def chunk(kind,data):
 return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)

def build():
 rng=random.Random(42116)
 phases=[rng.random()*math.tau for _ in range(11)]
 scan=bytearray()
 for j in range(N):
  scan.append(0)
  y=j/N*math.tau
  for i in range(N):
   x=i/N*math.tau
   # Smoothly twisted long fibers and finer layered grain. Every harmonic
   # repeats exactly at the edges; small weathered pits break uniformity.
   warp=.48*math.sin(x+phases[0])+.19*math.sin(2*x+y+phases[1])
   fibers=.52*math.sin(23*y+warp)+.24*math.sin(53*y+.35*math.sin(3*x+phases[2])+phases[3])+.12*math.cos(81*y+.18*math.sin(8*x)+phases[4])
   stains=.7*math.sin(2*x+3*y+phases[5])+.3*math.sin(5*x-7*y+phases[6])
   tiny=math.sin(61*x+73*y+phases[7])*math.cos(79*x-47*y+phases[8])
   salt=max(0.0,math.sin(4*x-5*y+phases[9])*.67+math.sin(11*x+9*y+phases[10])*.33)
   v=154 +30*fibers+17*stains+8*tiny+13*salt
   scan.append(max(0,min(255,round(v))))
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',N,N,8,0,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(scan),9))+chunk(b'IEND',b'')

if __name__=='__main__':
 data=build()
 if sys.argv[1:]==['--verify']:assert OUT.read_bytes()==data,'Reviewed dock grain differs from its deterministic source'
 elif not sys.argv[1:]:OUT.write_bytes(data)
 else:raise SystemExit('Usage: build_harbor_dock_texture.py [--verify]')
 assert len(data)<65536
 print('Original harbor grain:',len(data),'bytes SHA256',hashlib.sha256(data).hexdigest())
