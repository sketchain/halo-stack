#!/usr/bin/env python3
"""Fail unless the installed Python distributions match an expected freeze exactly.

usage: check-freeze.py EXPECTED_FREEZE [--subset REGEX]

Every `name==version` line in EXPECTED_FREEZE must be installed at exactly that version, and (unless
--subset is given) nothing else may be installed besides pip. With --subset, only distributions whose
normalized name matches REGEX are compared, in both directions.
"""
import re
import sys
from importlib import metadata


def norm(name):
    return re.sub(r"[-_.]+", "-", name).lower()


args = sys.argv[1:]
subset = None
if "--subset" in args:
    i = args.index("--subset")
    subset = re.compile(args[i + 1])
    del args[i : i + 2]
expected = {}
for line in open(args[0]):
    line = line.split("#", 1)[0].strip()
    if line:
        name, version = line.split("==")
        expected[norm(name)] = version

installed = {norm(d.metadata["Name"]): d.version for d in metadata.distributions()}
installed.pop("pip", None)
if subset:
    expected = {k: v for k, v in expected.items() if subset.match(k)}
    installed = {k: v for k, v in installed.items() if subset.match(k)}

bad = []
for name in sorted(set(expected) | set(installed)):
    want, have = expected.get(name), installed.get(name)
    if want != have:
        bad.append(f"  {name}: expected {want or '(absent)'}, installed {have or '(absent)'}")
if bad:
    print("freeze mismatch:\n" + "\n".join(bad))
    sys.exit(1)
print(f"freeze OK: {len(expected)} distributions match {args[0]}")
