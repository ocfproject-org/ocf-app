"""Fail-closed PR workflow contract; run with tool/requirements-ci.txt installed.

The literal parity snapshot is the existing repository file, not a reserialized
YAML approximation. Independent QA must also compare it against the base commit.
These tests are regression checks, not a certification of untrusted PR code.
"""

from copy import deepcopy
from pathlib import Path
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
PARITY = """name: App localization parity

on:
  pull_request:
    paths:
      - '.github/workflows/app-localization-parity.yml'
      - 'assets/catalog/**'
      - 'l10n.yaml'
      - 'lib/l10n/**'
      - 'lib/official*'
      - 'lib/*_locales.dart'
      - 'lib/smart.dart'
      - 'localization/**'
      - 'packaging/project-function-guides.py'
      - 'pubspec.lock'
      - 'pubspec.yaml'
      - 'test/staged_website_contract_test.dart'

permissions:
  contents: read

concurrency:
  group: app-localization-parity-${{ github.event.pull_request.number }}
  cancel-in-progress: true

env:
  CI: 'true'
  FLUTTER_SUPPRESS_ANALYTICS: 'true'
  FLUTTER_VERSION: '3.50.1'
  FLUTTER_REVISION: ae9b586f34a8443573f82ef57c3bf914a908cbf7

jobs:
  english-parity:
    name: Offline English guide parity
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
        with:
          ref: ${{ github.event.pull_request.head.sha }}
          persist-credentials: false
      - name: Install pinned Flutter
        shell: bash
        run: |
          set -euo pipefail
          sdk="$RUNNER_TEMP/flutter"
          git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$sdk"
          test "$(git -C "$sdk" rev-parse HEAD)" = "$FLUTTER_REVISION"
          echo "$sdk/bin" >> "$GITHUB_PATH"
      - name: Resolve locked dependencies
        shell: bash
        run: |
          set -euo pipefail
          flutter pub get --enforce-lockfile
          git diff --exit-code -- pubspec.lock
      - name: Check bundled English guide parity without live website
        run: env -u OCF_STAGED_WEBSITE_URL flutter test --no-pub test/staged_website_contract_test.dart
"""


class WorkflowLoader(yaml.SafeLoader):
    """Keep YAML 1.1's `on` boolean coercion out of GitHub workflow keys."""


WorkflowLoader.yaml_implicit_resolvers = {
    key: [(tag, regex) for tag, regex in resolvers
          if tag != 'tag:yaml.org,2002:bool']
    for key, resolvers in yaml.SafeLoader.yaml_implicit_resolvers.items()
}


def unique_mapping(loader, node):
    result = {}
    for key_node, value_node in node.value:
        key = loader.construct_object(key_node)
        if key in result:
            raise ValueError(f'Duplicate YAML key: {key}')
        result[key] = loader.construct_object(value_node)
    return result


WorkflowLoader.add_constructor('tag:yaml.org,2002:map', unique_mapping)


def parse(text):
    return yaml.load(text, Loader=WorkflowLoader)


CONTRACT_RUN = '''python3 -m venv "$RUNNER_TEMP/workflow-tests"
"$RUNNER_TEMP/workflow-tests/bin/pip" install --only-binary=:all: -r tool/requirements-ci.txt
"$RUNNER_TEMP/workflow-tests/bin/python" tool/test_pr_verification.py
"$RUNNER_TEMP/workflow-tests/bin/python" tool/test_windows_bootstrap.py
'''

