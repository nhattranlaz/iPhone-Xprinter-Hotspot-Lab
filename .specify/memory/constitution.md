# Xprinter Hotspot Lab Constitution — initial local governance draft
Owner approval 2026-11-30: independent Lab first, no WWT2 change until separate authorization. This is manually authored governance, not official Specify CLI installation.
1. One branch main; no build, upload, Actions dispatch, deployment, Codex, new paid services or additional resources without explicit approval.
2. Preserve known IP -> TCP 9100 -> ESC/POS printing. Do not redesign proven path. All claims scoped to exact source, tests and hardware.
3. Never hardcode interface names, hotspot address, subnet, mask or broadcast. Resolve dynamically, reject ambiguity. Only probe user-authorized local subnet with bounded concurrency, timeout, cancellation, no automatic print to unknown hosts.
4. Credentials stay local; no passwords, secrets or raw credential payload in logs, Git or telemetry. Use public iOS APIs only; local network permission and multicast entitlement verified separately. No fake BSSID or ACK.
5. No ACK means unknown join; independently verify. Open 9100 alone not printer identity; require verified model-specific response or explicit user confirmation/test print.
6. Save checkpoint, failure register, evidence and next task; verify HEAD. No repeated failed approach without changed evidence. Owner approves each proposed task. Physical print PASS requires physical evidence.
7. Source/license provenance, tests, signed build and real hardware acceptance gates before WWT2 integration; separate permission for release.

## Owner amendment — 2026-11-30
Connection and discovery must be newly designed from current official vendor and platform sources, not old connection code or legacy app analysis. Freeze working print engine. Independent discovery may proceed before provisioning; firmware capability gates protocol selection. Distinguish vendor docs, proposed design, actual SDK inspection and real device evidence. Do not label newly authored skills as vendor-official.

## Owner branch decision — 2026-11-30
Owner explicitly authorizes a new branch in Xprinter Hotspot Lab only. clean-connection is the sole active development branch; main remains archival and unchanged. This supersedes the earlier main-only rule for Lab, not for WWT2. Retain the verified new lab-discovery core and its 56/56 historical fixture evidence. Old connection/provisioning/discovery code must not be reused or integrated; files remain in Git tree as historical content until separately approved removal. Preserve working print engine byte-for-byte. Do not build, run Actions, deploy, use Codex, change default branch or incur fees without approval.

## Owner priority amendment — 2026-11-30
Prioritize P0 provisioning: one iPhone hosts WiFi and joins an unconfigured XP-Q200. Discovery release is paused until separately authorized. No old connection/app analysis. Select only a documented exact hardware/firmware transport; no guessed credentials/protocol, firmware flashing or test transmission without approval. Preserve working print and exact existing discovery source/test evidence.

## Mandatory task approval — Owner rule 2026-11-30
For every next task, provide clear proposal (task ID, repo/branch, baseline, scope, acceptance/evidence, prohibitions) and two actionable chat controls Đồng ý / Không đồng ý. Do not execute before explicit Owner approval. Save the next proposal and checkpoint in Spec Kit. Status inquiries do not authorize execution. No release without separate approval. Applies to all future Lab tasks; preserve existing WWT2 owner rules independently.

## ESP-Touch-only Owner correction — 2026-11-30
XP-Q200 only uses ESP-Touch per Owner. Scope V1/V2 official source, exact supported version/chipset not independently verified. Exclude AirKiss, BLE, SoftAP, Wireless Link and old connection code. Historical research is archival. P0 same-phone Hotspot provisioning; prove public host transport/entitlement and supported protocol before actual credentials. Preserve 105/105 and print. Every next task has explicit proposal and Đồng ý/Không đồng ý controls; no build or release without separate authorization.

