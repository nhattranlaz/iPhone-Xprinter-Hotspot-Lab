# Hotspot connection — specification draft
Goal: one iPhone hosts Wi-Fi, XP-Q200 joins, app locates and verifies printer, prints through proven TCP path. User can enable Personal Hotspot and Maximize Compatibility manually; no supported programmatic toggle or retrieval of hosted password. Retain manual IP fallback.
Acceptance: dynamic IPv4/mask/broadcast without constants; handle multiple interfaces, none, denied permissions, changed subnet/IP; scan only intended local network, bounded and cancellable; no print during discovery; verify printer identity or user confirm. Provisioning separately proves packet vectors, entitlement, correct routing, on-air evidence if available and actual join even without ACK. Retest reconnect after hotspot toggle and printer restart; offline print on iPhone and printer; no password exposure. No WWT2 until Owner approval.

## Owner scope override — OFFICIAL-RESEARCH-03
New implementation from official current documentation/SDK only, no reuse of old connection/discovery code, no legacy app analysis. Freeze print engine. See ../../docs/research/2026-11-30-official-research-03.md. Discovery and provisioning separate: discovery first on prejoined printer, provisioning gated by exact firmware. BLE and SoftAP are candidates, not proven device capability. User enables hotspot manually; Wi-Fi Aware is alternate topology only. No new runtime code or release in research phase.

## OFFICIAL-DISCOVERY-DESIGN-04 — approved design task
See [discovery-design.md](discovery-design.md) and [discovery-test-vectors.json](discovery-test-vectors.json). New independent module, one authorized local context, bounded TCP unicast 9100, no data transmission or print during discovery, verified route required. Open port is candidate only. Stable device ID if officially supported, otherwise explicit session-scoped physical confirmation. Cache hint not permanent identity; no automatic reprint. Proposed limits and first-version IPv4 scope in design. Provisioning and native device proof remain HOLD. No runtime changes.

## Owner priority override — OFFICIAL-PROVISIONING-01 (2026-11-30)
P0 is joining the unconfigured XP-Q200 to the same iPhone's Personal Hotspot. Discovery after joining is secondary; release gate paused. Exact installed hardware/firmware and documented credential transfer transport required before implementation; see provisioning-research-01.md. Do not infer failure to join from no ACK, or identity from port 9100. User can enable Hotspot and, if necessary, Maximize Compatibility manually. No legacy connection code, no old app analysis, no assumed ESP protocol. Preserve working print and 105 fixture evidence.

## Self-test evidence — CAPABILITY-02
Actual 2.4 GHz network mode and manufacturer-linked QR verified; payload https://iot.espressif.cn/configWXDeviceWiFi.html. Owner observes no standalone AP. AirKiss/SmartConfig now leading hypothesis, exact mode and own-hotspot emission unproven. See provisioning-capability-02.md and provisioning-selftest-evidence.json. Keep provisioning P0 and discovery release paused. No speculative encoder, no legacy code.

## Owner correction — ESPTOUCH-HOST-03 (2026-11-30)
Owner confirms XP-Q200 only uses ESP-Touch; this supersedes the AirKiss hypothesis, not proof of V1/V2 or exact chipset. Active provisioning scope ESP-Touch only; no AirKiss/BLE/SoftAP/Wireless Link/old connection code. P0 same-phone hotspot host. Prove public interface, signed multicast entitlement and zero-client RF or actual join before claiming feasibility. See esptouch-host-03.md. Separate diagnostic, encoder, ACK and join gates. Discovery release remains paused, print and 105 checks frozen.

## HOST-TRANSPORT-04
Independent lab-esptouch/ dry-run Swift/C plan, optional disabled native bind-only source. No real packet API or integration. 26/26 isolated checks; 105/105 historical evidence preserved. Native inventory and entitlement verification still OPEN, no RF or join claim. See esptouch-host-transport-04.md.

