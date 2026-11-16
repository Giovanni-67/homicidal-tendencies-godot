"""Archive only replaced generated cast textures, after scene reimport releases their UIDs."""
import hashlib
import json
import shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
source=(ROOT/'assets/cast/textures').resolve()
archive=(ROOT/'art-source/cast/unused-prepared-textures').resolve()
assert source.is_relative_to(ROOT) and archive.is_relative_to(ROOT/'art-source/cast')
used={r['path'] for r in json.loads((ROOT/'assets/cast/manifest.json').read_text())['textures']}
archive.mkdir(exist_ok=True)
moved=0
for file in source.iterdir():
 name=file.name[:-7] if file.name.endswith('.import') else file.name
 if not name.endswith('.png') or 'assets/cast/textures/'+name in used:continue
 assert not file.is_symlink() and file.resolve().parent==source
 dest=archive/file.name
 if dest.exists() and dest.read_bytes()!=file.read_bytes():
  dest=archive/(hashlib.sha256(file.read_bytes()).hexdigest()[:12]+'-'+file.name)
 shutil.move(str(file),str(dest))
 moved+=1
print(json.dumps({'moved':moved}))
