#!/usr/bin/env python3
"""Verify explicit StoreKit filtering and the remaining lockdownd entry guard."""
import argparse
import importlib.util
from pathlib import Path
import plistlib
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--source-root', type=Path, default=root)
source = parser.parse_args().source_root.resolve()
build = root / '.build/storekit-no-hooks' / source.name
build.mkdir(parents=True, exist_ok=True)
spec = importlib.util.spec_from_file_location('build_filter', source / 'scripts/build.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
selected = plistlib.loads(module.tweak_filter('roothide'))['Filter']['Executables']
excluded = 'storekitd' not in selected and 'lockdownd' not in selected
print(f'NO_HOOK_FILTER storekitd={"included" if "storekitd" in selected else "excluded"} '
      f'lockdownd={"included" if "lockdownd" in selected else "excluded"}', flush=True)
flags = ['xcrun', 'clang', '-fobjc-arc', '-Wall', '-Wextra', '-Werror', '-Wno-unused-parameter']
library = build / 'mks-test.dylib'
subprocess.run(flags + ['-dynamiclib', '-DMKS_ROOTHIDE', '-I', str(root / 'tests/fixtures/roothide-sdk'),
                        '-Ddlopen=MKSTestDlopen', '-Ddlsym=MKSTestDlsym',
                        str(source / 'tweak/mks.m'), str(source / 'common/MKSProfile.m'),
                        '-framework', 'Foundation', '-undefined', 'dynamic_lookup', '-o', str(library)], check=True)
host = build / 'host'
subprocess.run(flags + [str(root / 'tests/storekit_no_hooks_host.m'), '-framework', 'Foundation',
                        '-Wl,-export_dynamic', '-o', str(host)], check=True)
failed = not excluded
for name in ('storekitd', 'lockdownd', 'akd', 'storekitd-helper'):
    result = subprocess.run([str(host), str(library), name])
    if result.returncode not in (0, 1):
        raise RuntimeError(f'Constructor test crashed: {name}, exit={result.returncode}')
    failed |= result.returncode != 0
sys.exit(1 if failed else 0)
