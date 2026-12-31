# SPDX-License-Identifier: Apache-2.0
"""Prove metadata-only changes never hide ordinary product changes."""
import copy, hashlib, importlib, json, pathlib, sys, unittest
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
M=importlib.import_module('sync-repository-changelog')

class AppleMetadataOnly(unittest.TestCase):
    def fixture(self,extra=(),mutate=None):
        before,after='a'*40,'b'*40;key=M.APPLE_COPYRIGHT_FRAGMENT
        note=b'Copyright correction only.\n'
        old={'schema':1,'fragments':{'existing':{'text':'Preserve'}}}
        new={'schema':1,'fragments':{**copy.deepcopy(old['fragments']),key:{'text':note.decode().strip(),'source_sha256':hashlib.sha256(note).hexdigest(),'locales':{x:'same meaning' for x in ('es','pt-BR','fr','zh-Hans')}}}}
        if mutate:mutate(new)
        paths=M.APPLE_COPYRIGHT_PATHS|set(extra)
        def git(*args):
            if args[0]=='diff':return ('\n'.join(sorted(paths))+'\n').encode()
            ref,path=args[1].split(':',1)
            if path=='release-notes/localized-fragments.json':return json.dumps(old if ref==before else new).encode()
            if path=='release-notes/fragments/'+key:return note
            return b'exact metadata source'
        return git,before,after

    def test_exact_source_only_passes(self):
        self.assertTrue(M.is_no_release(*self.fixture()))
        self.assertTrue(M.is_no_release(*self.fixture(M.APPLE_COPYRIGHT_ROUTE_PATHS)))

    def test_product_or_other_release_changes_fail(self):
        for path in ('lib/main.dart','packaging/guided_android_release_policy.py','android/app/build.gradle.kts','release-notes/fragments/new-feature.txt'):
            self.assertFalse(M.is_no_release(*self.fixture([path])))

    def test_unrelated_note_edit_or_incomplete_review_fails(self):
        for change in (lambda x:x['fragments']['existing'].__setitem__('text','changed'),lambda x:x['fragments'][M.APPLE_COPYRIGHT_FRAGMENT].__setitem__('source_sha256','0'*64),lambda x:x['fragments'][M.APPLE_COPYRIGHT_FRAGMENT]['locales'].pop('fr')):
            self.assertFalse(M.is_no_release(*self.fixture(mutate=change)))

if __name__=='__main__':unittest.main()
