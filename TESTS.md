# TESTS

Record task ID, exact command, environment, result and evidence. Distinguish unrun tests.

## Baseline inventory
- Source SHA 4394e285261ceac56edfa88183ed4cec447f7ceb. A clean clone contained 31 tracked files. Git history records the initial project, engine, HLS, DASH, remote sources, control server, extension and integration client.
- python3 scripts/taskctl.py audit passed for all 285 cards. Initial next selected T00-001. The incoming archive contained 301 files, including the 285 cards. See git diff 4394e28..ee25899 and the preservation check in scripts/check_inventory.py.
- Release CI [46110845389](https://github.com/baghdadhost-wq/Download-P/actions/runs/46110845389) failed in ExtraSources.swift. Integration client build step succeeded in that run. Release build and physical-device acceptance pending.

T22-001: python3 -m unittest discover -s Tests -p 'test_*.py' passed nine cases, including three actual loopback HTTP integration tests. Covered a one-byte probe, middle/suffix/open-ended requests, ignored Range, stale If-Range, invalid ranges, HEAD and empty content.
