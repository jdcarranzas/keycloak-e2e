"""Hygiene (STANDARD.md §5, KC-05): tracked files over 5 MB, README sections, .gitignore. Same rules as ci-standard.

Usage: python scripts/hygiene.py $(git ls-files)   (the list comes from the host; the tool image has no git)
"""

import re
import sys
from pathlib import Path

LIMIT = 5 * 1024 * 1024
SECTIONS = ("What it is", "Why", "How to run", "How it's tested", "Project status")


def norm(text: str) -> str:
    return text.replace("\u2019", "'").strip().lower()


def main() -> int:
    errors = []
    files = sys.argv[1:]
    for name in files:
        path = Path(name)
        if path.is_file() and path.stat().st_size > LIMIT:
            errors.append(f"{path} is {path.stat().st_size / 1024 / 1024:.1f} MB (limit 5 MB)")
    readme = Path("README.md").read_text(encoding="utf-8") if Path("README.md").is_file() else ""
    headings = [norm(m.group(1)) for m in re.finditer(r"^#{1,6}\s+(.+?)\s*#*\s*$", readme, re.M)]
    errors += [
        f"README.md is missing the section '{s}'" for s in SECTIONS if not any(h.startswith(norm(s)) for h in headings)
    ]
    if not Path(".gitignore").is_file():
        errors.append(".gitignore not found")
    print("\n".join(errors) or f"hygiene: {len(files)} files, none over 5 MB; README and .gitignore ok")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