## HOST-PREFLIGHT-05
New independent native inventory and bind-only candidate, disabled by default, Swift externally verified evidence gate. 36/36 isolated checks PASS, previous 105/105 and 26/26 unchanged. Apple SDK, actual permission, signed multicast entitlement, actual AP interface and RF remain unverified. No native traffic. See esptouch-host-preflight-05.md. Discovery release PAUSED.

## ENTITLEMENT-GATE-06
Exact existing App ID verified in source; actual Apple managed capability, distribution, provisioning profile and signed entitlement UNKNOWN. Historical successful upload not entitlement proof. Separate diagnostic target and no-datagram permission bootstrap designed, not built or executed. Real transmission HOLD. See esptouch-entitlement-gate-06.md and entitlement-evidence-06.json. Previous 105/105 + 26/26 + 36/36 unchanged.

## APPLE-CAPABILITY-07
Owner approved verification; BLOCKED awaiting new current Apple capability/distribution evidence for exact Xprinter App ID. No positive approval, current profile or signed entitlement proof. Do not infer denial. Real transmission HOLD. Resume only with new evidence; no repeated unchanged checks. See esptouch-apple-capability-07.md. All prior code and isolated test evidence unchanged.

## APPLE-CAPABILITY-07 RESUME — new evidence
Owner portal screenshot confirms Multicast Networking Assigned for the existing Xprinter Hotspot Lab App ID. This supersedes prior unknown account-assignment status, not distribution/profile/signature verification. No duplicate request; source-only diagnostic preparation may proceed with separate approval. Live transmission and signing/release gates HOLD pending evidence. See apple-capability-evidence-07.json.

## IMPLEMENT-08
Owner cancels separate diagnostic app. Preserve historical LAB3 and TestFlight build 4 evidence and Multicast Assigned. New IPv4 ESP-Touch V1 and V2 clear-mode encoder, driver, native-gated broadcast adapter and source-level Preflight/Discovery bridge delivered; 64/64 isolated assertions PASS, full app wiring and actual Apple SDK/device NOT_RUN. Unknown BSSID blocks encoding; no live traffic. See esptouch-implement-08.md. Prior 105/105,26/26,36/36 unchanged. Fold entitlement into signing gate, not repeated research.

## AUTO-CONNECT-09
V2 official API permits omitted SSID with real BSSID; V1 still depends on SSID; do not assume both absent. Secretary-facing discovery-first UI, no technical credential fields before verified identity/version. New pure policy and gated flow source, 43 new checks PASS and 38 original encoder checks rerun PASS. Actual own AP BSSID/version and runtime provisioning HOLD; existing print frozen. No additional Apple entitlement request. See esptouch-auto-connect-09.md.

## AP-IDENTITY-10
Apple documents random MAC addresses for Personal Hotspot interfaces on startup. No public own-host BSSID API verified, no stable cache or derived MAC. Official receiver bssid_set is station association policy, not sender omission proof; V2 header uses BSSID CRC8 and official sender requires BSSID. Both-omitted firmware mode UNKNOWN. Keep discovery-first; initial password-only provisioning BLOCKED pending new exact-device evidence. See esptouch-ap-identity-10.md. No runtime changes, no new tests.

## REFERENCE-REUSE-11
Owner reports older TestFlight XP-Q200 joined with SSID omitted in correct command structure; exact BSSID/version/topology not independently captured. Source-first selection: pinned abobija/esp-smartconfig-dart MIT provides existing empty-SSID-capable API and zero-BSSID default, community V2 join with real SSID and zero BSSID (ACK missing); not both-omitted same-host proof. 19 public repos screened. Do not invent protocol, use selected reference under explicit experimental gate and strict defaults, no wholesale logging/transport reuse. See esptouch-reference-reuse-11.md. Live provisioning still HOLD.

## REFERENCE-INTEGRATE-12
Pinned MIT source-derived V2 omission experiment only, empty SSID and default zero BSSID CRC, synthetic ASCII data. 33 new assertions PASS with complete existing Preflight/Discovery/TouchDriver/AutoConnectFlow code; 81 prior assertions rerun PASS. No actual receiver proof, production target or strict default changed. Test-only files excluded from app. See esptouch-reference-integrate-12.md; next existing-app source integration only after approval.

