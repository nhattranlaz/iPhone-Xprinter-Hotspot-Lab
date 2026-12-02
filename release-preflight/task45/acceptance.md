# Task 45 — Evidence matrix, 2026-12-02 ICT

Baseline 99d8b8eb5b408460c413671eb234d56396564f6e. Actual 17/17 existing isolated policy/log checks re-executed; 39/39 new core integration assertions executed on four exact blob-verified files, synthetic TCP callbacks and real temporary ProfileStore storage. No native network traffic or app build. Task 44 15/15 source-pattern results remain source checks only.

| ID | Offline evidence obtained | Remaining acceptance |
|---|---|---|
| UI01 | Approved UI source and target unchanged | Actual iOS rendering and interaction |
| UI02 | Source scroll/layout/accessibility audit inherited | 320/375/390/430 pt, keyboard, large text |
| P01 | Core exclusive UDP ownership, handoff and quarantine tested | Full model mock gate, real native bind/send/permission |
| P02 | Source retention/masked input and device-only Keychain policy reviewed | Full model mock and actual Keychain/UI, failure/return |
| R01 | Actual temporary saved IP reload and bounded startup probe tested | Full model UI prefill/real iOS return |
| R02 | Explicit IP overrides, nonlocal target refused, failed probe preserves durable profile | Actual native TCP and UI |
| R03 | Missing-IP policy, independent driver scan without credentials | Full model mock and device UI |
| D01 | Unique/multiple candidate policy, explicit selection, scan scope tested | Full model mock and device UI |
| D02 | Ownership excludes UDP/TCP/print overlap, handoff one-shot | Model mock verifies no ESP-Touch construction; native network |
| S01 | Real temp profile saves confirmed IP, replacement and restart reload | Model/UI and iOS storage |
| S02 | No save before paper, abort/timeout/denial preserve prior profile, cached IP not ready | Device behavior and storage error scenarios |
| L01 | Bounded log acceptance-vs-timeout distinction exercised, source stage/errno reviewed | Model log gate, real device logs; no RF inferred |
| L02 | Bounded log/copy tested; source credential and payload handling audited | Model synthetic secret checks and actual pasteboard/security |
| I01 | Print engine byte-identical; confirmation/closure ownership core tested | Full prior print regression and actual print |
| I02 | 25 unique target Swift files present; offline evidence recorded independently | Full current runner, Apple SDK, iPhone/XP-Q200 |

No row is declared fully accepted on actual iPhone. Current Build8 physical FAIL is retained. All 53 previous evidence files remain byte-identical.
