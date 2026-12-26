#!/usr/bin/env python3
"""Write *candidate copies* only; never modify the active App source.

Call-site translations are keyed by their checked full-source SHA and ordinal.
Run with a separate empty scratch project path. These copies do not admit a
locale or apply a pin. Review and integrate only after the complete package
content and device gates are satisfied.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent.parent

def skip_string(s,i):
    quote=s[i]; i+=1
    while i<len(s):
        if s[i]=='\\': i+=2; continue
        if s.startswith('${',i):
            i=skip_group(s,i+1)+1;continue
        if s[i]==quote:return i+1
        i+=1
    raise ValueError('unterminated string')

def skip_group(s,i):
    pairs={'(':')','{':'}','[':']'}
    end=pairs[s[i]]
    i+=1
    while i<len(s):
        c=s[i]
        if s.startswith('//',i):
            e=s.find('\n',i)
            i=len(s) if e<0 else e+1;continue
        if s.startswith('/*',i):
            e=s.find('*/',i)
            assert e>=0
            i=e+2;continue
        if c in ('"',"'"):
            i=skip_string(s,i);continue
        if c in pairs:
            i=skip_group(s,i)+1;continue
        if c==end:return i
        i+=1
    raise ValueError('unterminated group')

def source(path):
    data=(ROOT/path).read_bytes()
    if hashlib.sha256(data).hexdigest()!=receipt['files'][path]:
        raise ValueError('Source changed: '+path)
    return data.decode()

def output(path,text):
    target=dest/path
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_text(text)

def inject_calls(s,fn,table,offset):
    table=dict((int(i),v) for i,v in (line.split('\t',1) for line in (HERE/table).read_text().splitlines()))
    spans=[]
    for match in re.finditer(r'\b'+fn+r'\(',s):
        opening=match.end()-1
        if s[opening+1:].lstrip().startswith('String '):continue
        end=skip_group(s,opening)
        spans.append((opening,end))
    assert len(spans)==len(table),(fn,len(spans),len(table))
    for i,(_,end) in reversed(list(enumerate(spans,offset))):
        value=table[i]
        expr=value[1:] if value.startswith('@') else json.dumps(value,ensure_ascii=False)
        j=end
        while s[j-1].isspace():j-=1
        if s[j-1]==',':
            s=s[:j]+' '+expr+','+s[j:]
        else:
            s=s[:j]+', '+expr+s[j:]
    return s

args=argparse.ArgumentParser()
args.add_argument('--output',type=Path,required=True)
dest=args.parse_args().output.resolve()
assert dest!=ROOT and ROOT not in dest.parents
receipt=json.loads((HERE/'source-receipt.json').read_text())

path='lib/l10n/playback_copy.dart'
s=inject_calls(source(path),'_pick','manual-playback.tsv',1)
s=s.replace('String ptBr, String fr)', 'String ptBr, String fr, String zh)')
s=s.replace("    if (tag == 'fr') return fr;","    if (tag == 'fr') return fr;\n    if (tag == 'zh-Hans') return zh;")
s=s.replace("'en' || 'es' || 'pt-BR' || 'fr' => core,","'en' || 'es' || 'pt-BR' || 'fr' || 'zh-Hans' => core,")
output(path,s)
path='lib/l10n/mix_website_backup_copy.dart'
s=inject_calls(source(path),'_pick','manual-website-backup.tsv',1)
s=s.replace('String portuguese, String french)', 'String portuguese, String french, String chinese)')
s=s.replace("        'fr' => french,","        'fr' => french,\n        'zh-Hans' => chinese,")
s=s.replace("languageTag == 'pt-BR' || languageTag == 'fr'","languageTag == 'pt-BR' || languageTag == 'fr' || languageTag == 'zh-Hans'")
output(path,s)
path='lib/interval_cue_settings.dart'
s=inject_calls(source(path),'_t','manual-interval.tsv',0)
s=s.replace('String pt, String fr)', 'String pt, String fr, String zh)')
s=s.replace("    'fr' => fr,","    'fr' => fr,\n    'zh-Hans' => zh,")
s=s.replace("locale = ocfStrings(context).localeName.split('_').first.split('-').first;","locale = ocfStrings(context).localeName.replaceAll('_', '-') == 'zh-Hans'\n        ? 'zh-Hans'\n        : ocfStrings(context).localeName.split('_').first.split('-').first;")
output(path,s)
path='lib/labs_milkdrop_gallery.dart'
s=inject_calls(source(path),'_text','manual-visualizer.tsv',0)
s=s.replace('String pt, String fr)', 'String pt, String fr, String zh)')
s=s.replace("    'fr' => fr,","    'fr' => fr,\n    'zh-Hans' => zh,")
s=s.replace('_Copy(Localizations.localeOf(context).languageCode);',"_Copy(Localizations.localeOf(context).toLanguageTag() == 'zh-Hans'\n          ? 'zh-Hans' : Localizations.localeOf(context).languageCode);")
output(path,s)

path='lib/l10n/native_help_copy.dart'
s=source(path)
help=json.loads((HERE/'native-help-zh-Hans.json').read_text())
lines=["  'zh-Hans': {"]
for key,a in help.items():
    lines += [f"    {json.dumps(key)}: (",f"      title: {json.dumps(a['title'],ensure_ascii=False)},","      sections: {"]
    for k,sec in a['sections'].items():
        lines += [f"        {json.dumps(k)}: (",f"          title: {json.dumps(sec['title'],ensure_ascii=False)},","          paragraphs: ["]
        lines += [f"            {json.dumps(p,ensure_ascii=False)}," for p in sec['paragraphs']]
        lines += ["          ],","        ),"]
    lines += ["      },","    ),"]
lines += ["  },"]
pos=s.rfind('};')
output(path,s[:pos]+'\n'.join(lines)+'\n'+s[pos:])
print('candidate copies only:',dest)

# Inactive presentation-only branches. Deliberately do not change OcfLanguage,
# package admission, Core/Audio readers, supported choices, asset pins or
# official recording language. These are candidate copies for later review.
b=json.loads((HERE/'manual-boundaries-zh-Hans.json').read_text())
def q(v): return json.dumps(v,ensure_ascii=False)
def rep(s,old,new):
    assert old in s, old
    return s.replace(old,new,1)
path='lib/official_page.dart'
s=source(path); c=b['official_page']
s=rep(s,"locale == 'es' ? 'Sesión introductoria'","locale == 'zh-Hans' ? "+q(c['introductorySession'])+" : locale == 'es' ? 'Sesión introductoria'")
s=rep(s,"if (seconds != null) '${(seconds / 60).ceil()} min',","if (seconds != null) locale == 'zh-Hans' ? '${(seconds / 60).ceil()} 分钟' : '${(seconds / 60).ceil()} min',")
learned="    'zh-Hans' => switch (label) {\n"+''.join("      "+k+" => "+q(v)+",\n" for k,v in c.items() if k.startswith('LearnedLabel.'))+"    },\n"
s=rep(s,"    _ => label.text,",learned+"    _ => label.text,")
s=rep(s,"    if (count > 0 && locale == 'fr')","    if (count > 0 && locale == 'zh-Hans') return '$count 次完整收听';\n    if (count > 0 && locale == 'fr')")
s=rep(s,"label: Text(locale == 'es' ? 'Leer el guion en español'","label: Text(locale == 'zh-Hans' ? "+q(c['preparationScript'])+" : locale == 'es' ? 'Leer el guion en español'")
s=rep(s,"Text(locale == 'es'\n                                  ? 'Guion provisional.","Text(locale == 'zh-Hans' ? "+q(c['preparationDisclaimer'])+" : locale == 'es'\n                                  ? 'Guion provisional.")
s=rep(s,"label: Text(locale == 'es' ? 'Leer el guion completo en español'","label: Text(locale == 'zh-Hans' ? "+q(c['fullScript'])+" : locale == 'es' ? 'Leer el guion completo en español'")
s=rep(s,"${locale == 'es' ? 'Inglés'","${locale == 'zh-Hans' ? '英语' : locale == 'es' ? 'Inglés'")
output(path,s)
path='lib/regular_function_transcript.dart'
s=source(path); c=b['regular_function_transcript']
s=rep(s,"    final french = widget.locale == 'fr';","    final french = widget.locale == 'fr';\n    final chinese = widget.locale == 'zh-Hans';")
s=rep(s,"Text(spanish ? 'No se pudo abrir","Text(chinese ? "+q(c['failed'])+" : spanish ? 'No se pudo abrir")
s=rep(s,"Text(spanish ? 'Volver a intentar'","Text(chinese ? "+q(c['retry'])+" : spanish ? 'Volver a intentar'")
s=rep(s,"Text(spanish\n                  ? 'Guion completo provisional,","Text(chinese ? "+q(c['disclaimer'])+" : spanish\n                  ? 'Guion completo provisional,")
output(path,s)
path='lib/regular_guide_preview.dart'
s=source(path); c=b['regular_guide_preview']
s=rep(s,"      _ => null,\n    };\n  }\n  OfficialGuide? guide","      'zh-Hans' => "+q(c['preparationInstructions'])+",\n      _ => null,\n    };\n  }\n  OfficialGuide? guide")
s=rep(s,"    'fr' => 'Traduction provisoire',","    'fr' => 'Traduction provisoire',\n    'zh-Hans' => "+q(c['badge'])+",")
output(path,s)
path='lib/regular_morning_cues.dart'
s=source(path); c=b['regular_morning_cues']
lines=''.join("    ('zh-Hans', "+q(k)+") => "+q(v)+",\n" for k,v in c.items())
s=rep(s,"    _ => source,",lines+"    _ => source,")
output(path,s)
path='lib/reality_practice.dart'
s=source(path); c=b['reality_practice']
lines=["  'zh-Hans' => ("]
lines += [f"    {key}: {q(c[key])}," for key in ('question','intro','choose','heading','other')]
lines+=["    tips: const ["]
lines += [f"      ({q(title)}, {q(text)})," for title,text in c['tips']]
lines+=["    ],","  ),"]
s=rep(s,"  _ => (","\n".join(lines)+"\n  _ => (")
output(path,s)
for path,replacements in {
'lib/l10n/timeline_options_copy.dart':[("    'fr' => const Locale('fr'),","    'fr' => const Locale('fr'),\n    'zh-Hans' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),")],
'lib/l10n/practice_boundary_copy.dart':[("const {'es', 'pt_BR', 'pt-BR', 'fr'}.contains(copy.localeName)","const {'es', 'pt_BR', 'pt-BR', 'fr', 'zh_Hans', 'zh-Hans'}.contains(copy.localeName)")],
'lib/l10n/narration_language.dart':[("  'fr' => const Locale('fr'),","  'fr' => const Locale('fr'),\n  'zh-Hans' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),")],
'lib/listening_help.dart':[("      'fr' => 'fr',","      'fr' => 'fr',\n      'zh-Hans' => 'zh-Hans',")],
'lib/privacy_policy_page.dart':[("      'fr' => 'assets/legal/android-privacy-fr.md',","      'fr' => 'assets/legal/android-privacy-fr.md',\n      'zh-Hans' => 'assets/legal/android-privacy-zh-Hans.md',")],
'lib/about.dart':[("'es' || 'pt-BR' || 'fr' => true,","'es' || 'pt-BR' || 'fr' || 'zh-Hans' => true,")],
'lib/translation_report.dart':[("(locale != 'es' && locale != 'pt-BR' && locale != 'fr')","(locale != 'es' && locale != 'pt-BR' && locale != 'fr' && locale != 'zh-Hans')")],
}.items():
    s=source(path)
    for old,new in replacements:s=rep(s,old,new)
    output(path,s)
print('Presentation boundary candidate copies prepared; no admission change.')