## Owner simplification — IMPLEMENT-08 (2026-11-30)
Use historical LAB3, TestFlight build 4 and confirmed Multicast Assigned without duplicating research or separate diagnostic app. Prior evidence remains scoped, not proof of new runtime. Direct existing app implementation only; include actual profile/signature entitlement checks in signing gate. No old connection source reuse, print changes, real credentials/packets, build, Actions, Codex, WWT2 or fees absent explicit authorization. Keep approval controls and checkpoint.

## Owner UX correction — AUTO-CONNECT-09
Do not require secretary to know SSID, BSSID, IP, subnet or ESP-Touch version. Discovery first, password-only goal if supported. V2 omitted SSID with real BSSID proven in official sender documentation; both omitted not proven. No fabricated identity or generic device name, new entitlement request or new diagnostic app. Preserve explicit print confirmation and approval controls. Report incomplete provisioning honestly.

## AP identity guard — AP-IDENTITY-10
Do not use a fixed, cached across sessions, invented, or inferred BSSID for iPhone Personal Hotspot. Apple documents interface MAC randomization. Do not confuse receiver station association policy with ESP-Touch sender requirements. Existing owned-network observation for Lab may be proposed, not a required second device in production. Keep no technical input fields for secretary, discovery-first and explicit approval controls. Pause if new device/vendor evidence unavailable instead of repeating research.

## Owner source-first rule — REFERENCE-REUSE-11
Prefer official documents, working app samples and existing licensed implementations over speculative protocol redesign. Owner real-device evidence of SSID omission accepted within its scope. Explicit source-defined zero-BSSID omission experiment permitted only after separate approval with synthetic data, not treated as actual verified AP identity or default/live behavior. Preserve source license/provenance, privacy, new transport and existing tests. No legacy Lab connection code or new diagnostic app; mandatory approval controls remain.

## Reference integration checkpoint — REFERENCE-INTEGRATE-12
Keep MIT attribution/license and exact reference behavior scoped to test-only V2 omission experiment. Never treat zero BSSID as verified actual identity or test PASS as physical join. Preserve strict default and prior test evidence; no app build, live traffic, new app or permission research without separate approval. Mandatory next task controls.

## APP-EXPERIMENT-13
Preserve strict defaults and explicit locked V2 omission experiment in existing app. No real transmission until separate release approval plus verified signing, permission and current host route. Never dispatch legacy ios-clean release target for new code. All old test evidence remains scoped. No new app, additional Apple rights, WWT2, print changes, Codex or fees. Approval controls mandatory.

## RELEASE-PREFLIGHT-14
Do not dispatch legacy workflow or reuse fixed old artifact. Require exact approved SHA/current project, verified unused build, verified profile and actual signed multicast, free artifact allowance, IPA digest. Keep manual package draft inactive until approval. No fabricated permission grant; any first-join policy change requires explicit Owner approval and OS enforcement, strict default preserved. No build, Actions or upload absent authorization.

## RELEASE-CLOSURE-15
Owner approves lab-only OS-enforced first join without pretending permission is granted. Runtime package markers are selection, not proof of signature; independent actual IPA signing/profile/multicast and provenance checks required before distribution. Native flags only in separately approved release. Prefer same-job verified upload without retained artifacts or cache; no automatic retries, new app, extra rights, WWT2 or fees. Verify fresh build inventory and explicit approval before running. Strict default remains locked.

## TESTFLIGHT-18 release checkpoint — 2026-12-01
Owner reports replacement of existing APPLE_PROVISIONING_PROFILE_BASE64 and explicitly authorizes exactly one new manual build/upload, conditional on current unused build, zero additional fees and actual signing/IPA gates. This is not permission to rerun the failed run, bypass workflow gates or trigger by push. Retain existing public standard runner and no artifact/cache upload. No new source, printer, WWT2, Codex or resources. If current ASC inventory cannot be read, Owner must check it before manual dispatch; signed profile/IPA and Apple processing remain NOT_RUN until actual evidence. Resume same approved task, no duplicate approval or automatic retry.

