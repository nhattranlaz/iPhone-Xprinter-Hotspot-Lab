import Foundation
@main struct CutCases49 {
    static func main() {
        var n=0
        func check(_ name:String,_ ok:Bool) { precondition(ok,name); n+=1; print("PASS \(name)") }
        let original=Data([0x1B,0x40])+Data("XPRINTER IOS CLEAN LAB\nTCP 9100 PASS\n\n\n".utf8)
        let bytes=TestPrintPayload49.bytes
        let cut=Data([0x1D,0x56,0x42,0x00])
        check("entire accepted prefix unchanged",Data(bytes.prefix(original.count))==original)
        check("only four extra bytes",bytes.count==original.count+4)
        check("feed and partial cut exact suffix",Data(bytes.suffix(4))==cut)
        check("cut starts on new line",bytes[original.count-1]==0x0A)
        check("one cut command",bytes.indices.dropLast(3).filter{Data(bytes[$0..<($0+4)])==cut}.count==1)
        check("repeat construction identical",TestPrintPayload49.bytes==bytes)
        print("TOTAL CUT49 \(n)/6")
    }
}
