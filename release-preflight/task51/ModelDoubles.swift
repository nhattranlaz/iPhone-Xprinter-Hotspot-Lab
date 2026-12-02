import Foundation
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> { var wrappedValue:Value }
let errSecSuccess:Int32=0
let errSecItemNotFound:Int32 = -25300
enum WiFiKeychain44 {
    struct Credentials { let ssid:String; let password:String }
    static var value:Credentials?
    static var writes=0, reads=0, writeStatus:Int32=0
    static func save(ssid:String,password:String)->Int32 {
        writes+=1
        if writeStatus==0 { value=Credentials(ssid:ssid,password:password) }
        return writeStatus
    }
    static func load()->(Credentials?,Int32) {
        reads+=1
        return (value,value == nil ? errSecItemNotFound : errSecSuccess)
    }
}
@MainActor final class AppleDiscovery {
    static var fixture:AppleDiscovery?
    static var clock=0
    static var initialRecords:[Record]=[]
    var inventory:[Record]
    var launched:[Request]=[], stopped:[Request]=[]
    var closureUncertain=false
    let store:ProfileStore
    init(store:ProfileStore,journal:ConnectionLog44) {self.store=store;inventory=Self.initialRecords;Self.fixture=self}
    static func now()->Int {clock}
    lazy var driver=AdapterDriver(store:store,snapshot:{[unowned self] in self.inventory},clock:{Self.clock},launch:{[unowned self] in self.launched.append($0)},stop:{[unowned self] in self.stopped.append($0)})
    func foreground(_ value:Bool){driver.foreground(value)}
    func records()->[Record]{inventory}
    func finish(_ q:Request,_ result:ProbeResult,route:Bool=true){driver.finished(q,result:result,route:route)}
}
@MainActor final class PrinterTCPClient {
    enum Event {case closed(PrintLifecycle35.Outcome),uncertain}
    var lifecycle=PrintLifecycle35(),jobs:[String]=[]
    private var done:((Event)->Void)?
    func printTest(ip:String,completion:@escaping(Event)->Void)->Bool {
        guard let id=lifecycle.begin(print:true) else {return false}
        precondition(lifecycle.ready(id) == .send);jobs.append(ip);done=completion;return true
    }
    func cancel(){_ = lifecycle.stop(lifecycle.token,abandoned:true)}
    func sent(){_ = lifecycle.sent(lifecycle.token,success:true)}
    func close(){if case .closed(let v)=lifecycle.closed(lifecycle.token){let f=done;done=nil;f?(.closed(v))}}
}
final class ModelUDP51:HostUDP {
    private let lock=NSLock()
    private var inventory:HostInventory, time:Int64=0, packets:[HostPacket]=[]
    private var opened=0, sent=0, closed=0, error:HostFailure?, closeFails=false
    init(_ rows:HostInventory){inventory=rows}
    private func locked<T>(_ body:()throws->T)rethrows->T{lock.lock();defer{lock.unlock()};return try body()}
    func rows()->HostInventory{locked{inventory}}
    func clock()->Int64{locked{time}}
    func advance(_ t:Int64){locked{time=t}}
    func inject(_ p:HostPacket){locked{packets.append(p)}}
    func change(_ rows:HostInventory){locked{inventory=rows}}
    func fail(_ e:HostFailure){locked{error=e}}
    func failClose(){locked{closeFails=true}}
    func snapshot()->(opens:Int,sends:Int,closes:Int){locked{(opened,sent,closed)}}
    func open(route:HostRoute,port:UInt16)throws{locked{precondition(port==18266);opened+=1}}
    func transmit(length:Int,destination:UInt32)throws{try locked{if let error{throw error};sent+=1}}
    func receive()throws->HostPacket?{locked{packets.isEmpty ? nil : packets.removeFirst()}}
    func close()throws{try locked{closed+=1;if closeFails{throw HostFailure.close}}}
}
@MainActor enum DarwinHostInventory {static func read()->HostInventory{Fixture51.host.rows()}}
@MainActor enum Fixture51 {
    static var root:URL!,host:ModelUDP51!
    static var owner:HostRouteOwner46?,owners=0
    static func makeOwner(_ journal:ConnectionLog44)->HostRouteOwner46 {
        owners+=1;let h=host!
        let o=HostRouteOwner46(udp:h,inventory:{h.rows()},clock:{h.clock()});owner=o;return o
    }
}
