# Task 44 implementation evidence

Actual Linux: 17/17 pure Swift checks. Reproduce from repo root:
```sh
swiftc clean-discovery-app/ConnectionSupport44.swift release-preflight/task44/main.swift -o /tmp/xpl44-tests
/tmp/xpl44-tests
```
The raw log is result.log. These tests do not exercise iOS Keychain, actual network, UI, durable profile, or integration.

| ID | Source check | Actual execution / remaining |
|---|---|---|
| UI01 | PASS (pattern audit) | Apple UI render pending |
| UI02 | PASS (pattern audit) | All four widths and keyboard/accessibility pending |
| P01 | PASS (pattern audit) | Native SDK/socket/device pending |
| P02 | PASS (pattern audit) | Actual Keychain and UI retention pending |
| R01 | PASS (pattern audit) | Pure fallback tested; durable restoration integration pending |
| R02 | PASS (pattern audit) | Pure priority tested; real local probe and save preservation pending |
| R03 | PASS (pattern audit) | Pure missing IP tested; UI/search integration pending |
| D01 | PASS (pattern audit) | Pure unique/ambiguous/zero selection tested; UI integration pending |
| D02 | PASS (pattern audit) | Source call-path check only; full exclusive lifecycle regression pending |
| S01 | PASS (pattern audit) | Existing profile storage path retained; new integration/restart pending |
| S02 | PASS (pattern audit) | Pure target policy tested; real persistence and failure integration pending |
| L01 | PASS (pattern audit) | Source instrumentation only; actual runtime events pending |
| L02 | PASS (pattern audit) | Bounded/copy tests PASS; full credential redaction and integration pending |
| I01 | PASS (pattern audit) | Protected print bytes unchanged; regression pending |
| I02 | PASS (pattern audit) | Target manifest source check only; full runner and physical acceptance pending |

No acceptance row is marked full PASS without corresponding runtime evidence. Historical Build 8 evidence remains valid for its own source.