ANDROID_RUN = '''set -euo pipefail
export GRADLE_USER_HOME="$RUNNER_TEMP/unsigned-gradle"
export OCF_ANDROID_SIGNING_DIR="$RUNNER_TEMP/absent-signing-identity"
test ! -e "$GRADLE_USER_HOME"
test ! -e "$OCF_ANDROID_SIGNING_DIR"
mkdir -p "$GRADLE_USER_HOME/init.d"
cat > "$GRADLE_USER_HOME/init.d/unsigned.gradle" <<'GRADLE'
gradle.beforeProject { project ->
    project.pluginManager.withPlugin('com.android.application') {
        project.androidComponents.finalizeDsl { android ->
            android.buildTypes.getByName('debug').signingConfig = null
        }
        project.androidComponents.onVariants(project.androidComponents.selector().withBuildType('debug')) { variant ->
            // AGP's variant wrapper can default V2 on even with null DSL signing.
            // Disable capabilities before metadata tasks capture/finalize them.
            variant.signingConfig.enableV1Signing.set(false)
            variant.signingConfig.enableV2Signing.set(false)
            variant.signingConfig.enableV3Signing.set(false)
            variant.signingConfig.enableV4Signing.set(false)
        }
    }
}
gradle.taskGraph.whenReady { graph ->
    graph.allTasks.each { task ->
        def type = task.class.name.replaceFirst(/_Decorated$/, '')
        def identity = "${task.path} (${type})"
        def dataWriter = type == 'com.android.build.gradle.internal.tasks.SigningConfigWriterTask'
        def versionsWriter = type == 'com.android.build.gradle.internal.tasks.SigningConfigVersionsWriterTask'
        if (dataWriter || versionsWriter) {
            // AGP registers these JSON writers even for unsigned variants.
            def checkUnsigned = {
                if (task.project.android.buildTypes.getByName('debug').signingConfig != null) {
                    throw new GradleException("Non-null debug signing config: ${identity}")
                }
                ['android.injected.signing.v1-enabled', 'android.injected.signing.v2-enabled'].each { key ->
                    def override = task.project.findProperty(key)
                    if (override != null && override.toString() != 'false') {
                        throw new GradleException("Signing override forbidden: ${identity} (${key})")
                    }
                }
                if (dataWriter && (task.signingConfigData.orNull != null || task.storeFilePath.orNull != null)) {
                    throw new GradleException("Signing data/keystore forbidden: ${identity}")
                }
            }
            checkUnsigned()
            task.doFirst { checkUnsigned() }
            task.doLast {
                checkUnsigned()
                if (versionsWriter) {
                    def files = task.outputs.files.asFileTree.files.findAll { it.name == 'signing-config-versions.json' }
                    if (files.size() != 1) {
                        throw new GradleException("Missing signing flags metadata: ${identity}")
                    }
                    def flags = new groovy.json.JsonSlurper().parse(files.first())
                    if (!(flags instanceof Map) || flags.size() != 4 || !flags.values().every { it == false }) {
                        throw new GradleException("Effective signing flags must all be false: ${identity}")
                    }
                }
            }
            logger.lifecycle("Unsigned signing metadata only: ${identity}")
        } else if (task.name.toLowerCase().contains('sign') || type.toLowerCase().contains('sign')) {
            throw new GradleException("Signing task forbidden: ${identity}")
        }
    }
}
GRADLE
flutter build apk --debug --no-pub
apk=build/app/outputs/flutter-apk/app-debug.apk
test -s "$apk"
apksigner="$ANDROID_HOME/build-tools/36.0.0/apksigner"
test -x "$apksigner"
"$apksigner" version
if "$apksigner" verify --verbose "$apk" > "$RUNNER_TEMP/apk-verification.txt" 2>&1; then
  echo 'Unexpected signed APK' >&2
  exit 1
fi
grep -F 'DOES NOT VERIFY' "$RUNNER_TEMP/apk-verification.txt"
grep -F 'Missing META-INF/MANIFEST.MF' "$RUNNER_TEMP/apk-verification.txt"
'''

UNSUPPORTED = ('# Apple and Windows builds are unsupported by this Linux-hosted workflow and\n'
               '# are not represented as passing platform results here.')


def expected_workflow():
    parity = parse(PARITY)
    old_steps = parity['jobs']['english-parity']['steps']
    steps = [old_steps[0],
             {'name': 'Run workflow contract regression tests', 'run': CONTRACT_RUN},
             old_steps[1],
             {'name': 'Install Linux desktop build dependencies',
              'run': 'sudo apt-get update && sudo apt-get install --yes clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev'},
             deepcopy(old_steps[2])]
    steps[-1]['run'] = steps[-1]['run'].replace(
        'set -euo pipefail\n', 'set -euo pipefail\nflutter --version\n')
    for name, command in (
        ('Analyze Flutter sources', 'flutter analyze --no-pub'),
        ('Run full Flutter test suite', 'flutter test --no-pub'),
        ('Compile Linux desktop debug app', 'flutter build linux --debug --no-pub'),
    ):
        steps.append({'name': name, 'run': command})
    steps.append({'name': 'Compile Android debug APK without signing or publishing',
                  'shell': 'bash', 'run': ANDROID_RUN})
    return {
        'name': 'Flutter PR verification',
        'on': {'pull_request': None},
        'permissions': {'contents': 'read'},
        'concurrency': {
            'group': 'flutter-pr-verification-${{ github.event.pull_request.number }}',
            'cancel-in-progress': 'true'},
        'env': parity['env'],
        'jobs': {'flutter': {
            'name': 'Flutter analysis, tests and Linux/Android debug builds',
            'runs-on': 'ubuntu-24.04', 'timeout-minutes': 45, 'steps': steps}},
    }


