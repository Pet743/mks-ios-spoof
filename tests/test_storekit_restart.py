#!/usr/bin/env python3
"""Run the real daemon restart path against stubbed process operations."""
import argparse
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--source-root', type=Path, default=root)
source = parser.parse_args().source_root.resolve()
build = root / '.build/storekit-restart' / source.name
build.mkdir(parents=True, exist_ok=True)
failed = False
for scheme in ('rootless', 'roothide'):
    binary = build / scheme
    extra = ['-DMKS_ROOTHIDE'] if scheme == 'roothide' else []
    subprocess.run(['xcrun', 'clang', '-Wall', '-Wextra', '-Werror', *extra,
                    '-I', str(source / 'daemon'),
                    '-I', str(root / 'tests/fixtures/roothide-sdk'),
                    f'-DMKS_DAEMON_SOURCE="{source / "daemon/mksd.c"}"',
                    str(root / 'tests/storekit_restart_tests.c'), '-o', str(binary)], check=True)
    failed |= subprocess.run([str(binary)]).returncode != 0
sys.exit(1 if failed else 0)