## APP-EXPERIMENT-13
Existing app source links explicit locked V2 password-only experiment, MIT-derived ASCII mode, shared native and Discovery gates, no automatic retry/print. 35 isolated checks PASS; actual app SDK/signing/device not tested. Release path currently targets wrong legacy project; adapt under approval, not dispatch. See esptouch-app-experiment-13.md.

## RELEASE-PREFLIGHT-14
Native UDP error/close classification and bounded pre-send V2 port selection, 26 new offline checks PASS and 35 rerun. Inactive manual package draft targets correct existing app; profile/signature/ASC evidence validator prepared. Actual ASC build and artifact quota unknown, real app signing and permission gate unknown; zero-client bootstrap requires explicit scoped OS-enforced permission policy. Native send locked. See esptouch-release-preflight-14.md.

## RELEASE-CLOSURE-15
Owner-approved scoped first-join OS policy does not require a responding TCP peer, preserves UNKNOWN and blocks DENIED; native inventory and exclusive route/closure checks, strict default locked. 32 new isolated checks PASS, 60 prior rerun PASS. Correct-target inactive same-job package/verify/upload draft eliminates artifact retention; exact ASC build inventory and actual profile/signature/Apple SDK/device still unverified. See esptouch-release-closure-15.md. No actual release.

## TESTFLIGHT-16 checkpoint
Owner conditional one-run approval received. Public standard runner eligibility confirmed; exact current draft remains inactive. Live ASC build inventory and pending deliveries unavailable, build 5 unverified, no new workflow dispatch action. STOP before activation or build; retain all prior evidence. See esptouch-testflight-16.md. Resume same task with new evidence, no new research cycle.

## TESTFLIGHT-16 resume
Owner reported current 2.0 build 4. Candidate 5 conditional on confirmed complete inventory and no concurrent/pending delivery. Manual-only workflow installed, existing runtime source unchanged; actual dispatch/signing/upload pending. No automatic triggers, artifact storage or retry. See esptouch-testflight-16.md.

## TESTFLIGHT-16 one-confirmation UX
Manual workflow prefilled fixed build 5 and pinned approved source f1607f1af35095388842724b325b1c5b4c1845c4; one combined confirmation, public branch and first-attempt gates. Known current highest 4 is Owner report, not independently verified ASC data. No automatic dispatch or retry. Signing and IPA verification unchanged.

## TESTFLIGHT-16 actual run
Run 46451030749 halted before archive because supplied distribution provisioning profile did not contain true multicast entitlement. Certificate identity and project generation passed. No IPA or upload. Keep entitlement checks; correct existing profile under separate approval. No automatic retry.

## MULTICAST-PROFILE-FIX-17
Actual profile validation failure reconfirmed. Existing capability Assigned historically; App Store distribution unknown. Regenerate existing distribution profile and verify true multicast and same certificate before changing only profile secret. Local helper prepared; no real profile or secret update verified. No retry/build.

## PROFILE-FIX-17 actual regenerated profile
Team approval confirmed by Owner screenshots. Actual new profile inspected locally: correct app and certificate, multicast absent. No secret update. Check enabled capability on App ID and eligible distribution before regeneration.

## PROFILE-FIX-17 second download
Owner enabled Multicast; second supplied file exactly matches prior pre-activation profile. Generate distinctly named replacement with same App ID and certificate; verify entitlement before secret update. No build or retry.

## PROFILE-FIX-17 verified fresh profile
Actual regenerated profile contains true multicast, correct existing app/distribution and prior certificate. Profile gate PASS; existing GitHub secret still pending replacement. No code, workflow or build change. Signed app verification remains pending next approved release.

## TESTFLIGHT-18 checkpoint (2026-12-01)
Owner confirmed replacement of existing provisioning secret and approved one new conditional release. Public repository and standard macos-26 runner verified; no retained artifact/cache in existing manual workflow. Candidate build 5, pinned app source f1607f1af35095388842724b325b1c5b4c1845c4. Live ASC inventory and secret content cannot be read via connector; Owner must verify build 5 unused/no pending delivery before one manual dispatch. Existing signing and exported IPA gates retained. No source/build/upload executed by this checkpoint. See esptouch-testflight-18.md.