## TESTFLIGHT-18 actual failure checkpoint — 2026-12-01
One approved new run 46562353301 consumed. Signing asset/profile preflight PASS after Owner secret update; actual signed IPA and Apple upload NOT_RUN because Archive failed. Preserve new profile and frozen print engine. Fix only evidenced compiler failures after separate Owner approval, validate actual SwiftUI target where available, update pinned source only under authorized release preparation. No retry or new run without separate release approval.

## SWIFTUI-STATE-COMPILE-FIX-19 — 2026-12-01
Owner authorizes narrow source correction and isolated compiler/regression checks, not application build, release or Actions. Preserve print engine, ESP-Touch, signing, profile and workflow. Qualify five SwiftUI.State properties; simplify exact Picker diagnostic without changing selection behavior. Linux Swift mock name-resolution checks and actual pure Swift protocol regression are not Apple SDK proof. Future release must pin corrected verified source (old workflow still pins failing f1607f1); separate approval required. No retry, secret, WWT2, Codex, resource or fee changes.

## TESTFLIGHT-20 release checkpoint — 2026-12-01
Owner approves one new conditional manual build/upload from corrected candidate 578fb96251041fb4ed9f57822f4b8b05a513a103. Repin existing manual-only workflow to exact candidate, preserving all signing/IPA/multicast/provenance gates and first-attempt/public repository guards. No retry of old runs, no additional workflow/resource, no secret/print/ESP-Touch/WWT2/Codex changes or fees. Fresh ASC inventory/absence of pending delivery and existing membership required before dispatch; if connector lacks dispatch Owner uses existing one-confirmation UI. Do not assert signed IPA or Apple success without actual evidence.

## TESTFLIGHT-20 result — 2026-12-01
Approved single release attempt consumed: Archive and Export IPA passed on actual Xcode 26.6; inspection failed on root CFBundleIconName lookup. Preserve source/signing/profile/print/ESP-Touch. Do not bypass icon validation or rerun. Correct validator only after separate approval, use official nested primary icon structure and fail-closed fixtures; audit remaining IPA checks for format assumptions. Actual signed entitlement and digest verification and Apple upload not reached.

## IPA-ICON-VALIDATOR-FIX-21 — 2026-12-01
Owner approves validator-only correction, no app, print, ESP-Touch, signing/secret, build, Actions, upload, retry, WWT2, Codex or fees. Use Apple nested primary icon metadata and exact matching named Icon Image rendition pairs 120x120, 180x180, 1024x1024; reject malformed/missing/conflicting metadata. Keep existing signature, profile, certificate, Multicast, source and SHA-256 gates. No claim of real assetutil/IPA validation from synthetic fixtures. Existing workflow source pin still old; separate release approval required before repin and dispatch. No bypass.

## TESTFLIGHT-22 release checkpoint — 2026-12-01
Owner approves one new conditional manual release from validator-corrected candidate 60e12ae1a43a132ecbf9a1e2db85b28d6b2b5d23. Repin existing workflow only; preserve 19/19 runner preflight, Archive/Export PASS and 21/21 isolated validator tests with their evidence scope. All signing, icon, Multicast, SHA-256, public runner, first-attempt and single confirmation gates retained. Fresh ASC inventory/no pending delivery and no added fees required. No retry, app/print/icon/ESP-Touch/secret/WWT2/Codex changes or resources. No actual release until gates satisfied; manual dispatch if connector lacks action.

## Owner device feedback — 2026-12-01
Build 5 installed and opened per Owner. UI too complicated; password-only provisioning clears input and appears idle after tap. Owner requests explicit iPhone Hotspot SSID entry. No claim of automatic own-AP SSID or physical join. Prior password-only UI direction superseded for proposed manual SSID option, subject to Owner approval of implementation. Keep password local and transient, show precise progress/failure at action, preserve print, no fabricated BSSID or route, no automatic traffic/retry, new Apple permissions, fees, build or WWT2 without approval.

