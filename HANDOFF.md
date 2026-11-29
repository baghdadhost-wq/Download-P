# HANDOFF

Initial checkpoint: inspect repository, Git state and existing implementation. Next: audit existing work. Record branch, commit, modified files, commands, results, blockers and exact next action after each step.

Working branch development/task-system, based on 4394e285261ceac56edfa88183ed4cec447f7ceb. Imported all task cards and control documents from the attached ZIP. App source is unchanged at this checkpoint. Read the appendices merged into AGENTS, PLAN and ARCHITECTURE.
- Ran python3 scripts/taskctl.py audit (PASS, structural), then next (T00-001). Product acceptance is outstanding.
- Confirmed build failure on the base SHA in GitHub Actions run 46110845389. Xcode reported three Core Foundation type errors at App/ExtraSources.swift lines 6, 9 and 10. An earlier simulator test in run 46109750294 timed out before foreground transfer.
- Next: finish the 285-row source inventory and dependency validation, then fix the FTP build regression and repeat the release build and the real background transfer test.

Checkpoint 2: inventory complete. Changed TASK_INDEX.json (three actual-prerequisite overrides), task-state.json, scripts/taskctl.py, scripts/check_inventory.py, Tests/test_taskctl.py and management records. python3 scripts/taskctl.py audit passed; next selected T00-002. Four taskctl unit tests passed including unknown prerequisite, cycle, blocked predecessor, override and missing evidence. The FTP compiler regression is independently eligible as T16-005. Next execute compatibility audit T00-002, fix the diagnosed compiler errors and inspect the resulting build.

Checkpoint 3: T00-002 compatibility decision verified by six passing unit tests across test_platform and test_taskctl. Added LIMITATIONS matrix. Corrected T16-005 retained FTP stream import and typed property keys, including failure handling for rejected credentials configuration. Changed .github/workflows/ios.yml to avoid triggering iOS product builds from pure documentation changes. Check this commit's CI for compilation, then verify a real FTP transfer. First eligible engineering task is T00-003, starting with the DownloadPClient URL loading dependency.

Checkpoint 4: changed Core/, Integration/DownloadPClient.swift, App/Transfers.swift, PackageTests/, Package.swift, project.yml, CI and architecture. Run swift test and the integration iOS build for this tree before promoting T00-003. Also inspect the FTP compiler fix on the task branch. T00-004 becomes available once T00-003 is verified.
Same milestone: Swift 6.1.2 Linux swift test passed all three XCTest cases; T00-003 now TESTED. Wait for the native iOS target to link DownloadPCore before marking VERIFIED.

Traceability checkpoint: REQUIREMENTS.md now retains all 18 original sections and their numerical examples, with stable R identifiers. PROGRESS.md includes a corresponding per-feature baseline matrix. The supplied 285-task engineering catalog remains intact. Current independent work while the native link test runs: T22-001 standalone range fixture and reproducible tests.

Checkpoint 6: extracted Tests/range_fixture.py and connected Tests/background.py to it. Added network error domain/code diagnostics in App/Transfers.swift for the failed probe seen in run 46110176357. Nine Python tests passed. Next inspect the matching simulator run, especially whether the first request reaches the fixture and the persisted NSError domain/code if it fails.

Checkpoint 7: changed Tests/range_fixture.py and Tests/test_range_fixture.py. Four fixture tests passed; T22-002 verified. Next eligible fixture task T22-003: deterministic mid-body connection loss, timeouts, slow workers. Native linking for T00-003 still pending.

Checkpoint 8: Tests/range_fixture.py and test_range_fixture.py implement controlled truncation and gated slow responses. Full Python suite passed 11 cases. T22-004 now eligible: test cancellation and nonoverlapping range ownership in the actual transfer planner. Check GitHub run 46198673734 for the native Core package link before promoting T00-003.

Checkpoint 9: moved the durable Piece type into Core/RangePlanner.swift with the same Codable fields. App/Transfers.swift now uses the tested range allocator, invalidates stale lease IDs and checks exact coverage before merge. PackageTests/RangePlannerTests.swift passed with all 1–32 lane settings. Next verify app-target build, then a real cancelled URLSession request and ignored stale completion.

Checkpoint 10: extracted the production foreground FTP implementation to Core/FTPTransfer.swift, used by FTPForm. It refuses existing output paths and removes incomplete output on failure. Added a passive loopback FTP fixture and macOS XCTest for success, missing file and clobber protection. Independent ftplib test retrieved 76800 exact bytes and got 550 for absent file. Six Linux Swift tests still pass; Linux excludes native CFNetwork. Check the macOS package test on this commit before changing T16-005 status.

Checkpoint 11: split fast checkpoint validation into .github/workflows/checkpoints.yml. The native iOS workflow shares a SwiftPM checkout cache and serializes new runs per branch while keeping the running build alive. Validate both jobs on GitHub. Current T00-003 native integration run 46198673734; T16-005 native FTP test awaits the newer aa34f08 tree or successor. Original source inventory and structural dependency audit passed locally.

Checkpoint 12: Core/TransferDiagnostic.swift defines an allowlisted record; App/Transfers.swift sends only that record to OSLog and retains the last 128 for user-initiated export. App/DownloadP.swift provides the export. Two new tests passed, eight Swift tests total. T00-006 awaits iOS link. FTP fix at 7504c71d produced unsigned release artifact 15284617317 in run 46198510967. This establishes compilation of that version, not successful native FTP or physical-device behavior.

Recovery checkpoint: reviewed the staged diagnostics milestone from efcdd2f. Run 46198673734 at 3b00a918 passed all applicable steps including native linking and background downloads on the simulator. T00-003 VERIFIED. Next T00-004: centralize lifecycle transitions and exhaustively test the persisted state encoding.

Checkpoint 14: Core/TransferState.swift, App/Transfers.swift and PackageTests/TransferStateTests.swift. Swift 6.1.2 Linux: ten tests passed. Next T00-005: version the legacy array manifest, preserve it on migration failure, and test recovery when the primary snapshot is damaged. Separate priority defect: run 46199358232 built and passed native package tests, then stalled after some background ranges completed. Run 46198898104 passed the same background scenario on an earlier tree.

Checkpoint 15: Core/ManifestStore.swift, PackageTests/ManifestTests.swift and App/Transfers.swift. Historical array manifests migrate on next successful save, and backup bytes remain available. Verified with real temporary files on Linux. Next T00-006: check native linking of diagnostics from commit 531aff2. For background transfers, submit a self-contained range plan before suspension to avoid repeated process wakeups.

Checkpoint 16: changed RangePlanner, Transfers, AddSheet, README and RangePlannerTests. The fixed background submission path uses the already tested core and fixture, independent of adaptive work stealing (explicit requires for T03-011). Next inspect the matching iOS simulator job; require complete output after switching apps. Physical-device lock/reboot is outstanding.
