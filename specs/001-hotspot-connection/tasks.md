# Ordered tasks — active direction 2026-11-30
Historical proposals and evidence preserved in Git history and docs/research; RECOVERY-02, NETWORK-03 and old provisioning proposals superseded, not executed. Exclude legacy app/code from new implementation. No WWT2 changes; print frozen.
- [x] RECOVERY-01: historical checkpoint/inventory/build provenance; partial historical code audit, original skill unresolved.
- [x] OFFICIAL-RESEARCH-03: official source research, SDK 403, vendor protocol/skills open.
- [x] OFFICIAL-DISCOVERY-DESIGN-04: detailed clean-room contract, official API register, deterministic fixtures, safe source workflow. 7/7 numeric fixture arithmetic checked independently; 35 behavior scenarios NOT_RUN; no app implementation/build/device tests. See discovery-design.md and discovery-test-vectors.json.
- [x] OFFICIAL-DISCOVERY-IMPLEMENT-05: independent Foundation-only Swift logic + actor and local profile store, 42/42 design-indexed and 14/14 extra isolated checks PASS Swift 6.2.1 Linux; three exact source/test/log Git blobs verified. Platform adapters, app integration and real device NOT_RUN. See discovery-implementation-05.md. No app build or runtime changes.
- [x] OFFICIAL-DISCOVERY-ADAPTER-06: new isolated Apple adapter source and driver, permission sweep/route/closure/profile policy. Exact final Swift Linux 56/56 original + 27/27 adapter PASS; iOS target syntax parse only, SDK typecheck and device NOT_RUN. See discovery-adapter-06.md. No app/print/workflow changes.
- [x] OFFICIAL-DISCOVERY-INTEGRATE-07: new independent iOS target source, discovery UI/local permission, single manual IP check, explicit test-print and paper confirmation gate, saved hint/reconnect; 56/56 + 27/27 + 22/22 = 105/105 isolated checks PASS, iOS syntax parse only, SDK/project generation/build/device NOT_RUN. See discovery-integrate-07.md. No WWT2, legacy code or workflow changes.
- [ ] OFFICIAL-DISCOVERY-RELEASE-GATE-08 (PAUSED by Owner): exact new target closure and Apple SDK/XcodeGen/bridge/icon/signing/free quota/unused build-number evidence, safe manual workflow plan. No app build, upload, Actions, Codex, WWT2 or fees unless separately approved. If unsupported or evidence absent HOLD; do not repeat unchanged blockers. Provisioning HOLD.
- [ ] OFFICIAL-DISCOVERY-DEVICE-09: separately authorized one release/device test on iPhone and XP-Q200, no auto print; verify route, permission, discovery, reconnect and paper.
- [ ] OFFICIAL-PROVISIONING-10: superseded by P0 workstream below, not executed.
- [ ] OFFICIAL-MODULE-11: proven modules, separate WWT2 approval.

## Active branch reset — 2026-11-30
Owner requests clean-connection branch. Base 291c47815b9f95b5d5458457af447aa7eb58c9ba; main is archival, unchanged. Continue OFFICIAL-DISCOVERY-ADAPTER-06 only on clean-connection after Owner approval; no old connection code reuse, preserve lab-discovery source/test/log and existing print path. New implementation independent. No deletion of legacy files authorized in branch creation, no default branch change. No app build, Actions, Codex, WWT2 or fees.

## ADAPTER-06 checkpoint
Default branch clean-connection independently verified; main remains archival. This supersedes historical no-default-change note. Owner authorized adapter work on 861c0bb4a3e31edd8186e85824687b3b00ea11f3. Provisioning remains HOLD.

## INTEGRATE-07 checkpoint
Owner approved exact baseline 543c8eb4244322736c818d35d2913a7ad5f013ed on clean-connection. New source outside all seven existing workflow path filters. Existing print code frozen. Real device and SDK gates not passed; no TestFlight claim.

## P0 provisioning priority reset — 2026-11-30
- [x] XPRINTER-OFFICIAL-PROVISIONING-01: official source/SDK/transport research and acceptance plan, no exact Q200 firmware protocol proof; see provisioning-research-01.md. 105/105 previous PASS preserved, not rerun. No runtime changes.
- [x] XPRINTER-OFFICIAL-PROVISIONING-CAPABILITY-02: Self-test 2.4G/wait mode, QR twice decoded to Espressif WeChat-oriented page; official AirKiss documentation corroborates lead, exact firmware mode and own-hotspot radio/entitlement still HOLD. See provisioning-capability-02.md and provisioning-selftest-evidence.json. No code or transmission, prior 105/105 unchanged.
- [ ] XPRINTER-OFFICIAL-SMARTCONFIG-HOST-03: superseded by Owner ESP-Touch-only direction; not executed.
- [ ] Provisioning implementation and real-device release only after capability gate and separate Owner approval. Discovery release remains PAUSED.

## Mandatory approval rule
Every next task proposal includes task ID, baseline, scope/gates/limits and actionable Đồng ý / Không đồng ý controls. Await Owner approval before execution. Persist next proposal and checkpoint; release remains PAUSED. No code changes in CAPABILITY-02.

