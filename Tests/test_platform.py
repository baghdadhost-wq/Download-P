from pathlib import Path
import re
import unittest

ROOT=Path(__file__).resolve().parents[1]
def compatible(project,package):
    floor=re.search(r'^    iOS: "(\d+)\.0"$',project,re.M)
    return bool(floor and floor[1]=="17" and '.iOS(.v17)' in package and '.macOS(.v13)' in package and
                'TARGETED_DEVICE_FAMILY: "1,2"' in project and project.count("    platform: iOS")==2 and
                'type: app-extension' in project)
class DeploymentTests(unittest.TestCase):
    def test_actual_targets(self):
        self.assertTrue(compatible((ROOT/"project.yml").read_text(),(ROOT/"Package.swift").read_text()))
    def test_reject_drift(self):
        p=(ROOT/"project.yml").read_text();s=(ROOT/"Package.swift").read_text()
        for project,package in [(p.replace('17.0','18.0'),s),(p,s.replace('.v17','.v16')),(p.replace('1,2','1'),s)]:
            self.assertFalse(compatible(project,package))
