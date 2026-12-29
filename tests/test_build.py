import hashlib
import importlib.util
import json
import stat
import tempfile
import unittest
import zipfile
from pathlib import Path

from shell_support import ROOT

spec = importlib.util.spec_from_file_location('cfs_builder', ROOT / 'scripts/build.py')
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)


class BuildPackage(unittest.TestCase):
    def test_zip_preserves_fork_payload_permissions_and_matching_metadata(self):
        with tempfile.TemporaryDirectory(prefix='cfs-build-') as temporary:
            output = Path(temporary)
            information = builder.build(output)
            package_path = output / f'custom-font-switcher-{information["version"]}.zip'
            first = package_path.read_bytes()
            manifest = json.loads((output / 'manager-update.json').read_text())
            self.assertEqual(hashlib.sha256(first).hexdigest(), manifest['sha256'])
            self.assertEqual(len(first), manifest['size'])
            self.assertIn('<!-- cfs-module-update', (output / 'notes.md').read_text(encoding='utf-8'))
            with zipfile.ZipFile(package_path) as package:
                self.assertIsNone(package.testzip())
                self.assertTrue(all('\\' not in name and not name.startswith('/') for name in package.namelist()))
                self.assertEqual(package.read('metricsfix.sh'), (ROOT / 'module/metricsfix.sh').read_bytes())
                self.assertEqual(package.read('changelog.md'), (ROOT / 'CHANGELOG.md').read_bytes())
                self.assertIn('webroot/update-channel.js', package.namelist())
                for name in ('metricsfix.sh', 'post-fs-data.sh', 'bin/cfs-verify', 'META-INF/com/google/android/update-binary'):
                    self.assertEqual(stat.S_IMODE(package.getinfo(name).external_attr >> 16), 0o755)
            builder.build(output)
            self.assertEqual(package_path.read_bytes(), first, 'same inputs must produce the same ZIP')

    def test_changelog_mismatch_refuses_to_build(self):
        with tempfile.TemporaryDirectory(prefix='cfs-invalid-build-') as temporary:
            root = Path(temporary)
            (root / 'module').mkdir()
            (root / 'module/module.prop').write_bytes((ROOT / 'module/module.prop').read_bytes())
            (root / 'CHANGELOG.md').write_text('## v0.0.0\nwrong version\n', encoding='utf-8', newline='\n')
            previous = builder.ROOT
            try:
                builder.ROOT = root
                with self.assertRaisesRegex(ValueError, 'changelog version'):
                    builder.build(root / 'dist')
            finally:
                builder.ROOT = previous