## ESP-Touch-only P0 checkpoint
- [x] XPRINTER-OFFICIAL-ESPTOUCH-HOST-03: official upstream V1/V2 source and Apple API research; host transport architecture, BSSID and ACK contracts, entitlement and zero-client RF measurement gates. Exact firmware version, licensed chipset, signed entitlement and AP-host feasibility OPEN; no runtime change or transmission. See esptouch-host-03.md. 105/105 historical checks unchanged.
- [ ] XPRINTER-ESPTOUCH-TRANSPORT-DIAGNOSTIC-04: superseded by Owner-approved HOST-TRANSPORT-04.

- [x] XPRINTER-ESPTOUCH-HOST-TRANSPORT-04: independent Swift/C dry-run plan and disabled native bind-only candidate; actual 26/26 isolated checks PASS, 105/105 preserved not rerun. Apple branch NOT_RUN, no datagrams. See esptouch-host-transport-04.md.
- [x] XPRINTER-ESPTOUCH-HOST-PREFLIGHT-05: isolated native inventory/bind-only source and safe Swift policy; 36/36 actual Linux checks PASS. Prior 105/105 + 26/26 unchanged; actual Apple SDK, signed entitlement, permission, AP identity and RF NOT_RUN. See esptouch-host-preflight-05.md.

- [x] XPRINTER-ESPTOUCH-ENTITLEMENT-GATE-06: repo/historical signing evidence inspected, official Apple requirements and diagnostic target/no-datagram permission/zero-client plan documented. Actual account approval/profile/signature UNKNOWN, real transmission HOLD. No source changes; 105/105 + 26/26 + 36/36 unchanged.

- [ ] XPRINTER-ESPTOUCH-APPLE-CAPABILITY-07 (PARTIAL — account assignment PASS from Owner screenshot; distribution/profile/signature OPEN): Multicast Networking Assigned on exact existing Xprinter App ID. No duplicate request. See esptouch-apple-capability-07.md and apple-capability-evidence-07.json. Real transmission HOLD. Read-only evidence review when available; no repeated research. No build or account writes.

- [ ] XPRINTER-ESPTOUCH-DIAGNOSTIC-SOURCE-08: cancelled by Owner; no separate diagnostic app.

- [ ] XPRINTER-ESPTOUCH-IMPLEMENT-08 (PARTIAL: protocol core + transport candidate + handoff source delivered, 64/64 isolated assertions PASS; full app wiring and Apple SDK/device NOT_RUN). See esptouch-implement-08.md. Prior 105/105,26/26,36/36 unchanged. No real packets.
- [ ] XPRINTER-ESPTOUCH-APP-INTEGRATE-09: superseded by Owner AUTO-CONNECT-09; no separate diagnostic app.

- [ ] XPRINTER-ESPTOUCH-AUTO-CONNECT-09 (PARTIAL): V2 nullable SSID verified from official SDK with required BSSID; pure encoder/flow and discovery-first UI source, 43 new PASS and 38 original encoder PASS rerun. Actual BSSID/version, native wiring and device join HOLD. See esptouch-auto-connect-09.md. No real packets or rights request.
- [ ] XPRINTER-ESPTOUCH-AP-IDENTITY-10 (RESEARCH COMPLETE; provisioning BLOCKED): Apple documents randomized Hotspot MAC; official receiver bssid_set is post-decode association, V2 sender still requires BSSID; no own-host API or both-omitted support verified. See esptouch-ap-identity-10.md. No code or new tests. Keep existing PASS evidence.

- [ ] XPRINTER-ESPTOUCH-DEVICE-EVIDENCE-11 (NEXT PROPOSAL; only with new evidence): exact printer model/firmware, official vendor clarification of ESP-Touch version/omission behavior, optional existing Wi-Fi observer BSSID comparison on owned Hotspot (not production dependency). No repeated searches without new evidence, no new app/rights, build, Actions, live provisioning, WWT2, Codex, print changes or fees. If evidence unavailable, pause.

## REFERENCE-REUSE-11 — Owner source-first correction
- [ ] XPRINTER-ESPTOUCH-DEVICE-EVIDENCE-11: superseded by reference-reuse direction; no redundant evidence-only cycle.
- [x] XPRINTER-ESPTOUCH-REFERENCE-REUSE-11: 19 public repos screened (10 conventional OSS repo licenses, 4 restricted vendor, 5 unknown); pinned abobija source/issue and additional existing-code evidence identified. Owner reports old TestFlight omitted SSID success. Conditional selection; both-omitted own-host not proven. Docs only; see esptouch-reference-reuse-11.md.
- [x] XPRINTER-ESPTOUCH-REFERENCE-INTEGRATE-12: test-only V2 omission port of pinned MIT reference, two synthetic vectors, 33/33 new checks (actual Preflight/Discovery sources), 81/81 rerun regressions, strict production unchanged. See esptouch-reference-integrate-12.md. Live app wiring and device acceptance OPEN.

