import hashlib,json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
for item in json.loads((root/'assets/reuse-manifest.json').read_text()):
 p=root/item['path']
 assert hashlib.sha256(p.read_bytes()).hexdigest()==item['sha256'],p
case=json.loads((root/'data/case.json').read_text())
assert len(case['milestones'])==6 and len(case['documents'])==6
for doc in case['documents'].values():
 assert all(doc.get(k) for k in ['title','date','department','fact','pages'])
 assert all(isinstance(page,str) and page.strip() for page in doc['pages'])
assert set(case['statements'])=={'debra','doakes'}
print('Asset hashes and case data: PASS')
