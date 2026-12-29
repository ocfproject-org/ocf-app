import copy
import unittest

from catalog_shard_contract import (PRESET_SHA, TEXTURE_SHA, order, validate_shape)

IDENTITIES = dict(source='a'*40, manifest_sha='b'*64, candidate_sha='c'*64, environment='d'*64)


def fixture():
    receipts = []
    for shard in range(8):
        rows = []
        for local, ordinal in enumerate(order(shard)):
            rows.append(dict(ordinal=ordinal, nativeOrdinal=ordinal, selected=True,
                selectionState='accepted', failed=False, textureId=0, width=160, height=128,
                pixelHash='0'*16, beforeSequence=10*local, selectedSequence=10*local+1,
                frameSequence=10*local+9, beforePCM=4096*local, framePCM=4096*(local+1),
                pcmCallsCompleted=8))
        receipts.append(dict(schema=1, source=IDENTITIES['source'], manifestSha=IDENTITIES['manifest_sha'],
            candidateSha=IDENTITIES['candidate_sha'], environmentSha=IDENTITIES['environment'],
            presetPackSha=PRESET_SHA, texturePackSha=TEXTURE_SHA, presets=552, textures=67,
            shard=shard, sessionId=f'{shard:064x}', driverExit=0, terminalResponse=True, ordinals=rows))
    return receipts


class CatalogShape(unittest.TestCase):
    def test_exact_multiplicity_never_admits(self):
        self.assertEqual(validate_shape(fixture(), **IDENTITIES), dict(shapeComplete=True,
            uniqueOrdinals=552, ordinalVisits=559, boundaryRevisits=7, rendererSessions=8,
            continuousRendererProved=False, runtimeQualified=False))

    def test_fail_closed(self):
        original = fixture()
        modifications = [
            lambda r: r.pop(), lambda r: r[1]['ordinals'].pop(0),
            lambda r: r[2]['ordinals'][1].update(ordinal=69),
            lambda r: r[1].update(manifestSha='e'*64),
            lambda r: r[3].update(candidateSha='e'*64),
            lambda r: r[3].update(environmentSha='e'*64),
            lambda r: r[4].update(source='e'*40),
            lambda r: r[5].update(presetPackSha='e'*64),
            lambda r: r[5].update(texturePackSha='e'*64),
            lambda r: r[1].update(sessionId=r[0]['sessionId']),
            lambda r: r[2].update(driverExit=1),
            lambda r: r[2].update(terminalResponse=False),
            lambda r: r[0]['ordinals'][0].update(selected=False),
            lambda r: r[0]['ordinals'][0].update(failed=True),
            lambda r: r[0]['ordinals'][0].update(pcmCallsCompleted=7),
            lambda r: r[0]['ordinals'][0].update(frameSequence=1),
            lambda r: r[0]['ordinals'][0].update(framePCM=0),
            lambda r: r[0]['ordinals'][0].update(pixelHash='bad'),
            lambda r: r[0]['ordinals'][1].update(textureId=1),
            lambda r: r[0]['ordinals'][1].update(beforeSequence=0),
        ]
        for change in modifications:
            with self.subTest(change=change):
                receipt = copy.deepcopy(original)
                change(receipt)
                with self.assertRaises(ValueError):
                    validate_shape(receipt, **IDENTITIES)


if __name__ == '__main__':
    unittest.main()