- [ ] XPRINTER-ESPTOUCH-APP-EXPERIMENT-13 (NEXT PROPOSAL, Owner approval): integrate explicit lab-only V2 omission option in existing app source, no new app, strict default and native send disabled; route/permission/signature gate and real Discovery driver lifecycle, reference vectors and regressions; no actual passwords, traffic, build, TestFlight, Actions, Codex, WWT2, print changes or fees. Separate signed build and device approval required.

- [x] XPRINTER-ESPTOUCH-APP-EXPERIMENT-13: existing app source integration and 35/35 isolated controller/encoder checks; strict mode and native locks retained. Apple SDK/signing/device NOT_RUN. See esptouch-app-experiment-13.md.
- [ ] XPRINTER-ESPTOUCH-RELEASE-PREFLIGHT-14 (NEXT PROPOSAL): close current target/workflow mapping, actual entitlement/runtime permission evidence and native error/port handling; no legacy target build or automatic Actions, no live transmission, no build/upload without separate approval. If safe workflow change impossible, HOLD. No WWT2/Codex/fees.

- [ ] XPRINTER-ESPTOUCH-RELEASE-PREFLIGHT-14: PARTIAL. Native error/port fallback + signing guard 26 new isolated checks PASS, 35/35 rerun; correct-target inactive workflow draft. Live ASC number/storage/profile/permission and Apple SDK unresolved. See esptouch-release-preflight-14.md. No Actions.
- [ ] XPRINTER-ESPTOUCH-RELEASE-CLOSURE-15 (NEXT PROPOSAL): explicitly approve scoped first-join OS-enforced permission policy; close no-client bootstrap and signing provenance, obtain fresh ASC inventory and free artifact allowance, finalize exact current project preflight. No app build/upload/Actions without separate approval. No new app or rights, WWT2/Codex/print changes/fees.

- [x] XPRINTER-ESPTOUCH-RELEASE-CLOSURE-15: source closure for explicit first join OS controlled, locked default, 32 new isolated checks PASS, 60 prior checks rerun PASS; correct-target same-job no-artifact release draft inactive. Real ASC build list, signing and Apple SDK/device remain unverified. See esptouch-release-closure-15.md.
- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-16 (NEXT PROPOSAL, requires fresh ASC build inventory and Owner explicit one-run authorization): install manual-only workflow safely, exact source/build, verified free runner and actual signing/entitlement/IPA gate, one upload same job, no artifact storage or retry; if unavailable HOLD. No new app, WWT2, Codex, print changes or fees.

- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-16 (OWNER APPROVED; BLOCKED BEFORE DISPATCH): public standard macos-26 eligibility verified; no new run, no build/upload. Current ASC 2.0 build inventory/pending deliveries not available, candidate 5 unverified, connector lacks new workflow dispatch. Inactive draft unchanged. Resume same task only with new evidence and exact checkpoint; see esptouch-testflight-16.md. One-run allowance unused; no retries.

- [ ] TESTFLIGHT-16 resumed: Owner reports version 2.0 build 4. Candidate 5; manual-only release workflow installed, prefilled candidate and known build list, explicit inventory/pending confirmation gate. One-run approval unused. Manual dispatch required; no actual build/signing/upload. Stop if inventory or other gate fails.

- [ ] TESTFLIGHT-16 UX: one confirmation only, prefilled fixed build 5 and pinned preceding source SHA; all release checks retained. No dispatch; Owner to confirm build unused/no pending/no added fees and run once.

- [ ] TESTFLIGHT-16 actual attempt FAILED (run 46451030749): missing multicast in supplied provisioning profile; archive/upload skipped. One-run approval consumed. Next proposal XPRINTER-MULTICAST-PROFILE-FIX-17: verify existing App Store distribution capability/profile and replace only profile secret with verified regenerated profile. No retry/build until separate authorization.

- [ ] XPRINTER-MULTICAST-PROFILE-FIX-17: PARTIAL, actual Apple distribution capability and regenerated profile pending Owner portal; local read-only/explicit secret update helper prepared, not executed. No build/retry. Resume same task on new evidence.

- [ ] MULTICAST-PROFILE-FIX-17 actual regenerated profile (2026-12-01): exact app/distribution/cert/integrity PASS; multicast ABSENT. Stop secret update and build. Inspect existing App ID Capabilities and distribution restrictions before another regeneration.

- [ ] PROFILE-FIX-17: capability checkbox now checked, second download byte-identical to first (created before activation); multicast absent. Next distinct replacement App Store profile with same app/certificate, preserve old. No secret/build until verified.

- [ ] MULTICAST-PROFILE-FIX-17: fresh profile generated after capability enabled, actual multicast true and certificate/identity/integrity checks PASS. Secret update pending Owner action; no build. Separate approval needed for one new attempt.

- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-18 (OWNER APPROVED; BLOCKED BEFORE DISPATCH): Owner confirms existing profile secret replacement; public standard macos-26 and existing manual-only workflow checked, pinned source unchanged. Candidate 5; live ASC inventory/no pending delivery still needs Owner check, no new dispatch action in connector. One-run approval unused. Resume same task via manual workflow only if all gates hold, then inspect signing, IPA multicast/SHA-256 and Apple processing. No retry or source change. See esptouch-testflight-18.md.

