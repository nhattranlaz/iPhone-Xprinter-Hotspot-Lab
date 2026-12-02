# XPRINTER-DUAL-CONNECTION-LOG-44 — Approved UI and functional contract

Date: 2026-12-02 ICT
Baseline: f6e18e5a041368af9f1ed2c03014954433c035da
Owner: approves the complete mockup and additionally requires the last successful printer IP saved and prefilled in section 2.
Scope: documentation approval only; implementation task 44 pending.

## 1. Frozen UI contract
One vertically scrollable iOS screen, dark mockup approved, native system font, clear rounded cards and filled buttons. No separate advanced settings or mandatory interface picker.
```text
                  Xprinter Hotspot Lab
                       [printer]
                 Chưa kết nối máy in

1. CẤP WI-FI CHO MÁY IN
  Tên Wi-Fi (SSID)
  [ editable SSID ]
  Mật khẩu Wi-Fi
  [ masked password                    eye ]
  [ blue: Cấp Wi-Fi và kết nối ]

2. KẾT NỐI MÁY IN ĐÃ CÓ WI-FI
  Địa chỉ IP máy in
  [ last successful IP, editable; or placeholder ]
  [ blue: Kết nối lại máy in ]
  [ green: Tìm máy in trong mạng Wi-Fi ]
  Không nhớ IP? Nhấn tìm máy in để tự động dò lại.

  [ In thử ] (disabled until eligible)

3. NHẬT KÝ HOẠT ĐỘNG
  Nhật ký kết nối                  expand/collapse
  [ timestamp + actual status / result / error ]
  [ Sao chép log ]
```
Colors from approved mockup: black background #000000, cards #1c1c1e, blue action #007aff, green search #248a3d, muted disabled #71717a, actual success #34c759, actual error #ff453a. Colors are not the sole status indicator. Labels and order are fixed; adapt to safe area, keyboard, large text and screen width without changing the workflow. Sample SSID/password/IP/log values from mockup are illustrative only, not defaults or test evidence. No hardcoded interface, IP or credentials. If more than one candidate, display a simple selection list within section 2; never pick an arbitrary printer. Paper confirmation appears only when appropriate; preserve existing print bytes and engine.

## 2. Functional contract
A — Cấp Wi-Fi và kết nối: explicit tap validates SSID/password, automatically identifies and binds a valid route and emits the approved ESP-Touch candidate; no BSSID input or invented V1 identity. Follow actual send/response/timeout with safe discovery when allowed; do not label sender success as printer join. Preserve entered password after action, success or failure while editing; masked by default and reveal toggle. Proposed durable password storage is Keychain only, subject to implementation approval; do not persist plaintext or log credentials. Do not auto-transmit credentials on launch/foreground.
B — Kết nối lại máy in: uses edited IP if present, otherwise last successfully confirmed IP restored in section 2. Explicitly validate local route and target; attempt TCP printer connection using the existing port/engine constraints. No ESP-Touch and no SSID/password requirement. Missing IP prompts user to use network search. Failed manual probe does not replace saved good IP.
C — Tìm máy in trong mạng Wi-Fi: explicit bounded local discovery, independent of provisioning or remembered IP; dynamically compute scope, reject unsafe/ambiguous routes and avoid unbounded/nonlocal scanning. One candidate fills editable IP; multiple candidates require user selection; zero candidates show actual failure and preserve last confirmed profile. No ESP-Touch. TCP 9100 candidate is not proof of device identity.
D — Save/restore: keep last successfully confirmed IP in the existing durable profile, prefill section 2 on launch/return; latest confirmed IP replaces prior only after existing printer confirmation criterion (explicit successful test print/paper confirmation where identity not independently verified). Draft/failed/ambiguous candidates never overwrite saved good IP. Show live connection status separately from cached IP; cached address is not current connection proof. Existing safe automatic saved-IP probe may remain independent of credential transmission; no automatic print. IP can change via DHCP, so network search remains available.

## 3. Log contract
Visible live log, expandable/collapsible, copy button. Capture real stage events in order: tap and validation (no credential values); route selection and interface index/name, IPv4/subnet when relevant; actual observed permission/unknown; socket creation/bind results; protocol version, send counters accepted/failed and sanitized errno/stage; elapsed time; actual ACK or timeout; discovery start/scope/progress/candidate count; target TCP result; print confirmation/profile save result; terminal status. Log unknown or not attempted honestly. Throttle repeated per-packet entries, retain bounded recent history, no raw packet payload, encoded password or credentials, no secrets, no unrelated cellular details, no external telemetry. Copy only sanitized log. Log display must not block network work or hide terminal error. Include phase-specific human-readable failure and diagnostic code where available. No fake PASS, no RF claim from sendto success alone.

## 4. Acceptance matrix (not executed)
| ID | Expected result |
|---|---|
| UI01 | Layout, order, Vietnamese labels, filled blue/green buttons, password reveal, IP field and log match approved mockup; no advanced interface selector. |
| UI02 | Readable at 320/375/390/430 CSS-equivalent points, keyboard/scroll and accessibility work. |
| P01 | Valid explicit provisioning begins independently; invalid fields/route/permission failures recorded accurately. |
| P02 | Password remains masked and retained after tap and failure; no password/encoded payload in log or plaintext store. |
| R01 | With confirmed IP saved, launch and return restore it; reconnect uses it without provisioning. |
| R02 | Manual valid local IP overrides draft target; bad/failed attempt preserves saved IP. |
| R03 | Missing IP gives understandable instruction; search works without any credential. |
| D01 | Unique discovered candidate fills IP; multiple candidates require choice; zero results preserve profile. |
| D02 | Both reconnect and search do not instantiate/start ESP-Touch; validate scope and no concurrent UDP/TCP/print. |
| S01 | Successful new confirmation replaces prior saved IP and survives app restart. |
| S02 | Failed/cancelled/ambiguous/unconfirmed connection cannot replace prior confirmed IP; cached IP never equals live status. |
| L01 | Actual send, bind, ACK/timeout, discovery and TCP events distinguish success, failure and unknown; log updates live. |
| L02 | Bounded log and sanitized copy exclude credentials and payloads. |
| I01 | Preserve print payload, explicit print confirmation, connection closure and lifecycle safeguards. |
| I02 | Offline integration/regression and real iPhone/XP-Q200 acceptance separately recorded; no inferred device PASS. |

## 5. Implementation and release boundary
Preserve Build 8 verified release receipt and actual physical FAIL, 468/468 historical and 459/459 current Build 8 test evidence, macOS 171/171 and release 40/40. Re-run appropriate unchanged tests and add tests for revised behavior; do not require obsolete frozen UI/locked-sender assumptions on new source. Implementation requires separate Owner approval. No Build 9, TestFlight, Actions, Codex, WWT2 changes, development credential transmission or fees. No actual code changed or tests run during this design record.
