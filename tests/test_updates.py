import hashlib
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

from shell_support import ROOT, posix, run_shell, write

REPOSITORY = 'Alex-wangwang/custom-font-switcher'


def manifest(code=160602, version='v1.6.6.2', repository=REPOSITORY, sha='a' * 64):
    return {'version': version, 'versionCode': code,
            'zipUrl': f'https://github.com/{repository}/releases/download/{version}/custom-font-switcher-{version}.zip',
            'changelog': f'https://raw.githubusercontent.com/{repository}/main/CHANGELOG.md',
            'sha256': sha}


class ForkUpdates(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='cfs-update-')
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        module = self.base / 'module'
        write(module / 'update.sh', (ROOT / 'module/update.sh').read_text(encoding='utf-8'))
        write(module / 'module.prop', 'id=custom_font_switcher\nversion=v1.6.6.1\nversionCode=160601\nupdateJson=https://example.invalid/old-official-channel\n')
        write(module / 'common.sh', '''STATEDIR="$TEST_STATE"
find_busybox() { return 1; }
getprop() { :; }
root_manager() { printf magisk; }
''')
        write(self.base / 'bin/curl', '''#!/bin/bash
out=""; url=""
while [ "$#" -gt 0 ]; do
  case "$1" in -o) out="$2"; shift 2 ;; *) url="$1"; shift ;; esac
done
printf '%s\n' "$url" >> "$TEST_CALLS"
[ -n "$out" ] || { printf 'content-length: 1024\n'; exit 0; }
case "$url" in
  */releases/latest/download/manager-update.json) file=release.json ;;
  *raw.githubusercontent.com/*/main/update.json*) file=raw.json ;;
  *cdn.jsdelivr.net/*/main/update.json*) file=cdn.json ;;
  */releases/download/*/*.zip) file=package.zip ;;
  *) exit 22 ;;
esac
[ -f "$TEST_RESPONSES/$file" ] || exit 22
cp "$TEST_RESPONSES/$file" "$out"
''')
        for command in ('wget', 'toybox'):
            write(self.base / 'bin' / command, '#!/bin/sh\nexit 1\n')
        write(self.base / 'bin/magisk', '#!/bin/sh\nprintf called > "$TEST_INSTALLED"\nexit 0\n')
        (self.base / 'responses').mkdir()
        self.environment = {name: posix(self.base / relative) for name, relative in {
            'TEST_MODULE': 'module', 'TEST_BIN': 'bin', 'TEST_STATE': 'state',
            'TEST_RESPONSES': 'responses', 'TEST_CALLS': 'calls', 'TEST_INSTALLED': 'installed',
        }.items()}

    def respond(self, source, value):
        write(self.base / 'responses' / (source + '.json'), json.dumps(value))

    def execute(self, command='check'):
        return run_shell('export PATH="$TEST_BIN:$PATH"\n' +
                         'exec bash "$TEST_MODULE/update.sh" ' + command,
                         self.environment, check=False)

    def test_only_fork_sources_are_queried_and_newer_release_is_found(self):
        self.respond('release', manifest())
        result = self.execute()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("HAS='1'", result.stdout)
        self.assertIn("NEW_CODE='160602'", result.stdout)
        calls = (self.base / 'calls').read_text()
        self.assertIn(REPOSITORY, calls)
        self.assertNotIn('ayss2188', calls)
        self.assertNotIn('example.invalid', calls)

    def test_official_package_is_rejected_and_fork_fallback_is_used(self):
        self.respond('release', manifest(code=999999, repository='ayss2188/custom-font-switcher'))
        self.respond('raw', manifest())
        result = self.execute()
        self.assertIn("NEW_CODE='160602'", result.stdout)
        self.assertNotIn("NEW_CODE='999999'", result.stdout)

    def test_all_official_responses_fail_without_installing(self):
        for source in ('release', 'raw', 'cdn'):
            self.respond(source, manifest(repository='ayss2188/custom-font-switcher'))
        result = self.execute()
        self.assertIn("HAS='0'", result.stdout)
        self.assertIn("NEW_CODE=''", result.stdout)
        self.assertFalse((self.base / 'installed').exists())

    def test_later_older_response_does_not_replace_best_manifest(self):
        self.respond('release', manifest(160600, 'v1.6.6'))
        self.respond('raw', manifest(160599, 'v1.6.5.99'))
        result = self.execute()
        self.assertIn("NEW_CODE='160600'", result.stdout)
        self.assertIn("NEW_VER='v1.6.6'", result.stdout)

    def test_missing_digest_cannot_advertise_an_update(self):
        self.respond('release', manifest(sha=''))
        self.assertIn("HAS='0'", self.execute().stdout)

    def package(self, version='v1.6.6.2', module_id='custom_font_switcher'):
        path = self.base / 'responses/package.zip'
        with zipfile.ZipFile(path, 'w') as archive:
            archive.writestr('module.prop', f'id={module_id}\nversion={version}\nversionCode=160602\n')
        return hashlib.sha256(path.read_bytes()).hexdigest()

    def test_digest_mismatch_stops_before_root_installer(self):
        self.package()
        self.respond('release', manifest(sha='f' * 64))
        result = self.execute('install force github')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('SHA-256', result.stdout)
        self.assertFalse((self.base / 'installed').exists())

    def test_wrong_package_version_stops_before_root_installer(self):
        digest = self.package(version='v1.6.6')
        self.respond('release', manifest(sha=digest))
        result = self.execute('install force github')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.base / 'installed').exists())

    def test_matching_fork_package_reaches_only_mock_installer(self):
        digest = self.package()
        self.respond('release', manifest(sha=digest))
        result = self.execute('install force github')
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('OK:v1.6.6.2', result.stdout)
        self.assertTrue((self.base / 'installed').exists())
