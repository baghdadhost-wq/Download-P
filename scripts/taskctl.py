"""Inspect task eligibility and record evidence-backed transitions."""
import argparse
from collections import Counter
import json
import os
from pathlib import Path
import tempfile

ROOT = Path(__file__).resolve().parents[1]
STATUSES = ["NOT_STARTED","IN_PROGRESS","IMPLEMENTED","TESTED","VERIFIED","BLOCKED","PLATFORM_LIMITED"]

def dependencies(row):
    return row.get("requires", row["after"])

def audit(index, state, root):
    ids = {r["id"] for r in index}
    errors = []
    if len(ids) != len(index) or ids != set(state):
        errors.append("ID mismatch")
    graph = {}
    for r in index:
        key = r["id"]
        path = (root / r["path"]).resolve()
        if not path.is_relative_to(root.resolve()) or not path.is_file():
            errors.append("Missing or invalid path "+r["path"])
        graph[key] = dependencies(r)
        for dep in graph[key]:
            if dep not in ids:
                errors.append(f"{key}: unknown prerequisite {dep}")
        entry = state.get(key,{})
        status = entry.get("status")
        if status not in STATUSES or (status != "NOT_STARTED" and not entry.get("evidence","").strip()):
            errors.append("Invalid state/evidence "+key)
    visited, active = set(), set()
    def visit(key):
        if key in active:
            errors.append("Dependency cycle at "+key)
        elif key not in visited and key in graph:
            active.add(key)
            for dep in graph[key]:
                visit(dep)
            active.remove(key)
            visited.add(key)
    for key in graph:
        visit(key)
    return errors

def unmet(row, state):
    return [key for key in dependencies(row) if state[key]["status"] != "VERIFIED"]

def eligible(index, state):
    return [r for r in index if state[r["id"]]["status"] in STATUSES[:4] and not unmet(r,state)]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command",choices=["next","eligible","progress","audit","set"])
    parser.add_argument("id",nargs="?")
    parser.add_argument("status",nargs="?",choices=STATUSES)
    parser.add_argument("--evidence",default="")
    args = parser.parse_args()
    index = json.loads((ROOT/"TASK_INDEX.json").read_text())
    path = ROOT/"task-state.json"
    state = json.loads(path.read_text())
    errors = audit(index,state,ROOT)
    if errors:
        parser.exit(1,"\n".join(errors)+"\n")
    if args.command == "audit":
        print(f"Structural and dependency audit PASS ({len(index)} tasks)")
    elif args.command == "progress":
        print(json.dumps(Counter(s["status"] for s in state.values()),indent=2))
    elif args.command in ("next","eligible"):
        rows = eligible(index,state)
        for row in rows[:1] if args.command=="next" else rows:
            print(row["id"],row["path"],row["objective"])
        if not rows:
            print("No eligible task. Review blocked prerequisites and platform limitations.")
    else:
        row = next((r for r in index if r["id"] == args.id),None)
        if row is None or args.status is None:
            parser.error("valid task ID and status required")
        if args.status != "NOT_STARTED" and not args.evidence.strip():
            parser.error("evidence required")
        if args.status in ("TESTED","VERIFIED") and unmet(row,state):
            parser.error("unverified prerequisites: "+", ".join(unmet(row,state)))
        state[args.id] = {"status":args.status,"evidence":args.evidence}
        with tempfile.NamedTemporaryFile(mode="w",dir=path.parent,delete=False) as temp:
            json.dump(state,temp,indent=2);temp.write("\n");temp.flush();os.fsync(temp.fileno())
        os.replace(temp.name,path)

if __name__ == "__main__":
    main()