## TESTFLIGHT-18 actual result — 2026-12-01
Run 46562353301/job 142352748910, dispatch HEAD 7998a828317714fce71bfacbf5c1a1a079ae4313, pinned app f1607f1af35095388842724b325b1c5b4c1845c4, build 5. Updated profile decoded 12353 bytes, signing preflight PASS and Xcode packaging entitlement multicast=1. Archive FAIL: module-local enum State conflicts with five SwiftUI @State properties; downstream projected bindings and type-check diagnostic. Export, IPA verification and Apple upload skipped. Actual signed IPA/device join not verified. Separate source fix approval required; no retry.

## SWIFTUI-STATE-COMPILE-FIX-19 — candidate source correction
Five @SwiftUI.State property wrappers explicitly qualified in CleanDiscoveryApp.swift. Picker option closure uses explicit Record parameter, local string and Optional<Record>.some tag to reduce inference ambiguity at original line 179, same displayed text and selection. All 13 Swift target files and eight C/header files plus bridging header inspected for target-wide declaration/State collision; no other unqualified @State found. Swift 6.2.1 Linux red/green isolated mock module reproduces five wrapper errors then typechecks all five projected values after qualification; actual ESP-Touch ProtocolTests 38/38 PASS with exact Git blob matched inputs. Actual Apple SDK target typecheck/archive, IPA and hardware remain NOT_RUN. Frozen print, ESP-Touch, profile and workflow unchanged. See swiftui-state-compile-fix-19.md.

## TESTFLIGHT-20 release preparation — 2026-12-01
Existing manual workflow APPROVED_SHA repinned to corrected candidate 578fb96251041fb4ed9f57822f4b8b05a513a103. All other workflow bytes unchanged. Public standard macos-26 runner free per current official GitHub docs. Previous two failed runs did not reach upload; candidate build 5 remains conditional on fresh ASC inventory and no pending delivery. Owner approved one new run; connector lacks dispatch and live ASC inventory. No build/IPA/upload yet. See esptouch-testflight-20.md.

## TESTFLIGHT-20 actual result
Run 46565328384/job 142362721628: release preflight 19 tests OK; profile/signing preflight success, Xcode 26.6 Archive and Export IPA success. Export inspection failed because PlistBuddy root :CFBundleIconName absent. Apple documents nested CFBundleIcons/CFBundlePrimaryIcon/CFBundleIconName; actool selected AppIcon and emplaced AppIcon60x60@2x.png. Actual exported plist not retained, nested value/compiled renditions not independently verified. Upload skipped. See esptouch-testflight-20.md. No application edits or retry.

## IPA-ICON-VALIDATOR-FIX-21
Corrected root-only lookup to structured plist validation and independent grep dimensions to structured JSON matching same AppIcon Icon Image rendition, with all three required square sizes. Python 3.13.5 actual 21/21 new fixture tests PASS; prior 19/19 Xcode runner preflight, Archive and Export PASS retained. Workflow calls new validator and test suite, adds strict shell mode to IPA inspection; all other original workflow text unchanged including signing, digest and upload. No actual exported IPA available from prior run; real Xcode 26.6 CAR shape and signed gates remain unverified. Existing source pin needs update under next release approval. See ipa-icon-validator-fix-21.md.

## TESTFLIGHT-22 preparation — 2026-12-01
Existing manual release workflow APPROVED_SHA repinned to 60e12ae1a43a132ecbf9a1e2db85b28d6b2b5d23, all other bytes unchanged. Includes 19 existing and 21 new preflight test methods, structured icon validation, original signature/Multicast/provenance/SHA-256 gates. Public standard macos-26 confirmed free under current GitHub docs. Prior three runs failed before upload. Build 5 remains conditional on live ASC inventory/no pending delivery; connector cannot independently verify or dispatch. Owner approval for one new attempt unused. See esptouch-testflight-22.md.

