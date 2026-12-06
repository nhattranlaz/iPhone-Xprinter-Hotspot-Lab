import Foundation
@main struct PrintCases {
    static func main() {
        var p=PrintLifecycle35(), n=0
        func check(_ name:String,_ ok:Bool) { precondition(ok,name); n+=1; print("PASS \(name)") }
        let a=p.begin(print:true)!
        check("begin active",p.active)
        check("duplicate blocked",p.begin(print:true)==nil)
        check("stale ready",p.ready(a &+ 1) == .none)
        check("ready sends once",p.ready(a) == .send)
        check("duplicate ready",p.ready(a) == .none)
        check("send requests cancel",p.sent(a,success:true) == .cancel)
        check("send not closed",p.active)
        check("cannot begin before close",p.begin(print:true)==nil)
        check("duplicate send ignored",p.sent(a,success:false) == .none)
        check("late failure does not request duplicate close",p.stop(a) == .none)
        check("late failure close returns failed",p.closed(a) == .closed(.failed))
        check("closed releases",!p.active)
        check("duplicate close",p.closed(a) == .none)
        let b=p.begin(print:true)!
        check("next generation",b != a)
        check("stale close ignored",p.closed(a) == .none && p.active)
        check("stale send ignored",p.sent(a,success:true) == .none)
        check("failure requests close",p.stop(b) == .cancel)
        check("failed still owns",p.active)
        check("failed close releases",p.closed(b) == .closed(.failed) && !p.active)
        let c=p.begin(print:true)!
        check("unsolicited close fails",p.closed(c) == .closed(.failed))
        let d=p.begin(print:true)!
        check("background cancels",p.stop(d,abandoned:true) == .cancel)
        check("ready after cancellation ignored",p.ready(d) == .none)
        check("abandoned close",p.closed(d) == .closed(.abandoned))
        let e=p.begin(print:true)!
        check("ready for failure",p.ready(e) == .send)
        check("send failure cancels",p.sent(e,success:false) == .cancel)
        check("send failure closed",p.closed(e) == .closed(.failed))
        let f=p.begin(print:true)!
        check("premature closure timer ignored",p.closeDeadline(f) == .none)
        check("deadline cancels",p.stop(f) == .cancel)
        check("close deadline uncertain",p.closeDeadline(f) == .uncertain)
        check("quarantine blocks new job",p.quarantined && p.begin(print:true)==nil)
        check("late close cannot clear quarantine",p.closed(f) == .none && p.quarantined)
        var q=PrintLifecycle35(); let g=q.begin(print:false)!
        check("probe requests close",q.ready(g) == .cancel)
        check("probe only after close",q.closed(g) == .closed(.probe))
        print("TOTAL \(n)/33")
    }
}
