#!/usr/bin/env python3
"""Parse module Shell/JavaScript and workflow Shell without running Android code."""
from __future__ import annotations

import ast
import re
import shutil
import subprocess
import tempfile
import textwrap
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def bash_path() -> str:
    windows_bash = Path('C:/Program Files/Git/bin/bash.exe')
    found = str(windows_bash) if windows_bash.exists() else shutil.which('bash')
    if not found:
        raise RuntimeError('Bash is required for Shell syntax checks')
    return found


class Scripts(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.active = False
        self.buffer = []
        self.scripts = []

    def handle_starttag(self, tag, attrs):
        if tag == 'script':
            properties = dict(attrs)
            self.active = 'src' not in properties and properties.get('type', '') not in {'application/json', 'application/ld+json'}
            self.buffer = []

    def handle_data(self, data):
        if self.active:
            self.buffer.append(data)

    def handle_endtag(self, tag):
        if tag == 'script' and self.active:
            self.scripts.append(''.join(self.buffer))
            self.active = False


def main():
    bash = bash_path()
    node = shutil.which('node')
    if not node:
        raise RuntimeError('Node.js is required for JavaScript syntax checks')
    shell_files = sorted((ROOT / 'module').rglob('*.sh')) + sorted((ROOT / 'scripts').glob('*.sh'))
    shell_files.append(ROOT / 'module/META-INF/com/google/android/update-binary')
    for path in shell_files:
        subprocess.run([bash, '-n', str(path)], check=True)
    js_files = sorted((ROOT / 'module/webroot').glob('*.js'))
    for path in js_files:
        subprocess.run([node, '--check', str(path)], check=True)
    parser = Scripts()
    parser.feed((ROOT / 'module/webroot/index.html').read_text(encoding='utf-8'))
    with tempfile.TemporaryDirectory(prefix='cfs-syntax-') as temporary:
        for index, content in enumerate(parser.scripts):
            path = Path(temporary) / f'inline-{index}.js'
            path.write_text(content, encoding='utf-8', newline='\n')
            subprocess.run([node, '--check', str(path)], check=True)
        workflow = (ROOT / '.github/workflows/release.yml').read_text(encoding='utf-8')
        blocks = re.findall(r'^        run: \|\n((?:          .*\n|\n)+)', workflow, re.MULTILINE)
        for index, content in enumerate(blocks):
            path = Path(temporary) / f'workflow-{index}.sh'
            path.write_text(textwrap.dedent(content), encoding='utf-8', newline='\n')
            subprocess.run([bash, '-n', str(path)], check=True)
    python_files = sorted((ROOT / 'scripts').glob('*.py')) + sorted((ROOT / 'tests').glob('*.py'))
    for path in python_files:
        ast.parse(path.read_text(encoding='utf-8'), filename=str(path))
    print(f'PASS: {len(shell_files)} Shell, {len(js_files)} JS, {len(parser.scripts)} inline JS, {len(python_files)} Python files, {len(blocks)} workflow Shell blocks')


if __name__ == '__main__':
    main()