## TESTFLIGHT-22 result and device feedback
Run 46567003032/job 142368385965 success; 40 tests, Archive/Export, primary icon and 120/180/1024 renditions, signed IPA preflight and same-job SHA-256 PASS, upload succeeded with one warning. Owner reports installed app. Actual ASC status not independently queried. Physical provisioning not accepted: Owner reports password disappears after button, no observable progress. Source clears password before start, and messages appear in section 4 rather than provisioning section. PasswordExperiment deliberately encodes zero-length SSID and omitted BSSID, not actual hotspot identity. Need explicit SSID field, local visible status, simple UI and verified protocol encoding/host route. Cause of actual runtime failure not determined. See TESTFLIGHT-22 report.

## REQUIREMENTS-23A technical audit
Requirements matrix and build 5 source failure tree recorded in hotspot-requirements-23a.md. Exact XP-Q200 firmware/version/security, current AP identity, real zero-client RF emission, local permission and device join remain HOLD. User-approved explicit SSID/password and independent LAN discovery UX preserved but not implemented. Do not mistake public API socket support or 40/40 release PASS for actual hardware. Next read-only device evidence task 23B; no new code.

## DEVICE-EVIDENCE-23B collection started
Owner-approved read-only checklist in hotspot-device-evidence-23b.md. Current build 5 interface diagnostics and actual device settings requested first; existing firmware paper/label and optional owned-network observation later. Existing build diagnostics are NWPath/record hints, not full native route or RF evidence. No gate promoted until actual evidence arrives. Implementation HOLD.

## DEVICE-EVIDENCE-23B first observation
Owner reports iPhone settings OK; actual build 5 screenshot shows empty interface diagnostics and no verified local interface; section 4 network verification failure reported. G06 fails UI-level verification; actual native inventory, error code, root cause and zero-client RF remain unknown. No code changes. Compare existing network states read-only if available and collect firmware evidence before provisioning implementation.

## ESPTOUCH-SIMPLIFY-24 design correction
Exact pinned upstream iOS V1/V2 sender inspected. Prior Discovery, printer IP, connected peer, /24–/30 restriction and duplicate bind-only gate not protocol prerequisites. Simplified independent SSID/password provisioning design and LAN discovery, minimal actual transport and iOS permission checks retained. Upstream SDK still derives local sender IP and requires BSSID in V2 contract; exact Q200 mode/identity/host RF unresolved. No runtime change or new test. See esptouch-simplify-24.md.

## ESPTOUCH-MINIMAL-DESIGN-25
Focused reference source audit: limited broadcast transport avoids prior Discovery/subnet scan but needs actual appropriate local route; Apple DTS recommends IP_BOUND_IF. BSSID omission third-party evidence scoped to ESP32 V2 encrypted case, not Q200. Separate ProvisionSession design and acceptance fixtures specified; no runtime changes. Exact receiver and hosted AP RF remain HOLD. See esptouch-minimal-design-25.md.

## TARGETED-VALIDATION-26
Owner no-real-BSSID requirement accepted within actual device observation scope, no packet capture. Source-model comparison of official V2 ASCII padded vs Dart unaligned path found 5/7 differing sequences with equal counts; 5 comparison assertions PASS. Official framing preferred, exact receiver mode and zero-client transport HOLD. No app implementation. See esptouch-targeted-validation-26.md.

## WIRE-CANDIDATE-27
Independent Swift encoder and ACK/timing policy under lab-esptouch/wire-27, outside iOS target. Actual 70/70 checks on Linux, seven task-26 full ASCII vectors, six extended UTF8/boundary fixtures and V1/V2 known vectors, CRC/padding/ports/ACK. V2 zero BSSID representation explicitly experimental; V1 omission rejected, AES not implemented. Actual Q200 receiver version/security and zero-client Hotspot transport HOLD. See esptouch-wire-candidate-27.md.