- [ ] TESTFLIGHT-18 actual run 46562353301: FAILED at Archive; one-run approval consumed. Updated profile/signing assets PASS. No IPA or upload. Compiler State collision at CleanDiscoveryApp.swift:164-168, projected binding and type-check diagnostics. See esptouch-testflight-18.md.
- [ ] XPRINTER-SWIFTUI-STATE-COMPILE-FIX-19 (NEXT PROPOSAL, Owner approval): qualify five SwiftUI.State wrappers; inspect other target-wide collisions and remaining diagnostics; use available isolated typecheck/regression checks, distinguish actual iOS SDK from mocks, verify frozen print and ESP-Touch gates; update Constitution/Spec Kit and commit. No build/archive/Actions, upload, retry, secret/WWT2/Codex/resource changes or added fees. Prepare exact candidate release source pin for later separately approved release; do not activate release.

- [x] XPRINTER-SWIFTUI-STATE-COMPILE-FIX-19 scoped source fix and isolated regression: five wrappers qualified, Picker expression simplified; mock name-resolution RED/GREEN and exact protocol regression 38/38 PASS. Actual iOS SDK/Archive NOT_RUN (not authorized); old release workflow still pins prior failing source. See swiftui-state-compile-fix-19.md.
- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-20 (NEXT PROPOSAL; requires separate Owner approval): pin verified corrected candidate commit in existing manual workflow only; audit gate/trigger preservation, fresh ASC inventory build 5 unused/no pending, public standard runner/no added fees. One new dispatch only (Owner manual if connector lacks dispatch); actual archive/signing/IPA SHA-256/multicast and Apple status required. No automatic retry, new app, secret changes, print/ESP-Touch/WWT2/Codex or fees. Stop on any failure.

- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-20 (OWNER APPROVED; release preparation complete, manual dispatch pending): repin exact corrected candidate 578fb96251041fb4ed9f57822f4b8b05a513a103; only APPROVED_SHA changed in existing workflow. Preserve all historical PASS and signing/Multicast gates. Public standard macos-26 free. Build 5 conditional on fresh Owner ASC inventory/no pending delivery/no added fees. One new manual dispatch only; no retry. Verify actual archive/IPA signature/multicast/SHA-256 and Apple status afterward. See esptouch-testflight-20.md.

- [ ] TESTFLIGHT-20 actual run 46565328384: Archive and Export IPA PASS, inspection FAIL at root CFBundleIconName; upload skipped; single authorization consumed. No retained IPA. Actual iOS compiler fix verified.
- [ ] XPRINTER-IPA-ICON-VALIDATOR-FIX-21 (NEXT PROPOSAL, Owner approval): correct icon metadata check using documented nested primary icon path; test valid/absent/wrong/malformed/conflicting metadata fixtures and remaining assetutil rendition checks; preserve fail-closed signed entitlement, signature, provenance and SHA-256 gates. Audit remaining IPA inspection and upload prerequisites without running release. No icon redesign, app/print/ESP-Touch/secret/WWT2/Codex changes, build, Actions, upload, retry, new resources or fees. Update Constitution/Spec Kit and verify commit. Separate approval for next release.

- [x] XPRINTER-IPA-ICON-VALIDATOR-FIX-21: nested primary icon and structured rendition validator, 21/21 isolated tests PASS, workflow integration and remaining IPA gate audit. No app/source assets/signing/print/ESP-Touch changes; no build/dispatch/upload. Actual IPA inspection remains NOT_RUN; previous Archive/Export and 19/19 retained.
- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-22 (NEXT PROPOSAL, separate approval): repin existing manual release workflow to exact validator-corrected checkpoint, preserve all gates; fresh ASC build 5 availability/no pending, standard public runner/no added fees; one new release attempt, not retry. Verify 19+21 preflight tests, archive, export, icon, signed multicast, certificate, IPA SHA-256, Apple processing. Stop on failure; no app/print/ESP-Touch/secret/WWT2/Codex/resources/fees.

- [ ] XPRINTER-ESPTOUCH-TESTFLIGHT-22 (OWNER APPROVED; prepared, pending manual dispatch): repin exact candidate 60e12ae1a43a132ecbf9a1e2db85b28d6b2b5d23; only APPROVED_SHA changed. Historical Archive/Export, 19/19 runner and 21/21 isolated validator PASS retained, no rerun claimed. Public standard macos-26 free; build 5 conditional on fresh ASC inventory/no pending delivery/no additional fees. One new manual dispatch only, not retry. Verify actual combined 40 tests, icon/IPA signed entitlement/SHA-256 and Apple processing after run. See esptouch-testflight-22.md.