## Owner technical prerequisite rule — REQUIREMENTS-23A (2026-12-01)
Owner approves two independent main-screen actions (SSID/password provisioning and LAN discovery); implementation remains HOLD until exact hardware protocol/security, AP identity or supported omission, current host route, zero-client RF and receiver join evidence are established. No fabricated BSSID, private API, indiscriminate credential broadcast or permanent second-device requirement. Preserve signed build 5 and print. Collect nonsecret evidence first; no code/build/upload/Actions/WWT2/Codex/fees. See hotspot-requirements-23a.md.

## DEVICE-EVIDENCE-23B — 2026-12-01
Owner approved read-only device evidence collection using existing build 5 and XP-Q200. No application changes or provisioning traffic. UI remains approved but deferred pending required technical evidence. Record scoped observations separately from native/RF/receiver proof; no passwords, reset, purchase, new build, Actions, Codex, WWT2 or fees.

## ESPTOUCH-SIMPLIFY-24 — Owner correction
Use upstream ESP-Touch minimum requirements; no prior Discovery/IP/peer, arbitrary subnet limits or duplicate bind-only prerequisite for provisioning. User inputs SSID/password only, no optional custom data, default one target, AES conditional on receiver. Keep BSSID/protocol compatibility and valid local OS route/permissions as technical requirements; no invented identity or indiscriminate credential broadcast. Separate actual session ownership from Discovery. Engineering evidence gates are not extra user workflow gates. Two independent UI actions approved. No runtime edits until separate approval and sufficient design evidence; preserve print/signing/build 5. See esptouch-simplify-24.md.

## ESPTOUCH-MINIMAL-DESIGN-25 — 2026-12-01
Keep SSID/password only in approved provisioning UI and separate credential-free LAN discovery. Prefer BSD UDP limited broadcast candidate with verified current local route targeting independent of Discovery; no blind default/all-interface credential sends. BSSID omission is conditional, not proven by zero CRC or third-party receiver report. Exact Q200 mode/security and zero-client host route remain HOLD; no further broad research or runtime edit until evidence and approval. Preserve build 5, signing and print. See esptouch-minimal-design-25.md.

## TARGETED-VALIDATION-26 — Owner BSSID decision
Owner confirms real XP-Q200 joins without requiring BSSID; no more own-host BSSID acquisition research or new rights. Preserve protocol fields, use evidence-backed omission representation; exact version/security still not proven. Use official packet framing/padding as priority; full arrays not only count. Offline source-model comparison 5/7 sequences differ from Dart for unaligned ASCII password despite same count. No app changes, physical join claim or live send. Separate offline candidate approval required. See esptouch-targeted-validation-26.md.

## WIRE-CANDIDATE-27 — 2026-12-01
Owner approves offline Swift candidate only. Keep full SSID/password, official V2 clear IPv4 framing, explicit zero BSSID omission candidate (not real AP identity nor receiver wildcard guarantee); V1 known-BSSID reference only until omission evidence. Independent offline test 70/70 actual Linux Swift PASS; no app integration or network traffic. Timing policy and ACK intents are not measured transmission. Retain build 5, approved independent UI actions, print, signing and all prior scoped evidence. Separate approval for transport candidate or any release. See esptouch-wire-candidate-27.md.

## HOST-TRANSPORT-28 — 2026-12-01
Owner approves standalone UDP transport candidate and mocked tests only. No Discovery prerequisite, prior printer IP, fixed subnet size, separate bind-only gate or fabricated interface/route. Consume wire-27 unchanged. Bind actual socket to current target interface and limited broadcast; caller must establish correct host route, never default/all-interface credential send. 70/70 wire regression and 42/42 simulated session checks pass. Apple-specific adapter branch not typechecked against iOS SDK or executed; route resolution and actual RF/receiver acceptance remain HOLD. No app integration/build/Actions/upload/real traffic/WWT2/Codex/resources/fees. See esptouch-host-transport-28.md.

