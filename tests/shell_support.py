import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASH = 'C:/Program Files/Git/bin/bash.exe' if os.name == 'nt' else shutil.which('bash')


def posix(path):
    if os.name != 'nt':
        return str(path)
    return subprocess.check_output([BASH, '-c', 'cygpath -u "$1"', 'test-path', str(path)],
                                   encoding='utf-8').strip()


def run_shell(script, environment, check=True):
    result = subprocess.run([BASH, '--noprofile', '--norc', '-c', script], cwd=ROOT,
                            env={**os.environ, **environment}, capture_output=True,
                            encoding='utf-8', errors='replace', timeout=90)
    if check and result.returncode:
        raise AssertionError(f'Shell failed ({result.returncode}):\n{result.stdout}\n{result.stderr}')
    return result


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding='utf-8', newline='\n')
    path.chmod(0o755)