def validate(workflow, parity_bytes):
    # Exact parsed structure is intentional: reject all unreviewed execution,
    # permissions, conditions, environments, actions and command changes. This
    # checks entire multiline blocks, not substrings or a command denylist.
    if workflow != expected_workflow():
        raise ValueError('Workflow differs from the reviewed execution allowlist')
    if parity_bytes != PARITY.encode('utf-8'):
        raise ValueError('Existing parity workflow changed (byte comparison)')


class PullRequestWorkflowContract(unittest.TestCase):
    def test_current_files(self):
        text = (ROOT / '.github/workflows/pr-verification.yml').read_text()
        validate(parse(text), (ROOT / '.github/workflows/app-localization-parity.yml').read_bytes())
        self.assertIn(UNSUPPORTED, text)
        self.assertEqual((ROOT / 'tool/requirements-ci.txt').read_text(), 'PyYAML==6.0.2\n')

    def test_negative_workflow_fixtures(self):
        def changed_step(key, value):
            candidate = expected_workflow()
            candidate['jobs']['flutter']['steps'][5][key] = value
            return candidate

        fixtures = [
            changed_step('run', '# flutter analyze --no-pub'),
            changed_step('run', 'flutter analyze --no-pub\njarsigner app.apk alias'),
            changed_step('run', 'flutter analyze --no-pub\ncurl -X POST https://deploy.invalid'),
            changed_step('run', 'echo "${{ secrets.TOKEN }}"'),
            changed_step('if', 'false'),
            changed_step('continue-on-error', 'true'),
            changed_step('env', {'TOKEN': '${{ github.token }}'}),
        ]
        for key, value in (
            ('permissions', {'contents': 'write'}),
            ('timeout-minutes', 360),
            ('environment', 'production'),
        ):
            candidate = expected_workflow()
            candidate['jobs']['flutter'][key] = value
            fixtures.append(candidate)
        candidate = expected_workflow()
        candidate['on'] = {'pull_request_target': None}
        fixtures.append(candidate)
        candidate = expected_workflow()
        candidate['jobs']['flutter']['steps'].append({'uses': 'actions/upload-artifact@v4'})
        fixtures.append(candidate)
        for fragment in ('signingConfig = null', 'gradle.taskGraph.whenReady',
                         'export OCF_ANDROID_SIGNING_DIR=', '"$apksigner" verify',
                         'flutter build apk --debug --no-pub'):
            candidate = expected_workflow()
            candidate['jobs']['flutter']['steps'][-1]['run'] = ANDROID_RUN.replace(fragment, '# ' + fragment)
            fixtures.append(candidate)
        candidate = expected_workflow()
        del candidate['jobs']['flutter']['steps'][1]
        fixtures.append(candidate)
        candidate = expected_workflow()
        candidate['jobs']['flutter']['steps'][1]['run'] = CONTRACT_RUN.replace(
            '"$RUNNER_TEMP/workflow-tests/bin/python" tool/test_windows_bootstrap.py\n', '')
        fixtures.append(candidate)
        for index, candidate in enumerate(fixtures):
            with self.subTest(fixture=index), self.assertRaises(ValueError):
                validate(candidate, PARITY.encode())

    def test_negative_parity_fixtures(self):
        for changed in ('', PARITY.replace("      - 'assets/catalog/**'\n", ''),
                        PARITY.replace('pull_request:', 'push:'),
                        PARITY.replace('english-parity:', 'new-check:'),
                        PARITY.replace('\n', '\r\n')):
            with self.subTest(parity=changed[:40]), self.assertRaises(ValueError):
                validate(expected_workflow(), changed.encode())

    def test_metadata_writer_allowance_and_negative_fixtures(self):
        # Contract mutations, not a simulation/certification of AGP execution.
        # The reviewed positive fixture permits only these exact AGP types;
        # independent Android CI must exercise their real properties/outputs.
        validate(expected_workflow(), PARITY.encode())
        prefix = 'com.android.build.gradle.internal.tasks.'
        fixtures = {
            'real signer substituted for metadata writer': ANDROID_RUN.replace(
                prefix + 'SigningConfigWriterTask', prefix + 'SignApkTask'),
            'validation substituted for metadata writer': ANDROID_RUN.replace(
                prefix + 'SigningConfigWriterTask', prefix + 'ValidateSigningTask'),
            'name-only impersonation': ANDROID_RUN.replace(
                "type == '" + prefix + "SigningConfigWriterTask'",
                "task.name == 'writeDebugSigningConfig'"),
            'arbitrary signing types permitted': ANDROID_RUN.replace(
                'if (dataWriter || versionsWriter)',
                "if (type.toLowerCase().contains('sign'))"),
            'non-null signing data permitted': ANDROID_RUN.replace(
                'task.signingConfigData.orNull != null', 'false'),
            'keystore permitted': ANDROID_RUN.replace(
                'task.storeFilePath.orNull != null', 'false'),
            'enabled override permitted': ANDROID_RUN.replace(
                "override.toString() != 'false'", "override.toString() != 'true'"),
            'enabled effective flags permitted': ANDROID_RUN.replace(
                'flags.values().every { it == false }', 'flags.values().every { it == true }'),
            'missing flags permitted': ANDROID_RUN.replace('flags.size() != 4', 'false'),
            'no metadata output check': ANDROID_RUN.replace('files.size() != 1', 'false'),
            'type-based signer detection removed': ANDROID_RUN.replace(
                " || type.toLowerCase().contains('sign')", ''),
            'rejected task diagnostics removed': ANDROID_RUN.replace(
                'Signing task forbidden: ${identity}', 'Signing task forbidden'),
            'APK verification removed': ANDROID_RUN.replace(
                '"$apksigner" verify --verbose "$apk"', 'false'),
        }
        for name, run in fixtures.items():
            with self.subTest(fixture=name):
                self.assertNotEqual(run, ANDROID_RUN)
                candidate = expected_workflow()
                candidate['jobs']['flutter']['steps'][-1]['run'] = run
                with self.assertRaises(ValueError):
                    validate(candidate, PARITY.encode())

    def test_explicit_variant_signing_disabling(self):
        # Static contract fixtures; real AGP execution remains an independent CI check.
        callback = "project.androidComponents.onVariants(project.androidComponents.selector().withBuildType('debug'))"
        self.assertLess(ANDROID_RUN.index(callback), ANDROID_RUN.index('gradle.taskGraph.whenReady'))
        fixtures = {
            'wrong lifecycle': ANDROID_RUN.replace(callback, 'project.afterEvaluate'),
            'wrong build type': ANDROID_RUN.replace("withBuildType('debug')", "withBuildType('release')"),
        }
        for scheme in range(1, 5):
            assignment = f'variant.signingConfig.enableV{scheme}Signing.set(false)'
            self.assertIn(assignment, ANDROID_RUN)
            for label, replacement in (
                ('missing', ''),
                ('commented', '// ' + assignment),
                ('enabled', assignment.replace('false', 'true')),
                ('late mutation', 'project.gradle.taskGraph.whenReady { '
                 + assignment + ' }'),
            ):
                fixtures[f'V{scheme} {label}'] = ANDROID_RUN.replace(assignment, replacement)
        for name, run in fixtures.items():
            with self.subTest(fixture=name):
                self.assertNotEqual(run, ANDROID_RUN)
                candidate = expected_workflow()
                candidate['jobs']['flutter']['steps'][-1]['run'] = run
                with self.assertRaises(ValueError):
                    validate(candidate, PARITY.encode())

    def test_yaml_parser(self):
        self.assertEqual(parse('on: {pull_request: null}'), {'on': {'pull_request': None}})
        with self.assertRaises(ValueError):
            parse('permissions: {contents: read}\npermissions: {contents: write}')
        with self.assertRaises(yaml.YAMLError):
            parse('run: !!python/object:builtins.object {}')


if __name__ == '__main__':
    unittest.main()