## HOST-ROUTE-CLOSURE-29 — 2026-12-01
Owner authorizes isolated route/lifecycle candidate, not app integration or live traffic. Actual Linux regressions 70/70 + 42/42 and 38/38 new mock checks pass. Public BSD inventory exposes errors/empty/unknown target separately. Do not infer hosted AP from interface name, private IP or a sole candidate; verified current target evidence still required and no automatic own-hotspot identification established. No new Discovery prerequisite, arbitrary subnet cutoff, credential logs or BSSID research. Serialized owner cancels on foreground loss, teardown and route drift; actual app lifecycle wiring and Apple SDK/RF remain untested. Next concrete step requires separate approval for minimal read-only device diagnostics in existing app, not another speculative design loop. No build, upload, Actions, WWT2, Codex, resources or fees. See esptouch-host-route-closure-29.md.

## HOTSPOT-ROUTE-EVIDENCE-30 — 2026-12-01
Owner approves adding only on-demand read-only interface diagnostics in existing Xprinter app. Preserve previous print/provisioning/discovery behavior, release flags, signing and all 150/150 offline regressions. Native diagnostics independent of Discovery and storage, no SSID/password/MAC collection, no UDP socket or provisioning send, no automatic route inference or persistence. 21/21 diagnostic checks including real Linux getifaddrs pass; Darwin branch and SwiftUI runtime not verified. Source only, no app build, Actions, upload, WWT2, Codex, new resources or fees. Separate approval for release and subsequent physical evidence; do not claim device route closed from Linux results. See xprinter-hotspot-route-evidence-30.md.

## ROUTE-EVIDENCE-RELEASE-31 — 2026-12-01
Owner approves one conditional diagnostic-only TestFlight release, source e00921c8cbadc94c48f774b68a00ad279d08f9a2, candidate iOS 2.0 build 6. Standard public macos-26 runner free; account/Apple membership and current ASC uploads not independently observable. Historical build 5 signing/upload confirmed, not evidence of new IPA. Existing workflow updated; disable legacy ESP-Touch sender Swift/C compile flags in diagnostic package, preserve exact source and mode metadata, signing/Multicast/icon/SHA-256 checks; re-run 171 standalone tests on runner. No app/print/secret/workflow auto-trigger change beyond approved release workflow. Dispatch HOLD until Owner verifies build 6 unused and no pending delivery/no added fee; connector cannot initiate new dispatch. No retry. See xprinter-hotspot-route-evidence-release-31.md.


## UI-RESTORE-32 — 2026-12-01
Owner reports Build 6 release success / UI FAIL. Approved two independent actions restored in source; editable SSID/password, reveal, advanced diagnostics, independent LAN search and explicit print confirmation. UI-only provisioning HOLD, no legacy sender call. 12/12 isolated Swift policy and 20/20 static checks; 171/171 inherited. Apple SDK/device UI and keyboard acceptance HOLD. No release/traffic/Actions. See xprinter-ui-restore-32.md.


## UI-FUNCTION-CONTRACT-33 — 2026-12-01
Owner approved task-32 layout; frozen. UI input contract aligns with WireEncoder (UTF-8 byte counts, no embedded NUL, no trimming). Two independent actions retained; submit now passes complete SSID/password to typed ProvisionEngine33 contract, not legacy password-only path. Exact wire-27, host-28, host-29 source reused in target without native UDP adapter. App explicitly passes releaseAuthorized=false, verifiedTarget=nil, mode=nil, owner=nil; no runtime live send or ownership handoff, no guessed route. 22/22 pure Swift and 22/22 actual engine + mock UDP checks pass; 171/171 prior evidence unchanged, not fresh rerun. Apple SDK/UI device, current Hotspot route, exact firmware mode and real send/reconnect remain HOLD. No build/Actions/TestFlight/traffic/WWT2/Codex/fees. See xprinter-ui-function-contract-33.md.


