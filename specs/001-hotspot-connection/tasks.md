# Ordered tasks — 2026-11-30
- [x] RECOVERY-01: restore historical checkpoint, inventory, inspect key code and all workflows, read build/upload logs, public references, record scope and gaps.
- [ ] RECOVERY-02 (NEXT PROPOSAL): finish targeted remaining source audit and vendor provenance/licenses, compare preflight commit with current ios-clean, recover original printer skill and Android Run 11 evidence if available; if absent record blocker and draft replacement skill clearly labeled; verify official Specify installation approach without executing builds or Actions. Confirm safe future source commit strategy before any runtime edits. No new build, Actions, Codex, fees, WWT2 changes. Commit documentation and verify HEAD. Owner approval required.
- [ ] NETWORK-03: implement pure network resolver and test /24, /28, other masks, none/multiple interfaces, malformed mask, safe sockaddr handling; no hardcoded names or addresses. Separate authorization for runtime code.
- [ ] DISCOVERY-04: bounded unicast 9100 candidate scan, cancellation, timeout, explicit device confirmation/verified status response, cached IP then refresh, preserve manual input and current print bytes. No automatic bill print.
- [ ] DISCOVERY-DEVICE-05: separately authorized one TestFlight build (check quota, signing, unused build and path-trigger controls), verify actual hotspot and LAN on iPhone/printer, permission denied and IP changes. No provisioning changes.
- [ ] PROVISIONING-06: V1 reference parity (guide/datum length, CRC, BSSID empty handling, IP, routing, broadcast detection, ACK); compare official Wireless Link as STA-client positive control; obtain signed entitlement and exact firmware evidence; never send guessed credentials or log them. Independent join verifier; V2 only if firmware evidence.
- [ ] PROVISIONING-DEVICE-07: physical one-phone join and reconnect; no ACK != failure; capture safe evidence and repeat cold start. Separate release approval.
- [ ] MODULE-08: package reusable code and skill with proven contracts, license notices and tests; integrate into WWT2 only by separate Owner decision.

## Superseding Owner direction (2026-11-30)
Prior RECOVERY-02 / CONNECTION-02 proposals superseded, not executed. Do not revisit legacy app or old connection code.
- [x] OFFICIAL-RESEARCH-03: verified official references, architecture and capability matrix; SDK archive 403 and actual Apple skills export blocked; Espressif official skills repo empty. No device or code execution. Report linked above.
- [ ] OFFICIAL-DISCOVERY-DESIGN-04 (NEXT, Owner approval): detailed clean-room network context/discovery design using Apple current API docs; independent discovery on known joined printer; exact local subnet, bounded TCP probes, identity/confirmation, cached IP/reconnect, permission, route ambiguity, manual fallback; official Xprinter SDK/firmware evidence only if new access available. Prepare deterministic test vectors and safe commit plan. Documentation only, no runtime code, no build, Actions, Codex, WWT2, fees. Provisioning remains HOLD until exact firmware protocol.
- [ ] OFFICIAL-DISCOVERY-IMPLEMENT-05: separately approved new resolver/discovery implementation and isolated tests; no old code reuse, no print engine edits.
- [ ] OFFICIAL-DISCOVERY-DEVICE-06: separately approved release/device gate.
- [ ] OFFICIAL-PROVISIONING-07: only supported manufacturer protocol after capability evidence; no legacy app analysis.
- [ ] OFFICIAL-MODULE-08: verified modules and separate WWT2 integration approval.
