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