- [x] TESTFLIGHT-22 package/upload: actual run 46567003032 successful, 40/40 tests, icon, signing/Multicast and IPA SHA-256 gate PASS; Apple upload succeeded, one warning. Owner reports installed app; physical connection FAIL/NOT VERIFIED, ASC live status not independently read.
- [ ] XPRINTER-HOTSPOT-SSID-UX-23 (NEXT PROPOSAL, Owner approval): simplify connection UI to explicit Hotspot SSID/password, connect, inline progress/error and test print only after verified discovery; diagnostics collapsed. Do not clear password before start acceptance, clear transiently on actual start/background/cancel; no secret logging/persistence. Verify explicit SSID encoding with documented protocol/source and zero-client host path; no fabricated BSSID or assumption that SSID alone solves route/firmware issue. Test exact failure branches and cancellation; preserve print, release signing and 40/40 evidence. No build/upload/Actions, WWT2, Codex, new rights/resources or fees. Separate release approval.

- [x] XPRINTER-HOTSPOT-REQUIREMENTS-23A: requirements and source audit complete, official product/ESP-Touch/Apple evidence reviewed; exact firmware/security/identity, actual host route, RF and receiver join HOLD. No implementation or new tests/traffic. See hotspot-requirements-23a.md.
- [ ] XPRINTER-HOTSPOT-DEVICE-EVIDENCE-23B (NEXT PROPOSAL, Owner approval): collect exact model/firmware self-test, existing build 5 diagnostic rows and iOS Hotspot/local network settings; optional existing WiFi observer read-only scan of own hotspot; vendor question set; compare evidence with mandatory gates. No password, live provisioning, reset, code, build, Actions, upload, Codex, WWT2, new resources or fees. If evidence unavailable HOLD. UX-23 deferred; no automatic fallback or speculative rewrite.

- [ ] XPRINTER-HOTSPOT-DEVICE-EVIDENCE-23B (OWNER APPROVED; collection started, waiting for Owner device evidence): exact baseline verified, read-only checklist and vendor question set recorded. Request existing build 5 interface diagnostics and iOS settings first; existing self-test/label and optional owned-network observer thereafter. No live provisioning, reset, code/build/Actions/upload/Codex/WWT2/resources/fees. All unresolved 23A gates remain HOLD. Resume same task on evidence, no duplicate approval. See hotspot-device-evidence-23b.md.

- [ ] DEVICE-EVIDENCE-23B: Owner confirms step 1; screenshot 11:35 shows empty interface diagnostics and no verified local interface; section 4 network verification failure reported. Evidence recorded, G06 observed failure, native cause unknown. Next existing self-test and controlled ordinary-WiFi/hotspot inventory comparison if available, no credential transmission, reset, code, build, Actions or fees.

- [x] XPRINTER-ESPTOUCH-SIMPLIFY-24: exact official iOS sender and API audit, revised requirements and independent provisioning design, documentation only. Extra app gates removed from design (not runtime). Existing 23B empty interface evidence retained; exact Q200 protocol/BSSID/host route still HOLD. See esptouch-simplify-24.md.
- [ ] XPRINTER-ESPTOUCH-MINIMAL-DESIGN-25 (NEXT PROPOSAL, Owner approval): close minimal sender route/identity design using new source/device evidence only, exact protocol, BSSID contract, lifecycle and acceptance fixtures, separate LAN discovery. No prior discovery/IP or unnecessary preflight. If evidence missing HOLD; no speculative code, build, Actions, upload, live traffic, WWT2, Codex, resources or fees.

- [x] XPRINTER-ESPTOUCH-MINIMAL-DESIGN-25: focused source audit and minimal independent sender design, documentation only. Limited broadcast candidate, no Discovery prerequisites; BSSID omission conditional. Exact Q200 protocol/security and hosted zero-client transport unverified. No new tests/build/traffic. See esptouch-minimal-design-25.md.
- [ ] XPRINTER-ESPTOUCH-TARGETED-VALIDATION-26 (NEXT PROPOSAL, Owner approval): obtain new exact firmware/vendor and existing device route observations only; no repeat general research. If absent, HOLD and propose separate noncredential diagnostic authorization as appropriate. No app edits, live credentials, reset, build, Actions, upload, WWT2, Codex, resources or fees. Preserve approved UI and print.

- [x] XPRINTER-ESPTOUCH-TARGETED-VALIDATION-26: Owner BSSID decision, exact source audit and seven offline comparison vectors (5 different, 2 equal; five comparison assertions PASS), docs/evidence only. No direct Swift/SDK execution or device proof. Exact receiver version/security/transport HOLD.
- [ ] XPRINTER-ESPTOUCH-WIRE-CANDIDATE-27 (NEXT PROPOSAL, Owner approval): isolated offline Swift candidate and full golden vectors with explicit SSID/password, zero BSSID candidate for V2 only, UTF8/boundary/CRC/sequence tests, V1 separately and timing/ACK. No app integration, device traffic, app build, Actions/upload, WWT2/Codex or fees. Preserve print and previous tests; no claim firmware compatibility until physical evidence.

