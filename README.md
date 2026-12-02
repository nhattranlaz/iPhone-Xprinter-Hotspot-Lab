# iPhone Xprinter Hotspot Lab

Current development target: `clean-discovery-project.yml` only. ESP-Touch V1 IPv4 provisioning with explicit SSID/password, no BSSID input or fabricated MAC. The empty-identity, full-SSID encoding is a device compatibility candidate. Default SDK multicast groups, no automatic protocol or destination fallback. Independent manual IP / network discovery and TCP 9100 printing, explicit paper confirmation, local profile and Keychain, visible diagnostic log.

Build 9 external provisioning / test print was successful, own provisioning failed. Current source is not yet device-accepted. Test print has a partial-cut command awaiting physical validation.

Obsolete projects, senders, tests and consumed workflows are removed from the working tree; historical source is reproducible from commit c6677318a0a91d812e8f3a30d5c3db583094d321 or exact earlier release pins. Historical documentation and logs are evidence only, not current instructions. No release workflow is enabled until separately authorized.

Offline current tests: `bash release-preflight/task50/replay.sh`. Apple SDK validation: `bash release-preflight/task45/apple-sdk-gate.sh` (macOS only). No iOS build or release is implied by offline PASS.
