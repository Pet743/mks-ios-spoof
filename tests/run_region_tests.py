#!/usr/bin/env python3
"""Exercise generated region/OS combinations and rejected settings in both schemes."""
import argparse
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--source-root', type=Path, default=root)
args = parser.parse_args()
source = args.source_root.resolve()
build = root / '.build/region-tests'
build.mkdir(parents=True, exist_ok=True)
result = 0
for scheme in ('rootless', 'roothide'):
    binary = build / (scheme + '-' + source.name)
    extra = ['-DMKS_ROOTHIDE', '-I', str(source / 'tests/fixtures/roothide-sdk'), str(source / 'tests/roothide_host.m')] if scheme == 'roothide' else []
    subprocess.run(['xcrun', 'clang', '-fobjc-arc', '-Wall', '-Wextra', '-Werror', '-Wno-unused-parameter', '-Wno-unused-variable',
                    *extra, '-I', str(source / 'common'), str(root / 'tests/region_tests.m'),
                    str(source / 'common/MKSProfile.m'), '-framework', 'Foundation', '-o', str(binary)], check=True)
    with tempfile.TemporaryDirectory(prefix='mks-regions-') as directory:
        result = max(result, subprocess.run([str(binary), directory, str(build / (scheme + '-html-cases.json'))]).returncode)
raise SystemExit(result)
