import collections, hashlib, json, pathlib, re, subprocess, sys, yaml
base=pathlib.Path(sys.argv[1]); app=base/'app'; core=base/'core'
loc='zh-Hans'
head='fe3db38788cccd617d3b7176997e98a62fcf802b'
assert subprocess.check_output(['git','-C',str(core),'rev-parse','HEAD'],text=True).strip()==head
sha=lambda b:hashlib.sha256(b).hexdigest()
read=lambda p:json.loads(p.read_bytes())
output={}
def put(path,data):
    p=app/path
    raw=(json.dumps(data,ensure_ascii=False,sort_keys=True,indent=2)+'\n').encode()
    p.write_bytes(raw); output[path]=sha(raw)
def get(p):return read(app/p)
map_file=base/'zh-effective-cue-map-merged.json'
w_file=base/'returned-zh-Hans.json'
m=read(map_file)
assert m['merged_source_commit']==head and m['draft_source_commit']=='c90cf13fb1facad7e815ef2b3a344334bc04bcb1' and m['locale']==loc and not m['production_authorized'] and not m['official_audio_available']
func=m['functions']
assert len(func)==59 and sum(len(x['commands']) for x in func.values())==74
for fid,f in func.items():
    assert sha((core/'locales'/loc/f['source']['file']).read_bytes())==f['source']['sha256']
    for c in f['commands']:
        assert c['spoken_cue'].startswith('启动') and c['display_cue'].startswith('启动'),c['id']
        assert c['spoken_cue'].isprintable() and c['display_cue'].isprintable()
w=read(w_file)
per=collections.defaultdict(list); allsrc=collections.defaultdict(set)
for b in w['batches']:
    src=core/'locales/en-US'/b['file']; translated=core/'locales'/loc/b['file']
    assert sha(src.read_bytes())==b['source_sha256'],b['file']
    content=yaml.safe_load(translated.read_bytes())
    for r in b['units']:
        if not r.get('translation'):continue
        val=content
        for k in r['path']:val=val[int(k)] if isinstance(val,list) else val[k]
        assert val==r['translation'],(b['file'],r['path'])
        per[(b.get('function_id'),r['source'])].append(r)
        allsrc[r['source']].add(val)
assert sum(map(len,per.values()))==2150
canonical=get('assets/catalog/documentation-index.json')
old={'prefix':'assets/catalog/function-locales-draft/'}
prefix=old['prefix']
idx=get(prefix+'fr.json')
idx['locale']=loc
for r in idx['functions']:
    fid=r['function_id']; er=next(e for e in canonical['functions'] if e['function_id']==fid)
    for k in ['title','description']:
        candidates={x['translation'] for x in per[(fid,er[k])]}
        assert candidates=={func[fid][k]},(fid,k)
        r[k]=func[fid][k]
put(prefix+loc+'.json',idx)
browse=get(prefix+'browse-cues-fr.json')
browse['locale']=loc;browse['source_revision']=head
for fid,rows in browse['functions'].items():
    commands={x['id']:x for x in func[fid]['commands']}
    assert set(commands)=={r['command_id'] for r in rows},fid
    for r in rows:r['cue']=commands[r['command_id']]['display_cue']
put(prefix+'browse-cues-'+loc+'.json',browse)
morning=get('assets/practice/morning-cues-fr.json')
morning['locale']=loc;morning['core_revision']=head
for row in morning['subjects']:
    f=func[row['function_id']];row['title']=f['title']
    commands={x['id']:x for x in f['commands']}
    for r in row['commands']:
        c=commands[r['command_id']];assert c['role']==r['role'],r['command_id']
        r['display_cue']=c['display_cue'];r['spoken_cue']=c['spoken_cue']
assert len(morning['subjects'])==59 and sum(len(r['commands']) for r in morning['subjects'])==62
put('assets/practice/morning-cues-'+loc+'.json',morning)
mentions={'Plus Food Less':'OCF-CMD-BOD-010-FOOD-LESS','Plus Empathize':'OCF-CMD-EMO-003-PRIMARY','Plus Manifest':'OCF-CMD-EXP-001-PRIMARY','Plus Cancel':'OCF-CMD-EXP-002-CANCEL','Plus Release':'OCF-CMD-EXP-002-RELEASE','Plus Intuition':'OCF-CMD-EXP-006-PRIMARY','Plus Inflate':'OCF-CMD-EXP-007-PRIMARY','Plus Deflate':'OCF-CMD-EXP-007-DEFLATE'}
commands={c['id']:c for f in func.values() for c in f['commands']}
def preserve_mentions(source,text):
    for en,cid in mentions.items():
        if en not in source:continue
        # App's existing runtime rebinds these canonical English mentions
        # to the exact selected locale display cue by stable command ID.
        if en not in text:
            c=commands[cid]
            for form in set((c['spoken_cue'],c['display_cue'])):
                text=text.replace(form,en)
        assert text.count(en)==source.count(en),(en,source,text)
    return text
