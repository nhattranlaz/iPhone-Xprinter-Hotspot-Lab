import Foundation

@main struct ReadyCases56 {
    static func main() {
        typealias E = TCPReadyEvidence56.Endpoint
        let source: UInt32 = 0xac140a01, target: UInt32 = 0xac140a02
        let local = E.ipv4(source, 49152), remote = E.ipv4(target, 9100)
        let cases: [(String, Bool?, E, E, Bool)] = [
            ("full match", true, local, remote, true),
            ("missing local", true, .missing, remote, true),
            ("missing remote", true, local, .missing, true),
            ("missing endpoints", true, .missing, .missing, true),
            ("missing path", nil, .missing, .missing, true),
            ("unsatisfied path", false, local, remote, false),
            ("unsatisfied missing endpoints", false, .missing, .missing, false),
            ("wrong source", true, .ipv4(source+2, 49152), remote, false),
            ("wrong target", true, local, .ipv4(target+1, 9100), false),
            ("wrong port", true, local, .ipv4(target, 9101), false),
            ("invalid local", true, .invalid, remote, false),
            ("invalid remote", true, local, .invalid, false),
            ("missing local wrong remote", true, .missing, .ipv4(target+1, 9100), false),
            ("wrong local missing remote", true, .ipv4(source+2, 49152), .missing, false)
        ]
        for (label, status, a, b, expected) in cases {
            precondition(TCPReadyEvidence56.accepts(pathSatisfied:status,local:a,remote:b,source:source,target:target,port:9100) == expected, label)
            print("PASS \(label)")
        }
        print("TOTAL READY56 \(cases.count)/\(cases.count)")
    }
}
