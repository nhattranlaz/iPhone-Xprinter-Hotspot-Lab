import Foundation
@main struct IntegrationCases {
    static func main() {
        var g=RuntimeOwnership34(), p=PrintLifecycle35(), n=0
        func check(_ name:String,_ ok:Bool) { precondition(ok,name); n+=1; print("PASS \(name)") }
        g.setForeground(true)
        check("discover acquired",g.beginDiscovery(drained:true))
        g.finishDiscovery(drained:false)
        check("print waits for TCP drain",!g.beginPrint(drained:false))
        g.finishDiscovery(drained:true)
        check("print acquires after drain",g.beginPrint(drained:true))
        let a=p.begin(print:true)!
        check("one send",p.ready(a) == .send)
        check("send requests close",p.sent(a,success:true) == .cancel)
        check("no discovery before close",!g.beginDiscovery(drained:true))
        check("no UDP before close",g.beginProvision(drained:true)==nil)
        check("confirmed closed",p.closed(a) == .closed(.sent))
        check("awaiting paper still owns",g.phase == .printing)
        check("no new print before paper",!g.beginPrint(drained:true))
        g.finishPrint(closed:true)
        check("paper decision releases",g.idle)
        check("search again without restart",g.beginDiscovery(drained:true))
        g.finishDiscovery(drained:true)
        check("second print",g.beginPrint(drained:true))
        let b=p.begin(print:true)!
        check("old callback ignored",p.closed(a) == .none)
        check("failure closes",p.stop(b) == .cancel && p.closed(b) == .closed(.failed))
        g.finishPrint(closed:true)
        check("failed closed operation releases",g.idle)
        let u=g.beginProvision(drained:true)!
        check("UDP acquired",g.phase == .udp(u))
        check("print blocked by UDP",!g.beginPrint(drained:true))
        g.endProvision(u,terminal:.acknowledged,closed:true)
        check("verified handoff once",g.takeHandoff(u,routeVerified:true,drained:true))
        g.finishDiscovery(drained:true)
        check("third print",g.beginPrint(drained:true))
        let c=p.begin(print:true)!
        g.setForeground(false)
        check("background retains print owner",g.phase == .printing)
        check("cancel awaits closure",p.stop(c,abandoned:true) == .cancel && p.active)
        check("abandoned close",p.closed(c) == .closed(.abandoned))
        g.finishPrint(closed:true); g.setForeground(true)
        check("foreground permits fresh action",g.beginPrint(drained:true))
        let d=p.begin(print:true)!
        _=p.stop(d)
        check("uncertain close",p.closeDeadline(d) == .uncertain)
        g.finishPrint(closed:false)
        check("quarantine blocks all",!g.beginPrint(drained:true) && !g.beginDiscovery(drained:true) && g.beginProvision(drained:true)==nil)
        print("TOTAL \(n)/26")
    }
}