## HOST-TRANSPORT-28
Standalone HostSession and candidate DarwinHostUDP under lab-esptouch/host-28; not in app target. Reuses WireEncoder, limited broadcast, explicit current route, one active session, protocol timing, bounded ACK drain, errno handling and cancellation. Actual Linux 70/70 wire rerun and 42/42 mock transport checks PASS. Darwin branch not compiled for iOS or executed; target hosted interface identification remains external and unverified. No actual packets or join evidence. See esptouch-host-transport-28.md.

## HOST-ROUTE-CLOSURE-29
Standalone HostRouteOwner and DarwinHostInventory in lab-esptouch/host-29. 150/150 actual offline assertions (70 wire + 42 session + 38 new), prior logs byte-identical. Raw IPv4 inventory, exact externally verified target matching and explicit failure states; no Discovery dependency or guessed route. Serialized lifecycle/pulse logic tested with injected clock/ticker and in-memory UDP, not physical timer or iOS SDK. Automatic hosted AP identification HOLD; needs device inventory evidence. No app target/source changes. See esptouch-host-route-closure-29.md.

## HOTSPOT-ROUTE-EVIDENCE-30
Existing screen includes collapsed manual-read native diagnostics next to old interface view. Shows getifaddrs errno or success with total/IPv4/IP-mask counts; all rows including missing address/mask and non-IPv4 family presence, interface name/index, flags, IPv4, mask, raw Darwin sockaddr lengths and mask family. No MAC or IPv6 addresses, credentials, network send, route selection, storage or automatic refresh. Exact two new app target source files, test sources excluded. 150/150 regressions and 21/21 diagnostics PASS on Linux; Apple SDK and actual device evidence HOLD. See xprinter-hotspot-route-evidence-30.md.

## ROUTE-EVIDENCE-RELEASE-31
Manual workflow pins exact task-30 source and build 6, historical builds 4 and 5. Diagnostic-only release mode owner-route-diagnostic; previous credential-sender compile flags removed, no new transmission. Signed IPA provenance checks preserved, plus four standalone regression suites gated on 171/171; 40 release-preflight test methods retained. Static checks passed, actual build/signing/upload and ASC availability HOLD. See xprinter-hotspot-route-evidence-release-31.md.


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


## APP-RUNTIME-CLOSURE-37 — 2026-12-01
Owner approved exact baseline d2f554704c89e63eec3c9f52924801b3cbe84227. 38/38 actual Swift Linux assertions on exact extracted LabScreenModel, import Foundation only; stub observable wrapper, AppleDiscovery and printer adapter use actual Machine/AdapterDriver/PrintLifecycle35. 15/15 additional assertions on temporary test-only model copy replacing exactly four locked host evidence expressions with synthetic fixtures; real HostRouteOwner/HostSession/WireEncoder and in-memory UDP, no real sender. 53/53 new PASS, prior 386/386 log blobs verified from existing local evidence, not rerun in this task. All production code, UI, print, project target and locks unchanged. No SwiftUI/Combine observation, Apple SDK, native network callback or device acceptance. No build of app, Actions, TestFlight, traffic, interface inference, WWT2, Codex or fees. See xprinter-app-runtime-closure-37.md.


## DEVICE-EVIDENCE-CLOSURE-38 — 2026-12-01
Owner-approved evidence audit only from 8553658a2d4ceb0790150a6afd3493288ee5d185. Read actual Build 6 runner logs: run 46606709825/job 142501241336, source e00921c8cbadc94c48f774b68a00ad279d08f9a2, 40 preflight and 171 standalone PASS, signed IPA digest 81ca281eae1d97c7e177d450cc3a0bdf3e530bfbafb2b10e10886b195a20d571, upload success no errors, delivery 4a3d7b6a-02c4-4b73-9a13-355404d922ee. Prior release approval consumed. Actual native Hotspot OFF/ON snapshots absent; UI noLocalContext not native errno. Exact XP-Q200 mode/security and route/RF unverified, Build 7 HOLD. Preserve owner ESP-Touch-only and no-BSSID-input UX, no repeated research. Resume same task with read-only snapshots from existing Build 6. No source, workflow, release, test run, live send, fees or WWT2 changes; 439 historical assertions preserved. See xprinter-device-evidence-closure-38.md.