- [x] XPRINTER-ESPTOUCH-WIRE-CANDIDATE-27: independent offline Swift candidate, actual 70/70 assertions PASS, exact fixture and source blob verification. App target, print, runtime transport, signing and workflow untouched. No traffic/build/Actions/upload. V1 omission unsupported; V2 compatibility and actual host route unverified.
- [ ] XPRINTER-ESPTOUCH-HOST-TRANSPORT-28 (NEXT PROPOSAL, Owner approval): isolate minimal UDP sender route/session outside app, independently of Discovery, consume verified wire candidate; implement and test only simulated transport/error/timing/cancel/ACK cases, no arbitrary subnet restriction or duplicate preflight, no guessed interface/default credential broadcast. Preserve print and 70/70. Document precise remaining real-iOS/receiver test limits and next controlled device release plan. No app integration, real credentials or packets, app build, Actions/upload, WWT2/Codex/resources/fees.

- [x] XPRINTER-ESPTOUCH-HOST-TRANSPORT-28: isolated session and iOS BSD candidate, 70/70 wire rerun plus 42/42 memory-transport tests PASS. No source changes to existing app/encoder/print/workflow. Actual Darwin SDK, correct hosted route, RF and receiver remain unverified.
- [ ] XPRINTER-ESPTOUCH-HOST-ROUTE-CLOSURE-29 (NEXT PROPOSAL; Owner approval): close independent current target route resolver and session lifetime/poll ownership, audit native candidate including actual iOS SDK availability, no Discovery gate or guessed route. Use existing documented/observed interface evidence; if still unavailable, propose separately approved noncredential native diagnostics on existing app. Keep 70/70 and 42/42, no app integration/build/Actions/upload/real traffic/WWT2/Codex/resources/fees until separately authorized. No claim actual route or RF success.

- [ ] XPRINTER-ESPTOUCH-HOST-ROUTE-CLOSURE-29: offline route matching/lifecycle complete and 150/150 tests PASS; actual hosted interface identification and iOS SDK/RF HOLD. See esptouch-host-route-closure-29.md. No application integration, build or transmission.
- [ ] XPRINTER-HOTSPOT-ROUTE-EVIDENCE-30 (NEXT PROPOSAL; separate Owner approval): add only a read-only native inventory diagnostic to existing app (no ESP-Touch/credential transmission), expose getifaddrs result/errno and rows independently of Discovery, obtain actual Hotspot on/off zero-client observations, preserve app UI/print and 150/150. Compile/source changes and a later one-run TestFlight require their respective approvals; no automatic build/Actions/upload/WWT2/Codex/resources/fees. Do not claim route identity if observations insufficient; no new general research or BSSID work.

- [x] XPRINTER-HOTSPOT-ROUTE-EVIDENCE-30: diagnostic source and existing app UI wiring only, 150/150 regression plus 21/21 diagnostic checks PASS, actual Linux getifaddrs read-only. Apple SDK/UI runtime and Hotspot on/off device evidence NOT RUN. No app build/Actions/upload or changes to print, existing runtime provisioning or Discovery.
- [ ] XPRINTER-HOTSPOT-ROUTE-EVIDENCE-RELEASE-31 (NEXT PROPOSAL; separate Owner approval): audit exact diagnostic candidate and release pipeline, prepare one TestFlight build of existing app, candidate build number 6 only if verified unused; verify no-fee limits and signing, retain IPA checks. Owner manually trigger once if connector cannot dispatch. Read-only Hotspot diagnostics on device, no provisioning traffic, no automatic retry, no printer changes, no WWT2/Codex/new resources or fees. If preflight/authorization incomplete HOLD. No release under task 30.

- [ ] XPRINTER-HOTSPOT-ROUTE-EVIDENCE-RELEASE-31: workflow prepared and source/evidence verified; one-run approval conditional and unconsumed. Owner must verify ASC iOS 2.0 highest build 5, 6 unused, no pending uploads, existing membership/no added fees. Manual dispatch only once after gates; no retry. Read actual runner logs, IPA SHA-256 and Apple delivery before marking release complete. Device comparison after release. See xprinter-hotspot-route-evidence-release-31.md.


- [x] XPRINTER-UI-RESTORE-32: source candidate; 12/12 isolated form tests, 20/20 static checks, 171/171 inherited. Build 6 Owner-reported release success, UI FAIL; no further release. See xprinter-ui-restore-32.md.
- [ ] UI runtime acceptance (Apple SDK, device layout/keyboard/interactions) HOLD.
- [ ] XPRINTER-UI-FUNCTION-CONTRACT-33 (next proposal, separate approval): independent actual full SSID/password action, verified route, preserve layout and engine safeguards; no real credentials or release without approval.


- [x] XPRINTER-UI-FUNCTION-CONTRACT-33: source contract and mock bridge 44/44 PASS; approved layout frozen; 171/171 inherited. Runtime live owner/verified Hotspot route/mode HOLD; no release. See xprinter-ui-function-contract-33.md.
- [ ] XPRINTER-RUNTIME-OWNERSHIP-34 (next proposal; separate approval): close actual exclusive ownership/lifecycle and route/mode evidence gates; no live transmission or release without approval.


