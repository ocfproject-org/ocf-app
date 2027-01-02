# SPDX-License-Identifier: Apache-2.0
import hashlib, importlib, json, sys, tempfile, unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
M=importlib.import_module('publish-local-preview-draft')
P=M.P
class RuntimeProof(unittest.TestCase):
    def test_exact_runtime_proof_requires_package_binding_and_unchanged_logs(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td); apk=root/'candidate.apk';apk.write_bytes(b'fixture');prep_path=root/'prep.json'
            prep={'tag':'v0.1.0-alpha.396','source':'a'*40,'run_id':1,'run_attempt':1,'release_id':2,'previous':'b'*40};prep_path.write_text(json.dumps(prep))
            logs={'runtime-predecessor-package.txt':'versionCode=2393','runtime-upgrade-package.txt':'versionCode=2396',
                  'runtime-after-downgrade.txt':'versionCode=2396','runtime-downgrade-rejection.log':'INSTALL_FAILED_VERSION_DOWNGRADE',
                  'runtime-crash-buffer.txt':'','runtime-final-start.log':'SUCCESS','runtime-top-resumed.txt':'org.ocfproject.ocf.preview'}
            for name,content in logs.items():(root/name).write_text(content)
            proof={**prep,'schema':1,'kind':'local-signed-preview-upgrade','build':2396,'preparation_sha256':P.digest(prep_path),
                   'candidate_sha256':P.digest(apk),'upgrade':True,'cold_settings_retained':True,'downgrade_rejected':True,'no_app_crash':True,
                   'evidence':{name:P.digest(root/name) for name in logs}}
            path=root/'runtime-proof.json';path.write_text(json.dumps(proof));self.assertEqual(M.verify_runtime(path,prep,prep_path,apk),proof)
            for k,v in (('candidate_sha256','c'*64),('cold_settings_retained',False),('run_id',5),('build',2395)):
                path.write_text(json.dumps({**proof,k:v}));self.assertRaises(ValueError,M.verify_runtime,path,prep,prep_path,apk)
            path.write_text(json.dumps(proof));(root/'runtime-crash-buffer.txt').write_text('unexpected crash');self.assertRaises(ValueError,M.verify_runtime,path,prep,prep_path,apk)
if __name__=='__main__':unittest.main()