Task 38 continuation: actual one Build 6 native sample received (getifaddrs OK, 56 rows, 4 IPv4, 0 parsed IP/mask pairs). Enumeration PASS; parsing/route HOLD. Individual IPv4 rows, actual Hotspot switch/client count and opposite-state snapshot missing. Exact source gates reviewed; compact/missing/mismatched mask or address are hypotheses only. Preserve all 439 evidence and source. See task 38 report; no new build/traffic.


Task 38 continuation (20:53 screenshots, 2026-12-01): four IPv4 rows with address length 16, AF_INET mask family 2, mask lengths 8/5/8/8, masks displayed blank. bridge100 #32 has 172.20.10.1 and UP/RUNNING/BROADCAST/MULTICAST. Confirmed full-length mask rejection in Build 6; equivalent checks in Darwin host inventory/UDP and C preflight/transport. Apple XNU in_socktrim supports shortened mask representation. Actual mask bytes/prefix and independently verified hotspot ownership, client count and RF still unknown. No hardcoded route or mask. Preserve all 439 recorded assertions; no new tests or source changes. Proposed XPRINTER-DARWIN-NETMASK-FIX-39, separately approved bounded decoding fix, safe byte reads and offline regression. No release or traffic.


## DARWIN-NETMASK-FIX-39 — 2026-12-01
Owner approved baseline d224af844127193fd13dde950588d1bc038e6b95, fix all six confirmed length-rejection sites. Shared header-only XPLDarwinIPv4 decoder and Swift module map; strict ordinary address 16 bytes, AF_INET masks 5–16 bytes, bounded read of address field, zero-extension only omitted trailing mask bytes, contiguous nonzero masks, no guessed prefix/interface. Apple ABI static assertions; ordinary socket endpoint guards and existing point-to-point/loopback/cellular exclusions unchanged. NativeRouteDiagnostic, AppleDiscovery, DarwinHostInventory, DarwinHostUDP, Preflight.c and HostTransport.c use shared reader. Only target module search path added, no live adapter or flags enabled. C ASan/UBSan 22/22, Swift C module 7/7, exact Linux diagnostic regression 21/21 (old log matches); 12 static checks. 439 historical assertions preserved, of which 21 rerun; 29 new assertions = 468 recorded distinct. Apple SDK/device wrapper and real route/firmware unverified. No full iOS build, workflow change, Actions, TestFlight, credential/UDP send, WWT2, Codex or fees. See xprinter-darwin-netmask-fix-39.md.


## BUILD7-READINESS-40 — 2026-12-01
Owner approved readiness-only at 4dcdcbd0cdad86b135cf0a5d3364b9bbbff341bd. Actual 50/50 core regression re-execution (22 C ASan/UBSan + 7 Swift C import + 21 diagnostic, exact prior logs) and 40/40 existing release-preflight Python tests (synthetic profiles/icons), total 90/90; all 468 prior core evidence retained, remaining 418 not rerun due direct Git DNS restriction. 31 target entries present, 21 Swift entries, module include/header/map present; 20 static audit conditions including recognized old workflow blockers, not release acceptance. Existing code/UI/print/locks/workflow unchanged. Historical Build 6 signed Multicast PASS; current signing/ASC candidate inventory/Apple SDK still HOLD. Public standard macos-26 runner policy free per GitHub documentation, not account-wide cost guarantee. Future approved release must use exact pinned current source, fresh complete ASC build inventory including historical 6, add netmask -I in standalone macOS regression, retain disabled sender flags and same-job SHA gates. No build, dispatch, upload, actual transmission, WWT2, Codex or fees. See xprinter-build7-readiness-40.md.