- [x] XPRINTER-RUNTIME-OWNERSHIP-34: source candidate and 42/42 ownership tests, 14/14 static checks; 44/44, 13/13 and 171/171 inherited. Live sender locked, real device and printer close callback HOLD. See xprinter-runtime-ownership-34.md.
- [ ] XPRINTER-PRINT-CLOSURE-AND-RUNTIME-35 (separate approval): verify actual close callback, continuous operation and integration; no print bytes/layout change, live traffic or build without approval.


- [x] XPRINTER-PRINT-CLOSURE-AND-RUNTIME-35: source candidate; 33/33 lifecycle, 26/26 composition, 42/42 exact regression rerun, 15/15 static checks; historical evidence retained. Normal confirmed closure releases owner; native app/device HOLD. See xprinter-print-closure-and-runtime-35.md.
- [ ] XPRINTER-OFFLINE-INTEGRATION-CLOSURE-36 (next proposal, separate approval): verify actual model/driver/adapter integration with stubs and rerun outstanding regression suites, keep live route/mode/owner gates locked.


Task 35 final review: retain original NWConnection.cancel() rather than forceCancel() after send or cancellation; wait for .cancelled and preserve close-deadline quarantine. Actual Linux rerun 33/33 and 26/26 unchanged logs. No Apple SDK or real network test. Source Git blob 0f399bcdb2326467f8c8140e9935a43ce898ea85; SHA-256 b7cb792fb3a0cf2c2944b59c520589475922cff4affeef1a3ddea486eeac2c48.


- [x] XPRINTER-OFFLINE-INTEGRATION-CLOSURE-36: 343/343 actual regression rerun and 43/43 new core integration; approved UI frozen, startup saved-IP candidate and fresh reprint, no live sender. See xprinter-offline-integration-closure-36.md.
- [ ] Native app model / Apple SDK / device route and actual hardware acceptance HOLD; separate approval required.


- [x] XPRINTER-APP-RUNTIME-CLOSURE-37: 38/38 unchanged model + 15/15 temporary mock host integration, 53/53 PASS. Preserve 386 prior evidence. Production source and target unchanged, Apple SDK/device HOLD. See xprinter-app-runtime-closure-37.md.
- [ ] Existing Build 6 read-only route/mode evidence; separate Owner approval before release/live send.


- [x] XPRINTER-DEVICE-EVIDENCE-CLOSURE-38: historical Build 6 release audit PASS, screenshots/hash verified, compatibility evidence reviewed, no code changes.
- [ ] XPRINTER-DEVICE-EVIDENCE-CLOSURE-38 device gate HOLD: await actual Build 6 read-only OFF/ON snapshots, client count and existing exact receiver evidence. Resume same task; no new speculative work or release. Build 7 HOLD. See xprinter-device-evidence-closure-38.md.

- [x] Task 38 partial native device snapshot: 56 rows/4 IPv4/0 complete pairs; inventory read succeeds.
- [ ] Task 38: inspect individual IPv4 lines and label OFF/ON and client count; route still HOLD, no new task or release.

- [x] Task 38 IPv4 detail evidence: compact mask rejection confirmed in diagnostic/Discovery; 20:53 actual rows.
- [ ] XPRINTER-DARWIN-NETMASK-FIX-39 (proposal; separate approval): shared bounded decoder, audit affected consumers, offline regressions, preserve locks/UI/print; no build/traffic.


- [x] XPRINTER-DARWIN-NETMASK-FIX-39: shared decoder, six source consumers, 29/29 new tests, 21/21 exact regression, 12/12 static assertions; 439 historical retained. See xprinter-darwin-netmask-fix-39.md.
- [ ] Apple SDK/device mask and route acceptance; separate release-readiness approval. Build 7 HOLD; no real sender.


- [x] XPRINTER-BUILD7-READINESS-40: offline readiness audit, 90/90 rerun (50 core + 40 existing release checks); 468 core historical preserved, 418 not rerun. Target and release gap audit complete; no code/workflow change. See xprinter-build7-readiness-40.md.
- [ ] XPRINTER-BUILD7-DIAGNOSTIC-RELEASE-41 (proposal only): fresh ASC/signing/no-cost evidence, pin exact source and corrected test include, all regression/Apple SDK/IPA gates before one separately authorized upload. Sender locked; stop on unmet gate, no retry.


- [x] XPRINTER-BUILD7-DIAGNOSTIC-RELEASE-41: workflow prepared, 90/90 local reruns, 468 historical preserved; exact pinned source and mandatory full Linux gate plus macOS SDK/signing/IPA checks. No dispatch.
- [ ] Task 41 release HOLD: fresh Owner ASC inventory, 7 unused, no pending delivery, no added fee; single permitted workflow number 6 attempt 1 only. Verify runner results, IPA digest and Apple receipt before acceptance; no retry. See xprinter-build7-diagnostic-release-41.md.

- [x] Build 7 Owner-reported installed; diagnostics pass, connection FAIL; release receipt/SHA not independently checked in task 42.
- [ ] XPRINTER-ESPTOUCH-LIVE-TRANSMISSION-42: source candidate, 16/16 pure selector PASS, 468 historical preserved. Full integration/Apple SDK/reconnect and physical acceptance HOLD; no release. See xprinter-esptouch-live-transmission-42.md.

