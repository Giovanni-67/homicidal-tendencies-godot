import hashlib,json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
for item in json.loads((root/'assets/reuse-manifest.json').read_text()):
 p=root/item['path']
 assert hashlib.sha256(p.read_bytes()).hexdigest()==item['sha256'],p
case=json.loads((root/'data/case.json').read_text())
assert len(case['stages'])==5 and len(case['hints'])==5
print('Asset hashes and case data: PASS')
