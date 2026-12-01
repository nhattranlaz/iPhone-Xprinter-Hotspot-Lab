import Foundation

@main struct OwnershipCases34 {
    static func main() {
        var g=RuntimeOwnership34(), n=0
        func check(_ name:String,_ pass:Bool) { guard pass else { fatalError("FAIL \(name)") }; n += 1; print("PASS \(name)") }
        check("initial idle",g.idle)
        check("inactive UDP rejected",g.beginProvision(drained:true)==nil)
        check("inactive search rejected",!g.beginDiscovery(drained:true))
        check("inactive print rejected",!g.beginPrint(drained:true))
        g.setForeground(true)
        check("outstanding TCP close blocks UDP",g.beginProvision(drained:false)==nil)
        check("outstanding TCP close blocks search",!g.beginDiscovery(drained:false))
        check("outstanding TCP close blocks print",!g.beginPrint(drained:false))
        let a=g.beginProvision(drained:true)!
        check("UDP acquired",g.phase == .udp(a) && g.provisionBusy)
        check("duplicate UDP blocked",g.beginProvision(drained:true)==nil)
        check("LAN blocked during UDP",!g.beginDiscovery(drained:true))
        check("print blocked during UDP",!g.beginPrint(drained:true))
        g.endProvision(a &+ 1,terminal:.acknowledged,closed:true)
        check("stale completion ignored",g.phase == .udp(a))
        g.endProvision(a,terminal:.acknowledged,closed:true)
        check("ACK waits for handoff",g.phase == .handoff(a))
        check("stale handoff ignored",!g.takeHandoff(a &+ 1,routeVerified:true,drained:true) && g.phase == .handoff(a))
        check("exact handoff acquired",g.takeHandoff(a,routeVerified:true,drained:true) && g.phase == .discovery)
        check("handoff single use",!g.takeHandoff(a,routeVerified:true,drained:true))
        check("UDP blocked during discovery",g.beginProvision(drained:true)==nil)
        check("print blocked during discovery",!g.beginPrint(drained:true))
        g.finishDiscovery(drained:false)
        check("discovery retained until drained",g.phase == .discovery)
        g.finishDiscovery(drained:true)
        check("discovery released after drain",g.idle)
        let b=g.beginProvision(drained:true)!
        check("new generation",a != b)
        g.endProvision(b,terminal:.acknowledged,closed:true)
        check("unknown route consumes handoff",!g.takeHandoff(b,routeVerified:false,drained:true) && g.idle)
        let c=g.beginProvision(drained:true)!
        g.endProvision(c,terminal:.acknowledged,closed:true)
        check("busy drain consumes handoff",!g.takeHandoff(c,routeVerified:true,drained:false) && g.idle)
        let d=g.beginProvision(drained:true)!
        g.setForeground(false)
        check("background retains UDP ownership",g.phase == .udp(d))
        g.setForeground(true)
        g.endProvision(d,terminal:.acknowledged,closed:true)
        check("late ACK after background cannot hand off",g.idle)
        let e=g.beginProvision(drained:true)!
        g.endProvision(e,terminal:.acknowledged,closed:true)
        g.interruptProvision()
        check("inactive cancels pending handoff",g.idle && !g.takeHandoff(e,routeVerified:true,drained:true))
        let f=g.beginProvision(drained:true)!
        g.endProvision(f,terminal:.stopped,closed:true)
        check("timeout or cancellation no handoff",g.idle)
        check("independent LAN search",g.beginDiscovery(drained:true))
        g.finishDiscovery(drained:true)
        check("explicit print acquired",g.beginPrint(drained:true))
        check("LAN blocked during print",!g.beginDiscovery(drained:true))
        check("UDP blocked during print",g.beginProvision(drained:true)==nil)
        g.rejectPrintBeforeOpen()
        check("rejected print releases",g.idle)
        _=g.beginPrint(drained:true); g.finishPrint(closed:true)
        check("confirmed closure releases print",g.idle)
        _=g.beginPrint(drained:true); g.finishPrint(closed:false)
        check("unknown print close quarantines",g.phase == .quarantined)
        check("quarantine blocks UDP",g.beginProvision(drained:true)==nil)
        check("quarantine blocks LAN",!g.beginDiscovery(drained:true))
        check("quarantine blocks print",!g.beginPrint(drained:true))
        g.setForeground(false); g.setForeground(true)
        check("foreground does not clear quarantine",g.phase == .quarantined)
        var h=RuntimeOwnership34(); h.setForeground(true)
        let x=h.beginProvision(drained:true)!
        h.endProvision(x,terminal:.closeUncertain,closed:false)
        check("UDP uncertain close quarantines",h.phase == .quarantined)
        h.endProvision(x,terminal:.acknowledged,closed:true)
        check("late success cannot clear quarantine",h.phase == .quarantined)
        var k=RuntimeOwnership34(); k.setForeground(true)
        let y=k.beginProvision(drained:true)!
        k.endProvision(y,terminal:.acknowledged,closed:false)
        check("ACK without closure quarantines",k.phase == .quarantined)
        var j=RuntimeOwnership34(); j.setForeground(true)
        let z=j.beginProvision(drained:true)!
        j.endProvision(z,terminal:.closeUncertain,closed:true)
        check("close error quarantines even if claimed closed",j.phase == .quarantined)
        print("TOTAL \(n)/42")
    }
}
