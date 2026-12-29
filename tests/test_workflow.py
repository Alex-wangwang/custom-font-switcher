import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

from shell_support import ROOT


class ReleaseWorkflow(unittest.TestCase):
    def snippets(self):
        workflow = (ROOT / '.github/workflows/release.yml').read_text(encoding='utf-8')
        return [textwrap.dedent(value) for value in
                re.findall(r"          python - <<'PY'\n(.*?)          PY", workflow, re.DOTALL)]

    def test_selected_version_outputs_are_valid_multiline_actions_outputs(self):
        snippets = self.snippets()
        self.assertEqual(len(snippets), 2)
        with tempfile.TemporaryDirectory(prefix='cfs-workflow-') as temporary:
            root = Path(temporary)
            (root / 'dist').mkdir()
            (root / 'dist/build-info.json').write_text(json.dumps({'version': 'v9.8.7'}))
            output = root / 'github-output'
            subprocess.run([sys.executable, '-c', snippets[0]], cwd=root, check=True,
                           env={**os.environ, 'GITHUB_OUTPUT': str(output)})
            self.assertEqual(output.read_text().splitlines(),
                             ['version=v9.8.7', 'asset=custom-font-switcher-v9.8.7.zip'])

    def test_uploaded_package_must_match_the_build_digest(self):
        snippet = self.snippets()[1]
        with tempfile.TemporaryDirectory(prefix='cfs-workflow-') as temporary:
            root = Path(temporary)
            (root / 'dist/published').mkdir(parents=True)
            asset = root / 'dist/published/module.zip'
            asset.write_bytes(b'uploaded-package')
            digest = hashlib.sha256(asset.read_bytes()).hexdigest()
            (root / 'dist/update.json').write_text(json.dumps({'sha256': digest}))
            environment = {**os.environ, 'ASSET': 'module.zip'}
            subprocess.run([sys.executable, '-c', snippet], cwd=root, env=environment, check=True)
            asset.write_bytes(b'different-package')
            result = subprocess.run([sys.executable, '-c', snippet], cwd=root, env=environment,
                                    capture_output=True)
            self.assertNotEqual(result.returncode, 0)