prose=get(prefix+'cue-prose-fr.json');prose['locale']=loc
exception=[]
for r in prose['commands']:
    fid=r['function_id'];cid=r['command_id'];cmd=commands[cid]
    for k,pair in r['text'].items():
        src=pair['source']
        matches=per[(fid,src)]
        exact=[x for x in matches if x['command_id']==cid]
        rows=exact or matches
        options={x['translation'] for x in rows}
        if options:
            assert len(options)==1,(fid,cid,k)
            text=next(iter(options))
        elif src=='Follow the steps below.':
            text='请遵循下列步骤。'
            exception.append({'command':cid,'field':k,'kind':'frozen App wrapper exact translation'})
        else:
            assert k=='usage' and cid in ('OCF-CMD-EXP-002-RELEASE','OCF-CMD-EXP-007-PRIMARY','OCF-CMD-EXP-007-DEFLATE')
            text=cmd['usage']
            exception.append({'command':cid,'field':k,'kind':'exact Core resolved usage cue binding; frozen App English source field unchanged'})
        pair['translation']=preserve_mentions(src,text)
assert len(exception)==7
put(prefix+'cue-prose-'+loc+'.json',prose)
extra=get(prefix+'guide-supplement-fr.json');extra['locale']=loc
missing=[]
for r in extra['fields']:
    text=r['source'];suffix=text.split(': ',1)[1] if ': ' in text else ''
    if len(allsrc[text])==1 or (r['address'].split('/')[3]=='duration' and len(allsrc[suffix])==1):continue
    missing.append(text)
unique=list(dict.fromkeys(missing))
rows=[l.split('\t',1) for l in (base/'remaining-supplement.tsv').read_text(encoding='utf-8').splitlines()]
assert len(rows)==len(unique)==60 and list(map(int,(i for i,_ in rows)))==list(range(60))
fallback=dict(zip(unique,(v for _,v in rows)))
durations={
'Learned capability / readiness — permanent':'习得能力 / 就绪状态 — 永久',
'Individual invocation / application — temporary':'单次调用 / 应用 — 暂时',
'Lasting baseline / retained effect — permanent':'持久基准 / 保留效果 — 永久',
'Declared trigger conditions':'规定的触发条件',
'Individual invocation / application — conditional':'单次调用 / 应用 — 有条件',
'Individual invocation / application — persistent':'单次调用 / 应用 — 持续',
'Conditional response episode — temporary':'条件反应过程 — 暂时',
'Lasting baseline / retained effect — persistent':'持久基准 / 保留效果 — 持续'
}
matched=0
for r in extra['fields']:
    src=r['source']; first,sep,suffix=src.partition(': ')
    if len(allsrc[src])==1:
        text=next(iter(allsrc[src]));matched+=1
    elif r['address'].split('/')[3]=='duration' and len(allsrc[suffix])==1:
        text=durations[first]+'：'+next(iter(allsrc[suffix]));matched+=1
    else:text=fallback[src]
    r['translation']=preserve_mentions(src,text)
assert matched==115
put(prefix+'guide-supplement-'+loc+'.json',extra)
receipt={'schema':1,'status':'inactive-disposable-projection','locale':loc,'core_revision':head,'core_effective_map_sha256':sha(map_file.read_bytes()),'core_returned_worklist_sha256':sha(w_file.read_bytes()),'app_baseline':'0ff96ef496d6e9b6b640827aa9dcedfa9066f481','app_guide_english_sha256':sha((app/'assets/catalog/function-guides.json').read_bytes()),'count':{'functions':59,'browse_commands':74,'morning_functions':59,'morning_commands':62,'prose_commands':len(prose['commands']),'prose_fields':sum(len(r['text']) for r in prose['commands']),'supplement_fields':len(extra['fields']),'supplement_exact_core_units':matched,'supplement_app_frozen_unique':len(unique)},'prose_source_wrapper_exceptions':exception,'assets':output}
(base/'receipts/guide.json').write_bytes((json.dumps(receipt,ensure_ascii=False,indent=2)+'\n').encode('utf-8'))
print(json.dumps(receipt['count'],ensure_ascii=False)); print(json.dumps(output,indent=2))
