"""Verify imported cards, both indexes and the original application tree."""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BASE = "4394e285261ceac56edfa88183ed4cec447f7ceb"
IMPORT = "ee25899278a8908b35b0049784a23dfb178bf7c2"

def check():
    index = json.loads((ROOT / "TASK_INDEX.json").read_text())
    states = json.loads((ROOT / "task-state.json").read_text())
    ids = {item["id"] for item in index}
    if len(ids) != 285 or len(index) != len(ids) or ids != set(states):
        raise ValueError("task IDs differ from baseline")
    markdown = (ROOT / "TASK_INDEX.md").read_text()
    for row in index:
        path = ROOT / row["path"]
        if row["objective"] not in path.read_text() or row["path"] not in markdown:
            raise ValueError(f"missing or inconsistent task card {row['id']}")
    paths = subprocess.check_output(["git","ls-tree","-r","--name-only",BASE],cwd=ROOT,text=True).splitlines()
    for path in paths:
        def content(rev):
            return subprocess.check_output(["git","show",f"{rev}:{path}"],cwd=ROOT)
        before, after = content(BASE), content(IMPORT)
        if not (after.startswith(before) if path == "README.md" else before == after):
            raise ValueError(f"original content changed during import: {path}")
    print(f"PASS: {len(ids)} indexed task cards; all {len(paths)} baseline files preserved at import")

if __name__ == "__main__":
    check()
