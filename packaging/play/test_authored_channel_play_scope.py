import json, tempfile, subprocess, unittest, hashlib
from pathlib import Path
import admission as a
from authored_compact_source import AuthoredSourceProof, REGISTRY, FRAGMENTS
from public_release_history import PublicHistoryEntry
from cumulative_notes import render
from cumulative_exact_additional_scope import REVIEWED, validate
from publisher import Hold, canonical, sha
from authored_channel_play_scope import PATH, load

REVIEW=a.ROOT/PATH
VERSION='0.1.0-alpha.9991'
BASE_VERSION='0.1.0-alpha.9990'
ANDROID='feature-android-test-visible.txt'
class AuthoredScopeTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.repo=Path(self.tmp.name)
        self.git('init','-q','-b','main'); self.git('config','user.name','Synthetic note fixture');self.git('config','user.email','test@example.invalid')
        self.write('README',b'before');self.base=self.commit()
        manifest=json.loads(REVIEW.read_bytes());registry=json.loads((a.ROOT/REGISTRY).read_bytes())['fragments']
        self.entries={name:registry[name] for name in manifest['fragments']}
        self.entries[ANDROID]={'text':'Android adds a visible setting.', 'source_sha256':sha(b'Android adds a visible setting.\n'),
                              'locales':{l:'Android adds a visible setting.' for l in a.LOCALES if l!='en-US'}}
        self.manifest=manifest
        for name,row in self.entries.items(): self.write(FRAGMENTS+name,(row['text']+'\n').encode())
        self.write(REGISTRY,canonical({'schema':1,'fragments':self.entries}))
        self.unreviewed=self.commit()
        self.write(PATH,canonical(manifest)); self.source_commit=self.commit()
        self.blocks={lang:['Test release.'] for lang in a.LOCALES}
        for category,title in [('feature','New features'),('fix','Fixes'),('install','Installation and updates')]:
            names=[n for n in sorted(self.entries) if n.startswith(category+'-')]
            if not names:continue
            for lang in self.blocks:
                self.blocks[lang].append(title)
                self.blocks[lang].extend('• '+(self.entries[n]['text'] if lang=='en-US' else self.entries[n]['locales'][lang]) for n in names)
        self.markdown='## '+VERSION+' — public prerelease\n\n'+'\n\n'.join(x.replace('• ','- ',1) if x.startswith('• ') else x for x in self.blocks['en-US'])+'\n'
        self.source=a.localized.parse_release_notes(self.markdown);self.fp=a.localized.fingerprint(self.source[VERSION]['title'],self.blocks['en-US'])
        self.packs={l:{'schema':1,'locale':l,'notes':{VERSION:{'title':self.source[VERSION]['title'],'blocks':self.blocks[l].copy(),'source_sha256':self.fp}}} for l in a.LOCALES if l!='en-US'}
        self.entry=PublicHistoryEntry(VERSION,self.source_commit,self.base,self.markdown)
    def git(self,*args):return subprocess.check_output(['git','-C',str(self.repo),*args],text=True).strip()
    def write(self,path,raw):
        p=self.repo/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(raw)
    def commit(self):self.git('add','.');self.git('commit','-qm','synthetic reviewed source');return self.git('rev-parse','HEAD')
    def proof(self,entry):return AuthoredSourceProof(self.repo,[entry],localized=a.localized,parse_legacy=a.staged_notes.sync.parse_feature_templates)
    def scope(self,entry=None,primary=None):
        entry=entry or self.entry
        return load(entry,self.source,self.packs,primary,localized=a.localized,fragment_proof=self.proof(entry))
    def test_current_ordinary_path_keeps_all_android_and_excludes_exact_reviewed_non_android_notes(self):
        notes,p,kind=render(self.markdown.encode(),self.packs,{'version':VERSION,'build':9991},{'build':9990,'source':self.base},[self.entry],scope_loader=self.scope,
                            localized=a.localized,regions=a.LOCALES,maintenance=a.MAINTENANCE_BLOCKS,channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE)
        self.assertEqual(kind,'source-bound-cumulative-complete')
        self.assertEqual(len(p['selected']),1);self.assertEqual(len(p['skipped']),len(self.manifest['fragments']))
        self.assertTrue(all(n['text']=='• Android adds a visible setting.' for n in notes))
    def test_old_source_cannot_acquire_new_scope_retrospectively(self):
        entry=PublicHistoryEntry(VERSION,self.unreviewed,self.base,self.markdown)
        self.assertIsNone(self.scope(entry))
    def test_exact_translation_mismatch_holds(self):
        idx=next(i for i,v in enumerate(self.blocks['en-US']) if v.startswith('• ') and i!=2)
        self.packs['es']['notes'][VERSION]['blocks'][idx]='• Different meaning.'
        with self.assertRaisesRegex(Hold,'locale hashes differ'): self.scope()
    def test_duplicate_prior_scope_holds(self):
        original=self.scope()
        with self.assertRaisesRegex(Hold,'Overlapping'):self.scope(primary=original)
    def test_manifest_cannot_classify_an_android_fragment(self):
        name=ANDROID;row=self.entries[name];self.manifest['fragments'][name]={'reason':'apple-only','source_sha256':row['source_sha256'],'original_sha256':{l:sha(('• '+(row['text'] if l=='en-US' else row['locales'][l])).encode()) for l in a.LOCALES}}
        self.write(PATH,canonical(self.manifest));entry=PublicHistoryEntry(VERSION,self.commit(),self.base,self.markdown)
        with self.assertRaisesRegex(Hold,'Unreviewed authored platform fragment identity'):self.scope(entry)
    def test_actual_392_exact_historical_manifest_not_current(self):
        path=a.ROOT/'release-notes/play-cumulative-exact-additional-scope/0.1.0-alpha.392.json'
        raw=path.read_bytes();m=json.loads(raw)
        self.assertEqual(m,REVIEWED['0.1.0-alpha.392'])
        self.assertEqual([r['index'] for r in m['excluded']],[2,3,5])
        entry=PublicHistoryEntry(m['version'],m['source'],m['previous'],'')
        with self.assertRaisesRegex(Hold,'cannot exclude current/future release'):
            validate(raw,entry,m['version'],{}, {},None,localized=a.localized,fragment_proof=self.proof(self.entry))
if __name__=='__main__':unittest.main()
