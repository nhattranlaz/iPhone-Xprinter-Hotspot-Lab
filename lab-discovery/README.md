# Independent printer discovery logic — IMPLEMENT-05
This is a Foundation-only Swift 6 core, not an iOS app or a network scanner executable. It implements pure local IPv4 scope resolution, actor-serialized discovery policy, probe/cancel request contracts, verification lease, atomic local profile storage and event-driven reconnect transitions. No old connection source reused. No network traffic, application payload or print sent by this module. The eventual trusted adapter must supply actual interface records, route evidence, consent, monotonic time, socket lifecycle (complete only after close; closed acknowledgment for cancellation), and manufacturer proof or explicit physical paper confirmation. No automatic Bonjour browse or undocumented printer commands.
Run isolated tests (not app build):
```sh
cd lab-discovery
swiftc -swift-version 6 Sources/Discovery.swift Tests/main.swift -o /tmp/xprinter-discovery-test
/tmp/xprinter-discovery-test
```
Expected 42/42 numbered design checks plus 14/14 extras, 56 total. See evidence/swift-linux.log. Platform and physical gates remain OPEN.

## ADAPTER-06
New AdapterDriver and AppleDiscovery (iOS conditional source) with C functional-type shim in Platform/. Connect the header through the new target's bridging header, link the C source, and supply an app-private ProfileStore URL at later integration. Use foreground lifecycle and explicit search consent; no print or provisioning code here. Linux: `swiftc -swift-version 6 Sources/Discovery.swift Sources/AdapterDriver.swift Sources/AppleDiscovery.swift AdapterTests/main.swift -o /tmp/xpl-adapter && /tmp/xpl-adapter`. Results 27/27 plus original 56/56. Apple target parse only, SDK compile and device NOT_RUN. See Spec Kit report.

## INTEGRATE-07
Independent target: ../clean-discovery-project.yml, entry point ../clean-discovery-app/CleanDiscoveryApp.swift. Reuses frozen ios-clean/PrinterTCPClient.swift and assets only. iOS 16 minimum; build number 1 is placeholder, not release authorization. New app supports local consent and interface diagnostics, automatic/manual IP probing, explicit test print after probe closure, paper confirmation and saved hint. No automatic print or Wi-Fi provisioning.
Integration contract test (isolated Swift executable, not app build):
```sh
swiftc -parse-as-library -swift-version 6 Sources/Discovery.swift Sources/AdapterDriver.swift AppTests/main.swift -o /tmp/xpl-integration && /tmp/xpl-integration
```
22/22 plus 56/56 + 27/27 regression. Actual Apple SDK compile / real device NOT_RUN. See Spec Kit discovery-integrate-07.md.
