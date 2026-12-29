#!/usr/bin/env python3
"""Build one Android module ZIP and fork update metadata on every OS."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import stat
import subprocess
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPOSITORY = 'Alex-wangwang/custom-font-switcher'


def build(output: Path) -> dict:
    module = ROOT / 'module'
    properties = dict(line.split('=', 1) for line in
                      (module / 'module.prop').read_text(encoding='utf-8').splitlines()
                      if '=' in line and not line.startswith('#'))
    version = properties['version']
    code = int(properties['versionCode'])
    if properties.get('id') != 'custom_font_switcher' or code <= 0:
        raise ValueError('Invalid module ID or versionCode')
    if not re.fullmatch(r'v[0-9][A-Za-z0-9._-]*', version):
        raise ValueError('Invalid module version')
    channel = f'https://github.com/{REPOSITORY}/releases/latest/download/manager-update.json'
    if properties.get('updateJson') != channel:
        raise ValueError('Main-module update channel must point to this fork')
    changelog = (ROOT / 'CHANGELOG.md').read_bytes()
    if b'\r' in changelog:
        raise ValueError('CHANGELOG.md must use LF line endings')
    heading = re.search(rb'^## (.+)$', changelog, re.MULTILINE)
    if not heading or heading[1].decode('utf-8') != version:
        raise ValueError('The first changelog version must match module.prop')
    (module / 'changelog.md').write_bytes(changelog)
    members = []
    for path in sorted(module.rglob('*')):
        if path.is_symlink():
            raise ValueError(f'Unexpected symlink in source package: {path}')
        if not path.is_file():
            continue
        relative = path.relative_to(module).as_posix()
        if path.name == '.DS_Store' or '__pycache__' in path.parts:
            continue
        data = path.read_bytes()
        if b'\0' not in data:
            try:
                data.decode('utf-8')
            except UnicodeDecodeError:
                pass
            else:
                if b'\r' in data or data.startswith(b'\xef\xbb\xbf'):
                    raise ValueError(f'Text must use UTF-8 without BOM and LF: {relative}')
        executable = path.suffix == '.sh' or path.name in {'update-binary', 'cfs-verify'}
        members.append((relative, data, 0o755 if executable else 0o644))
    required = {'module.prop', 'metricsfix.sh', 'fontctl.sh', 'post-fs-data.sh',
                'META-INF/com/google/android/update-binary', 'webroot/update-channel.js'}
    if not required.issubset({name for name, _, _ in members}):
        raise ValueError('Required module files are missing')
    output.mkdir(parents=True, exist_ok=True)
    filename = f'custom-font-switcher-{version}.zip'
    archive = output / filename
    with zipfile.ZipFile(archive, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as package:
        for name, data, mode in members:
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = (stat.S_IFREG | mode) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            package.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    release_url = f'https://github.com/{REPOSITORY}/releases/download/{version}'
    manifest = {'version': version, 'versionCode': code,
                'zipUrl': f'{release_url}/{filename}',
                'changelog': f'{release_url}/CHANGELOG.md',
                'sha256': digest, 'size': archive.stat().st_size}
    for name in ('update.json', 'manager-update.json'):
        (output / name).write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8', newline='\n')
    (output / 'CHANGELOG.md').write_bytes(changelog)
    section = changelog.decode('utf-8').split('\n## ', 1)[0]
    release_metadata = '\n\n<!-- cfs-module-update\n' + json.dumps(manifest, indent=2) + '\n-->\n'
    (output / 'notes.md').write_text(section + release_metadata, encoding='utf-8', newline='\n')
    (output / (filename + '.sha256')).write_text(f'{digest}  {filename}\n', encoding='ascii')
    shutil.copyfile(archive, output / 'custom-font-switcher.zip')
    commit = subprocess.run(['git', 'rev-parse', 'HEAD'], cwd=ROOT, capture_output=True, text=True)
    information = {**manifest, 'repository': REPOSITORY, 'files': len(members),
                   'sourceCommit': commit.stdout.strip() if commit.returncode == 0 else None}
    (output / 'build-info.json').write_text(json.dumps(information, indent=2) + '\n', encoding='utf-8', newline='\n')
    return information


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir', type=Path, default=ROOT / 'dist')
    arguments = parser.parse_args()
    print(json.dumps(build(arguments.output_dir.resolve()), indent=2))
