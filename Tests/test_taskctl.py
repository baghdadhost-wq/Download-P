import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
import taskctl

class DependencyTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(__file__).resolve().parents[1]
        self.rows = [dict(id="a",path="PLAN.md",after=[]),dict(id="b",path="PLAN.md",after=["a"])]
        self.state = {k:dict(status="NOT_STARTED",evidence="") for k in ("a","b")}
    def test_order(self):
        self.assertEqual([r["id"] for r in taskctl.eligible(self.rows,self.state)],["a"])
        self.state["a"].update(status="VERIFIED",evidence="fixture")
        self.assertEqual([r["id"] for r in taskctl.eligible(self.rows,self.state)],["b"])
    def test_cycle_and_missing(self):
        self.rows[0]["after"]=["b","missing"]
        errors=taskctl.audit(self.rows,self.state,self.root)
        self.assertTrue(any("cycle" in e for e in errors))
        self.assertTrue(any("unknown" in e for e in errors))
    def test_block_and_override(self):
        self.state["a"].update(status="BLOCKED",evidence="fixture")
        self.assertEqual(taskctl.eligible(self.rows,self.state),[])
        self.rows[1]["requires"]=[]
        self.assertEqual(taskctl.eligible(self.rows,self.state),[self.rows[1]])
    def test_invalid_verified(self):
        self.state["a"]["status"]="VERIFIED"
        self.assertTrue(taskctl.audit(self.rows,self.state,self.root))
