"""Static bootstrap regression contract; no Flutter or PowerShell execution.

These checks protect the reviewed ordering, not Windows runtime correctness.
Independent QA must verify the cold-bootstrap build on a supported Windows host.
"""

from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
BOOTSTRAP = """    $null = Get-Command flutter
    & flutter --version
    if ($LASTEXITCODE -ne 0) { throw 'Flutter bootstrap failed.' }
    $versionOutput = & flutter --version --machine
    $versionExit = $LASTEXITCODE
    if ($versionExit -ne 0) { throw 'Flutter machine version query failed.' }
    try {
        $versionInfo = ($versionOutput | Out-String | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        throw 'Flutter machine version output was not valid JSON.'
    }
    if ($versionInfo.frameworkVersion -ne '3.50.1') {
        throw 'Use the project-pinned Flutter 3.50.1 SDK.'
    }
"""
PREFIX = "Push-Location $root\ntry {\n"
SUFFIX = '    $versionText = '


def validate(source):
    # Exact active block rejects commented commands, delayed exit capture and
    # extra pipelines as well as missing guards. Do not execute repository code.
    if source.count(PREFIX) != 1 or source.count(SUFFIX) != 1:
        raise ValueError('Missing or ambiguous bootstrap boundaries')
    block = source.split(PREFIX, 1)[1].split(SUFFIX, 1)[0]
    if block != BOOTSTRAP:
        raise ValueError('Windows bootstrap differs from reviewed ordering')


class WindowsBootstrapContract(unittest.TestCase):
    def test_current_script(self):
        validate((ROOT / 'packaging/build-windows-preview.ps1').read_text())

    def test_reviewed_fixture(self):
        validate(PREFIX + BOOTSTRAP + SUFFIX)

    def test_negative_fixtures(self):
        fixtures = {
            'prior piped query': """    $null = Get-Command flutter
    $versionInfo = (& flutter --version --machine | Out-String | ConvertFrom-Json)
    if ($LASTEXITCODE -ne 0 -or $versionInfo.frameworkVersion -ne '3.50.1') {
        throw 'Use the project-pinned Flutter 3.50.1 SDK.'
    }
""",
            'no warmup': BOOTSTRAP.replace('    & flutter --version\n', ''),
            'commented warmup': BOOTSTRAP.replace('& flutter --version\n', '# & flutter --version\n'),
            'late exit capture': BOOTSTRAP.replace(
                '    $versionExit = $LASTEXITCODE\n',
                '    & flutter --version\n    $versionExit = $LASTEXITCODE\n'),
            'nonterminating parse': BOOTSTRAP.replace(' -ErrorAction Stop', ''),
            'no catch': BOOTSTRAP.replace('} catch {', '} finally {'),
            'wrong SDK': BOOTSTRAP.replace('3.50.1', '3.49.0'),
        }
        for line in BOOTSTRAP.splitlines(keepends=True):
            if 'if (' in line or "throw 'Flutter machine version output" in line:
                fixtures['missing guard: ' + line.strip()] = BOOTSTRAP.replace(line, '')
        query = '    $versionOutput = & flutter --version --machine\n'
        fixtures['query before warmup'] = query + BOOTSTRAP.replace(query, '')
        for name, block in fixtures.items():
            with self.subTest(fixture=name), self.assertRaises(ValueError):
                validate(PREFIX + block + SUFFIX)


if __name__ == '__main__':
    unittest.main()
