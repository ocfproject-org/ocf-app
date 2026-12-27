from pathlib import Path
from importlib import import_module
import hashlib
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
