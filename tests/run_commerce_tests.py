#!/usr/bin/env python3
"""Run the commerce regression against this or an older source snapshot."""
import argparse
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--source-root', type=Path, default=root)
source = parser.parse_args().source_root.resolve()
build = root / '.build' / 'commerce-regression' / source.name
build.mkdir(parents=True, exist_ok=True)
test = (root / 'tests/identity_answer_tests.m').read_text()
test = test.replace('../tweak/mks.m', str(source / 'tweak/mks.m'))
fixture = build / 'commerce.m'
fixture.write_text(test)
compatibility = []
if 'useCommerceIdentityReads' not in (source / 'tweak/mks.m').read_text():
    # The baseline uses older names for the same policy and state variables.
    compatibility = ['-DuseCommerceIdentityReads=useStoreKitIdentityReads',
                     '-DcommerceIdentityReads=storeKitIdentityReads']
command = ['xcrun', 'clang', '-fobjc-arc', '-Wall', '-Wextra', '-Werror',
           '-Wno-unused-function', '-DMKS_ROOTHIDE', *compatibility,
           '-I', str(source / 'tests/fixtures/roothide-sdk'),
           str(fixture), str(source / 'tests/roothide_host.m'),
           str(source / 'common/MKSProfile.m'), '-framework', 'Foundation',
           '-o', str(build / 'commerce')]
subprocess.run(command, check=True)
raise SystemExit(subprocess.run([str(build / 'commerce'), str(build / 'profile.json')]).returncode)
