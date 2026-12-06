// Fixed synthetic short receipt. ASCII avoids an unverified printer code page.
enum SampleBillPayload73 {
    static let lines = [
        "PHIEU TINH TIEN",
        "BILL MAU - KHONG CO GIA TRI",
        "Ma: TEST-001",
        "Dai: MAU",
        "------------------------------",
        "Mon 1: 10.000 d",
        "Mon 2: 20.000 d",
        "------------------------------",
        "TONG TIEN: 30.000 d",
        "XIN KIEM TRA KY",
        "--- HET BILL MAU ---"
    ]
    static var bytes: Data {
        Data([0x1B,0x40]) + Data((lines.joined(separator: "\n") + "\n\n\n").utf8) + Data([0x1D,0x56,0x42,0x00])
    }
}
