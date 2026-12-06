import Foundation
var s = FirstPrintSeries71()
var passed = 0
func ck(_ n: String,_ ok: Bool) { print("\(ok ? "PASS" : "FAIL") \(n)"); if ok { passed += 1 } }
_ = s.mark(now: 10)
_ = s.begin(epoch: 2, now: 11)
ck("no premature trace", s.logRows.isEmpty)
s.transport(.sent,trace:["TCP ready"])
ck("pending trace visible", s.logRows.count == 1 && s.logRows[0].contains("paper=pending") && s.logRows[0].contains("TCP ready"))
_ = s.paper(.partial)
ck("final trace once", s.logRows.count == 1 && s.logRows[0].contains("paper=partial") && !s.logRows[0].contains("paper=pending"))
_ = s.begin(epoch: 3,now: 12)
s.transport(.failed,trace:["TCP failed"])
ck("failed trace preserved", s.logRows.count == 2 && s.logRows.last!.contains("paper=unknown"))
ck("reset clears display", s.mark(now: 13) && s.logRows.isEmpty)
print("TOTAL \(passed)/5")
exit(passed == 5 ? 0 : 1)
