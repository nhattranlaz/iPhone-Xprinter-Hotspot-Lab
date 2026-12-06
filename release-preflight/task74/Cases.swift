var passed = 0
var failed = 0
func check(_ name: String, _ ok: Bool) {
    print("\(ok ? "PASS" : "FAIL") \(name)")
    if ok { passed += 1 } else { failed += 1 }
}
var x = PrintLifecycle35()
let a = x.begin(print: true)!
check("first send", x.ready(a) == .send)
check("no duplicate ready", x.ready(a) == .none)
check("send requests close", x.sent(a, success: true) == .cancel)
check("closing blocks new print", x.begin(print: true) == nil)
check("late failure does not cancel twice", x.stop(a) == .none)
check("late failure invalidates sent", x.closed(a) == .closed(.failed))
let b = x.begin(print: true)!
check("stale failure ignored", x.stop(a) == .none)
check("second send", x.ready(b) == .send)
check("second close request", x.sent(b, success: true) == .cancel)
check("normal close remains sent", x.closed(b) == .closed(.sent))
let c = x.begin(print: true)!
_ = x.ready(c); _ = x.sent(c, success: true)
check("abandon during close no second cancel", x.stop(c, abandoned: true) == .none)
check("abandon invalidates sent", x.closed(c) == .closed(.abandoned))
let d = x.begin(print: true)!
check("failure before ready", x.stop(d) == .cancel)
check("failed close", x.closed(d) == .closed(.failed))
let e = x.begin(print: true)!
_ = x.ready(e); _ = x.sent(e, success: true)
_ = x.stop(e)
check("close deadline quarantines", x.closeDeadline(e) == .uncertain)
check("quarantine blocks print", x.begin(print: true) == nil)
check("late close cannot release quarantine", x.closed(e) == .none && x.quarantined)
print("TOTAL \(passed)/\(passed+failed)")
exit(failed == 0 ? 0 : 1)
