"""Deterministic inactive App ARB translation checkpoint."""
import hashlib, json, sys
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent.parent
source=ROOT/'lib/l10n/app_en.arb'
raw=source.read_bytes()
data=json.loads(raw)
rows=[(k,v) for k,v in data.items() if not k.startswith('@')]
staged=HERE/'messages.tsv'
pieces={}
if staged.exists():
    for line in staged.read_text().splitlines():
        idx,msg=line.split('\t',1)
        n=int(idx)
        assert 0<=n<len(rows) and n not in pieces and msg
        pieces[n]=msg.replace(r'\n','\n')
print('source SHA256',hashlib.sha256(raw).hexdigest(),'completed',len(pieces),'total',len(rows))
if '--assemble' in sys.argv:
    assert len(pieces)==len(rows), 'Do not assemble an incomplete ARB'
    out={'@@locale':'zh_Hans'}
    for i,(k,v) in enumerate(rows):
        out[k]=pieces[i]
        if '@'+k in data: out['@'+k]=data['@'+k]
    (HERE/'app_zh_Hans.arb').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')