## BUILD7-DIAGNOSTIC-RELEASE-41 — 2026-12-01
Owner conditionally approved one diagnostic-only release from 80639eb27be0d909777460dd072be813904484ed; no transmission or retry. Offline 90/90 rerun (50 core + 40 preflight), exact three historical core logs, exact Python raw log ac357e6c5fb88a9644d11ba90d51d04cbdad57af. All 468 prior core evidence preserved, remaining 418 not locally rerun (Git DNS unavailable). Staged source commit 3b5116fd68cc148bf4aa6d9a5cbdcd1ecdcfaded contains only new regression script/log, no app change. Existing manual workflow updated: required fresh Owner-attested ASC inventory, build candidate 7, public clean-connection only, run_number 6/run_attempt 1 (last known workflow number 5), Ubuntu 24.04 full 468 gate before macOS-26 171 regression, 40 release validator, iPhoneOS typecheck, signing, archive/export and same-job SHA checks. Locked sender flags remain empty. No automatic dispatch or retry, no artifacts/cache. Standard public runner policy free; account-wide billing, current signing, live ASC unused build/pending delivery, full runner execution and IPA SHA remain unverified. Manual dispatch unavailable via connector; Owner must verify ASC inventory and no additional fees before single click. No new Actions, app build/upload or traffic in preparation. See xprinter-build7-diagnostic-release-41.md.

## ESPTOUCH-LIVE-TRANSMISSION-42 — 2026-12-01
Owner approved exact baseline 6b833bf460254ace4ad3d19798d50c0954430e5e; Build 7 Owner reports installed, UI temporarily accepted, connection FAIL. Runtime screenshots show 56 getifaddrs rows, four complete IPv4/mask pairs, one observed bridge candidate index 32, 172.20.10.1/28, UP/RUNNING/BROADCAST/MULTICAST; Discovery unknown/unbound. Cellular IPs omitted. No fixed interface/index/subnet in code. Supersede diagnostic-only gates for user-triggered source candidate: dynamically select a unique eligible private IPv4 broadcast route; real AP ownership/RF remains unverified. Explicit tap starts V2 zero-BSSID candidate, not V1 (V1 requires real BSSID; no fabrication or UI input). Native UDP inventory and sender added to current target, legacy sender flags unchanged. On ACK or sent timeout with confirmed UDP closure, run current-route TCP discovery (ACK IP when valid, otherwise bounded existing scan); new BSD probe binds interface/source and sends no print bytes. Ambiguous candidate networks and multiple TCP candidates fail closed, no IP selection shown. Existing paper confirmation, printer bytes, profile storage and one-shot saved-IP startup probe retained; saved IP is not stable identity, no automatic re-provisioning or print. UI only SSID/password/connect/status/test print, paper confirmation conditional. No persistent password or credential logs. Build 8, SDK/runtime, RF/receiver compatibility, full regressions, stable automatic reconnect and physical print remain HOLD. 468 historical core assertions preserved, not rerun. 16/16 pure route selector tests actually executed with copied minimal route/inventory definitions on Linux, no socket. Exact selector Git blob 41c5e98a38a60fd04eac9eae8e5f3a626289b823, SHA256 56dd4978634a5d5aad581ea59ee0a7c3f92157185dce143d1b91377b0ac9f26f. No app build, Actions, release, credential transmission from development, Codex, WWT2 or added fee. Direct Git DNS unavailable; integration source candidate only, no Apple typecheck. See xprinter-esptouch-live-transmission-42.md.

Task 42 candidate additionally stores the submitted SSID only after successful paper confirmation, restores it in the form on next launch; no password persistence. Saved-IP automatic startup probe is retained, not stable device identity or automatic credential retransmission. SwiftUI.State explicitly qualified to avoid collision with Discovery.State.

Task 42 final source review: peer endpoint check added to native TCP success; saved-IP bounded startup probe rearmed on each genuine foreground entry (not repeated timer retry, not identity or auto-print). Exact RuntimeOwnership34.swift Git blob e2f6b31d6f50997c28eec91b5f71d65887965f4b independently matched local SHA256 7908222b0065576bffc55d2f1cac63a3bd0615f9fc542180fc2fe804638680c4; 13/13 new ownership assertions executed, including timeout handoff, close, cancellation and route drift. Total 29/29 actual isolated checks; 468 historical retained, not rerun. Native TCP and foreground rearm integration still untested. Reproduction fixtures and logs under release-preflight/task42. No app build or workflow dispatch.
