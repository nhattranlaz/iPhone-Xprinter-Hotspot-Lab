import SwiftUI

// Snapshot on explicit tap only; no dependency on LabScreenModel or Discovery.
struct NativeRouteDiagnosticView: View {
    @SwiftUI.State private var snapshot: RouteDiagnosticSnapshot?
    var body: some View {
        DisclosureGroup("Chẩn đoán iOS trực tiếp (chỉ đọc)") {
            Text("Bật hoặc tắt Hotspot trong Cài đặt, quay lại rồi nhấn Đọc interface. Không gửi gói tin. Danh sách không xác nhận interface Hotspot.")
                .font(.caption)
            Button("Đọc interface iOS") { snapshot = NativeRouteDiagnostic.read() }
            if let snapshot {
                Text(snapshot.summary).font(.footnote).textSelection(.enabled)
                if snapshot.lines.isEmpty {
                    Text("Không có dòng interface để hiển thị.").font(.caption)
                }
                ForEach(Array(snapshot.lines.enumerated()), id: \.offset) { entry in
                    Text(entry.element).font(.caption).textSelection(.enabled)
                }
            } else {
                Text("Chưa đọc dữ liệu iOS.").font(.caption)
            }
        }
    }
}
