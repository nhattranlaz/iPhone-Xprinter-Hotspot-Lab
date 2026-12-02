import Foundation
var n=0
func check(_ name:String,_ ok:Bool) { precondition(ok,name); n+=1; print("PASS \(name)") }
let ip:UInt32=0xac140a01
let p=try V1Wire.make(ssid:"LabNet",password:"testpass",sender:ip)
check("guide",p.guide==[515,514,513,512])
check("full SSID marker",p.marker==23)
check("no indexed BSSID",p.lengths.count==69)
check("CRC known vector",V1Wire.crc(Array("123456789".utf8))==0xa1)
var decoded:[UInt8]=[]
for i in stride(from:0,to:p.lengths.count,by:3) {
    let a=p.lengths[i]-40,b=p.lengths[i+1]-296,c=p.lengths[i+2]-40
    let byte=UInt8((a&15)<<4 | (c&15))
    precondition(b==i/3 && V1Wire.crc([byte,UInt8(b)])==UInt8((a&240)|(c>>4)))
    decoded.append(byte)
}
check("all datum triples decode",decoded.count==23)
check("SSID CRC",decoded[2]==V1Wire.crc(Array("LabNet".utf8)))
check("empty AP identity CRC",decoded[3]==0)
check("total XOR",decoded.reduce(0,^)==0)
check("sender IP",Array(decoded[5..<9])==[172,20,10,1])
check("password then SSID",Array(decoded.dropFirst(9))==Array("testpassLabNet".utf8))
let max=try V1Wire.make(ssid:String(repeating:"s",count:32),password:String(repeating:"p",count:63),sender:ip)
check("max lengths",max.marker==104 && max.lengths.count==312)
check("invalid field",(try? V1Wire.make(ssid:"",password:"testpass",sender:ip))==nil)
check("group sequence",V1Wire.multicast(0)==0xea010101 && V1Wire.multicast(99)==0xea646464 && V1Wire.multicast(100)==0xea010101)
var sch=V1Schedule()
func send(_ t:Int64)->V1Schedule.Frame { if case .send(let f)=sch.next(now:t,plan:p) {return f};fatalError("expected send") }
let f=send(0)
check("first guide",f.length==515 && f.destination==0xea010101)
check("eight ms pacing",sch.next(now:7,plan:p) == .wait)
let g=[send(8),send(16),send(24)]
check("guide group stays same",g.map(\.length)==[514,513,512] && g.allSatisfy{$0.destination==f.destination})
let d=send(2000)
check("datum begins",d.length==p.lengths[0] && d.destination==0xea020202)
let e=[send(2008),send(2016)]
check("datum triple stays same",e.map(\.length)==Array(p.lengths[1...2]) && e.allSatisfy{$0.destination==d.destination})
check("no catch up",sch.next(now:2016,plan:p) == .wait)
check("guide repeats",send(6000).length==515)
check("receive only at 45 s",sch.next(now:45000,plan:p) == .wait)
check("timeout at 60 s",sch.next(now:60000,plan:p) == .timeout)
check("clock regression",sch.next(now:59999,plan:p) == .clockError)
let ack:[UInt8]=[23,2,1,2,3,4,5,172,20,10,2]
check("valid ACK",V1Wire.ack(ack,source:0xac140a02,marker:23))
check("wrong marker",!V1Wire.ack(ack,source:0xac140a02,marker:24))
check("wrong source",!V1Wire.ack(ack,source:0xac140a03,marker:23))
check("short ACK",!V1Wire.ack(Array(ack.prefix(7)),source:0xac140a02,marker:23))
print("TOTAL V1 \(n)/27")
