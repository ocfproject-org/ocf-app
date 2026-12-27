from pathlib import Path
from importlib import import_module
import hashlib
import json
import sys
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from desktop_promotion import ownership_marker
from bundled_history_snapshot import freeze_bundled_changelog
from release_plan_receipt import PREFIX
sync=import_module('sync-repository-changelog')
old='# Changelog\n\n## Unreleased\n\n- Keep this.\n\n## 0.1.0-alpha.139 — private preview\n\n- Old source.\n'

def release(n,sha,previous,history,*,draft=False):
    version=f'0.1.0-alpha.{n}';tag='v'+version
    notes=f'# OCF App {version}\n\nTest release.\n\n## Fixes\n\n- Verified change {n}.\n\nSource: {sha}\nPrevious release source: {previous}\n'
    marker=f'{PREFIX} {tag} {sha} {previous} {hashlib.sha256(notes.encode()).hexdigest()} {hashlib.sha256(history.encode()).hexdigest()} -->'
    return {'tag_name':tag,'draft':draft,'prerelease':True,'published_at':'2026-12-26T17:00:00Z','body':notes+'\n'+ownership_marker(sha)+'\n'+marker+'\n'+freeze_bundled_changelog(history.encode(),marker)+'\n'}

class SyncRepositoryChangelogTests(unittest.TestCase):
    def test_exact_backfill_preserves_unreleased_and_old(self):
        a,b,c='a'*40,'b'*40,'c'*40
        chapter='## 0.1.0-alpha.141 — public prerelease\n\n- Verified change 141.\n'
        snapshot=chapter+'\n'+old[old.index('## Unreleased'):]
        snapshot='# Changelog\n\n'+snapshot
        row=release(141,a,b,snapshot)
        result,n,source,digest,count=sync.reconcile(old,[row],{'v0.1.0-alpha.141':a},[a,b,c])
        self.assertEqual((n,source,count),(141,a,1));self.assertEqual(result.count('## Unreleased'),1)
        self.assertLess(result.index('## Unreleased'),result.index('## 0.1.0-alpha.141'))
        self.assertIn(old[old.index('## 0.1.0-alpha.139'):].rstrip(),result)
        self.assertEqual(sync.reconcile(result,[row],{'v0.1.0-alpha.141':a},[a,b,c])[0],result)

    def test_late_publication_and_draft_exclusion(self):
        a,b,c='a'*40,'b'*40,'c'*40
        latest=release(142,a,b,old+'\n## 0.1.0-alpha.142 — public prerelease\n\n- Verified change 142.\n')
        late=release(141,b,c,old+'\n## 0.1.0-alpha.141 — public prerelease\n\n- Verified change 141.\n')
        draft=release(143,c,b,old+'\n## 0.1.0-alpha.143 — public prerelease\n\n- Verified change 143.\n',draft=True)
        result,*rest=sync.reconcile(old,[draft,latest,late],{'v0.1.0-alpha.142':a,'v0.1.0-alpha.141':b,'v0.1.0-alpha.143':c},[a,b,c])
        self.assertIn('Verified change 141',result);self.assertIn('Verified change 142',result);self.assertNotIn('Verified change 143',result)
        self.assertEqual(rest[-1],2)

    def test_reject_wrong_tag_and_modified_receipt(self):
        a,b='a'*40,'b'*40
        r=release(141,a,b,old+'\n## 0.1.0-alpha.141 — public prerelease\n\n- Verified change 141.\n')
        for row,sha in [(r,b),(dict(r,body=r['body'].replace('Verified change','Unverified change',1)),a)]:
            with self.assertRaises(ValueError):sync.reconcile(old,[row],{'v0.1.0-alpha.141':sha},[a,b])

    def test_workflow_no_loop_without_skipping_product_release(self):
        root=Path(__file__).resolve().parents[2]
        workflow=(root/'.github/workflows/app-release-candidates.yml').read_text();self.assertIn('paths-ignore: ["CHANGELOG.md"]',workflow);self.assertIn('workflow_dispatch:',workflow)
        sync_workflow=(root/'.github/workflows/repository-changelog-sync.yml').read_text();self.assertIn('workflow_run:',sync_workflow);self.assertIn('workflows: ["App release candidates"]',sync_workflow);self.assertNotIn('contents: write',sync_workflow)


    def test_locale_reconciliation_copies_only_exact_maintenance(self):
        root=Path(__file__).resolve().parents[2]
        md=(root/'CHANGELOG.md').read_text()
        future='0.1.0-alpha.999'
        extra=f"\n## {future} — public prerelease\n\nTest release.\n\nInstallation and updates\n\n- Maintenance release. No user-facing app changes.\n"
        for locale,path in sync.PACK_PATHS.items():
            raw=(root/path).read_bytes()
            generated=sync.reconcile_pack(md+extra,raw,locale)
            before=json.loads(raw)['notes'];after=json.loads(generated)['notes']
            self.assertEqual({v:after[v] for v in before},before)
            self.assertEqual(after[future]['blocks'],before[sync.TEMPLATE_VERSION]['blocks'])
            self.assertEqual(sync.reconcile_pack(md+extra,generated,locale),generated)
            with self.assertRaisesRegex(ValueError,'feature translation'):
                sync.reconcile_pack(md+extra.replace('Maintenance release. No user-facing app changes.','New functionality.'),raw,locale)

    def test_alternative_whole_chapters_require_identical_reviewed_bullets(self):
        def receipt(bullets):
            blocks=['Test release.','Installation and updates',*bullets]
            return {'source_sha256':sync.notes.fingerprint('public prerelease',blocks),
                    'blocks':blocks,'locales':{locale:{'title_suffix':'— public prerelease',
                    'blocks':['Test release.','Installation and updates',*bullets]}
                    for locale in sync.notes.SUPPORTED}}
        first,second='• Exact change A.','• Exact change B.'
        single_a,single_b,aggregate=receipt([first]),receipt([second]),receipt([first,second])
        manifest={'schema':1,'chapters':[single_a,single_b,aggregate]}
        self.assertEqual(len(sync.parse_feature_templates(json.dumps(manifest))),3)
        aggregate['locales']['fr']['blocks'][-1]='• Inconsistent translation.'
        with self.assertRaisesRegex(ValueError,'Overlapping reviewed chapter bullet translations disagree'):
            sync.parse_feature_templates(json.dumps(manifest))
        manifest['chapters'][-1]=receipt([first,first])
        with self.assertRaisesRegex(ValueError,'Duplicate reviewed bullet in one chapter'):
            sync.parse_feature_templates(json.dumps(manifest))

    def test_release_guard_exact_additions_and_unrelated_changes(self):
        root=Path(__file__).resolve().parents[2]
        md=(root/'CHANGELOG.md').read_text()
        extra="\n## 0.1.0-alpha.999 — public prerelease\n\nTest release.\n\nInstallation and updates\n\n- Maintenance release. No user-facing app changes.\n"
        a,b='a'*40,'b'*40
        old={'CHANGELOG.md':md.encode()};new={'CHANGELOG.md':(md+extra).encode()}
        for locale,path in sync.PACK_PATHS.items():
            old[path]=(root/path).read_bytes()
            new[path]=sync.reconcile_pack(md+extra,old[path],locale)
        paths=list(new)
        def git(*args):
            if args[0]=='diff':return "\n".join(paths).encode()
            ref,path=args[1].split(':',1)
            return (old if ref==a else new)[path]
        self.assertTrue(sync.is_reconciliation(git,a,b))
        paths.append('lib/app.dart')
        self.assertFalse(sync.is_reconciliation(git,a,b))
        paths.pop()
        path=next(iter(sync.PACK_PATHS.values()))
        new[path]=new[path].replace(b'0.1.0-alpha.295',b'0.1.0-alpha.294',1)
        self.assertFalse(sync.is_reconciliation(git,a,b))