## RUNTIME-OWNERSHIP-34 — 2026-12-01
Owner approved task 34 from 17842765a4061302a4f6e7ca51746edf0d9a45b6. Frozen task-32 layout; new serialized ownership state for UDP/one-shot ACK handoff/Discovery/Print, outstanding close and quarantine. App model removes obsolete password-only call path and connects existing engine with release=false, verified target=nil, verified mode=nil, owner=nil; no native sender. Discovery drain is a concurrency condition, not prior successful search/route prerequisite. ACK handoff only after confirmed close, same independently reverified target and exact current record; no automatic print/retry. Frozen print engine has no closure callback: after explicit paper confirmation preserve existing persistence but quarantine subsequent operations until full app restart; suppress path-change auto-reconnect. 42/42 new actual standalone Swift state-machine checks, 14/14 static source assertions; 44/44, 13/13 and 171/171 prior evidence retained, not rerun. Apple SDK, actual app integration/route/mode/RF remain HOLD. No build/Actions/TestFlight/traffic/WWT2/Codex/fees. See xprinter-runtime-ownership-34.md.


## PRINT-CLOSURE-AND-RUNTIME-35 — 2026-12-01
Owner approved minimally scoped print lifecycle from f03ed1ed5548fc65a684d72eecdcb03feebdd27d. Preserve approved layout, exact print bytes and TCP port. Original ios-clean file remains unchanged because push workflows match that directory; current target selects clean-discovery-app/PrinterTCPClient35.swift. Send and confirmed .cancelled callback distinct; generation check, one send, 15s operation and 5s close deadlines; uncertain close quarantined, normal confirmed close + paper decision releases ownership without process restart. Failed/abandoned closed trial aborts without profile save or reconnect. No live provision gates opened. Actual Swift Linux 33/33 lifecycle, 26/26 composition, 42/42 exact prior ownership rerun; 15 static source checks. 44/44, 13/13, 14/14 and 171/171 historical evidence preserved, not rerun. Native Network/SwiftUI branch, app and physical device not tested. No app build, Actions, TestFlight, network traffic, WWT2, Codex or fees. See xprinter-print-closure-and-runtime-35.md.


Task 35 final review: retain original NWConnection.cancel() rather than forceCancel() after send or cancellation; wait for .cancelled and preserve close-deadline quarantine. Actual Linux rerun 33/33 and 26/26 unchanged logs. No Apple SDK or real network test. Source Git blob 0f399bcdb2326467f8c8140e9935a43ce898ea85; SHA-256 b7cb792fb3a0cf2c2944b59c520589475922cff4affeef1a3ddea486eeac2c48.


## OFFLINE-INTEGRATION-CLOSURE-36 — 2026-12-01
Owner approved from c854edce194413f5c0e4636acb6a12e9ec02a19b. Frozen UI layout/labels and exact print payload. One bounded startup probe of only saved IP, unique verified current LAN context, 5-second opportunity from first active screen, no automatic retry or print; saved IP is candidate not identity. Explicit reprint only within existing 30-second confirmed lease and same epoch/context; no renewal by reprint. Real pending TCP work, not resolving label alone, controls button locks. 43/43 new actual Linux Swift integration with exact Machine/AdapterDriver/RuntimeOwnership34/PrintLifecycle35, synthetic callbacks and temp profile. Actual 343/343 regression assertions re-run across 171+44+42+59+27; ten output blobs identical to historical logs. Previous 13/13,14/14,15/15 static evidence preserved. App model/UI and Apple Network native callback source-only; target path/declaration checks are static, not Apple SDK build. Live UDP owner=nil, release=false, target/mode=nil. No actual network transmission, app build, Actions, TestFlight, WWT2, Codex or fees. See xprinter-offline-integration-closure-36.md.
