"""Count nonblank, noncomment lines in tracked MoonBit sources."""
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
names = subprocess.check_output(
    ["git", "-c", f"safe.directory={root.as_posix()}", "ls-files", "-z", "--", "*.mbt"], cwd=root
).decode("utf-8").split("\0")
counts = {"library": 0, "tests": 0, "examples": 0}

for name in filter(None, names):
    file = root / name
    bucket = (
        "tests" if file.name.endswith("test.mbt")
        else "examples" if name.startswith("examples/")
        else "library"
    )
    in_block = False
    for line in file.read_text(encoding="utf-8-sig").splitlines():
        s = line.strip()
        if in_block:
            if "*/" not in s:
                continue
            s = s.split("*/", 1)[1].strip()
            in_block = False
        while s.startswith("/*"):
            if "*/" not in s:
                in_block = True
                s = ""
                break
            s = s.split("*/", 1)[1].strip()
        if s and not s.startswith("//"):
            counts[bucket] += 1

total = sum(counts.values())
print(f"{total} effective MoonBit lines: {counts}")
sys.exit(len(sys.argv) > 1 and total < int(sys.argv[1]))
