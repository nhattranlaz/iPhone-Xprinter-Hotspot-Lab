import Foundation
let bytes = SampleBillPayload73.bytes
let initCommand = Data([0x1B, 0x40])
let cut = Data([0x1D, 0x56, 0x42, 0x00])
let body = String(data: bytes.dropFirst(2).dropLast(4), encoding: .ascii) ?? ""
var n = 0
var failures = 0
func check(_ label: String, _ ok: Bool) {
    print("\(ok ? "PASS" : "FAIL") \(label)")
    if ok { n += 1 } else { failures += 1 }
}
check("ESC POS init", bytes.prefix(2) == initCommand)
check("existing cut suffix", bytes.suffix(4) == cut)
check("exactly one cut", bytes.indices.dropLast(3).filter { Data(bytes[$0..<($0+4)]) == cut }.count == 1)
check("title", body.hasPrefix("PHIEU TINH TIEN\n"))
check("synthetic only", body.contains("BILL MAU - KHONG CO GIA TRI"))
check("fixed test ID", body.contains("Ma: TEST-001\n"))
check("two short items", body.contains("Mon 1: 10.000 d\n") && body.contains("Mon 2: 20.000 d\n"))
check("correct total", body.contains("TONG TIEN: 30.000 d\n"))
check("visible end marker", body.hasSuffix("--- HET BILL MAU ---\n\n\n"))
check("ASCII only body", !body.isEmpty && body.utf8.allSatisfy { $0 == 10 || (32...126).contains($0) })
check("short lines", body.split(separator: "\n").allSatisfy { $0.utf8.count <= 32 })
check("same bytes every time", SampleBillPayload73.bytes == bytes)
print("TOTAL \(n)/12; bytes=\(bytes.count)")
exit(failures == 0 ? 0 : 1)