Task 42 final source review: peer endpoint check added to native TCP success; saved-IP bounded startup probe rearmed on each genuine foreground entry (not repeated timer retry, not identity or auto-print). Exact RuntimeOwnership34.swift Git blob e2f6b31d6f50997c28eec91b5f71d65887965f4b independently matched local SHA256 7908222b0065576bffc55d2f1cac63a3bd0615f9fc542180fc2fe804638680c4; 13/13 new ownership assertions executed, including timeout handoff, close, cancellation and route drift. Total 29/29 actual isolated checks; 468 historical retained, not rerun. Native TCP and foreground rearm integration still untested. Reproduction fixtures and logs under release-preflight/task42. No app build or workflow dispatch.

## BUILD8-LIVE-RELEASE-43 — 2026-12-01
Owner approved baseline 0fa7ad8047978b473ca2568e5ad2f8fdd3bd300e and one conditional live candidate TestFlight release; no retry or credential send from development. Build 7 run 46673531211 attempt 1: Linux 468/468, macOS 171/171, Python 40/40, Xcode 26.6/iOS SDK 26.5, signing/Multicast and signed IPA verification PASS; SHA256 b43e8c32dabba7708935329ad777d15ff773e701aff2f237d1d732cd58659c45, Apple delivery 50b81a48-d788-431f-9bfa-f2dd3df3f76d, upload success, one warning 90725 (iOS 27 SDK required April 2027); Owner reports physical connection FAIL. Re-executed retained task 42 local Swift route/ownership suites 16/16 + 13/13 with exact source blob matches and byte-identical logs. Direct Git DNS unavailable, Apple SDK unavailable on local Linux. Historical 468 script pins old model and expects locked sender; do not edit or relabel it. Candidate gate separately executes shared 415 on current sources, 29 task-42 tests, and new 15 mock model tests (459 expected, NOT RUN yet). Only native transport construction substituted, real route selector, wire plan, host session, ownership, driver and model used with synthetic inputs. Actual iOS SDK, archive, current signing, IPA SHA and Apple upload pending. Public repo standard runners free per https://docs.github.com/en/billing/concepts/product-billing/github-actions and https://docs.github.com/en/actions/reference/runners/github-hosted-runners; no cache/artifact upload, account billing not visible. No new Actions dispatch API or ASC connector available. Owner must verify fresh complete ASC iOS 2.0 build list, 8 unused, no pending delivery/no additional fee before single manual dispatch. No app code/UI/print changes in task 43, no live traffic, WWT2, Codex or fees.

Workflow prepared, source pin d754ebb8d7652af51c0cf5a0208301330377d225. Manual only, run_number 7 attempt 1, supplied ASC list requires 4/5/6/7, build 8 must exceed all observed builds, no pending upload and no extra fee. Historical exact 468 and current 459 are separate mandatory Linux gates, no double-count claim. macOS 171 + 40, iPhoneOS native UDP/TCP typecheck and full archive/sign/IPA verification precede sole upload. Metadata owner-live-v2, old experimental compile flags off; no artifact upload/cache. 19 static workflow string checks pass; YAML execution, Apple SDK, current integration, signing and Build 8 SHA remain NOT RUN. No dispatch capability. Owner manual only after fresh ASC verification; do not retry.

### Task 43 release closure — Owner device evidence 2026-12-01, 23:49–23:51 ICT
Release authorization consumed: workflow run 46689496012 number 7 attempt 1, both jobs success. Exact source d754ebb8d7652af51c0cf5a0208301330377d225; Linux job 142792647717 actual 468/468 historical and 459/459 current (415 shared, 29 isolated, 15 mock integration); macOS job 142793495530 actual 171/171 and 40 release tests, iPhoneOS native UDP/TCP typecheck, full archive, signing, Multicast, icon and same-job IPA gates success. Xcode 26.6, iOS SDK 26.5; IPA SHA256 bd45fa2f79ebca3130c8ead2c414fa8bc6704a73456be04aeafa5e825c0b1b59; Apple upload succeeded with no errors and warning 90725 (April 2027 SDK requirement), delivery 66fd4371-ebb9-4c95-99ae-79c139ebaaf0. No retry.
Owner screenshots IMG_8270/IMG_8271: simplified form, 23:49 connecting spinner, 23:51 generic connection failure and test print disabled. Device UI matches requested layout, physical connection acceptance FAIL. Status alone does not prove UDP datagrams were sent or transmitted over RF, route belongs to own hotspot, ESP-Touch receiver decoded, DHCP join, ACK, TCP probe outcome or printer identity. Wi-Fi icon visible; no conclusion about actual route. Actual failure branch unknown because UI collapses errors. Preserve UI and print; next discriminating evidence is printer's current network self-test (SSID/IP only, no password) after existing attempt, to separate provisioning from discovery. Any further code, new release or credential send from development not authorized here. No screenshot binaries, secrets or raw cellular identifiers committed; no app/workflow changes.
