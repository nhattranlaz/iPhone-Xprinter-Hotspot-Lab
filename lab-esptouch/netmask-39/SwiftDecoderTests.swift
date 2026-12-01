import XPLDarwinIPv4
@main struct SwiftDecoderTests {
    static func main() {
        var n=0
        func check(_ name:String,_ ok:Bool) { precondition(ok,name); n+=1; print("PASS \(name)") }
        func decode(_ bytes:[UInt8],mask:Bool) -> UInt32? {
            var out:UInt32=0
            return bytes.withUnsafeBufferPointer { p in
                xpl_decode_darwin_ipv4(p.baseAddress,p.count,mask,&out) ? out : nil
            }
        }
        check("Swift imports shared C decoder",decode([5,2,0,0,255],mask:true)==0xff000000)
        check("Swift compact /28 fixture",decode([8,2,0,0,255,255,255,240],mask:true)==0xfffffff0)
        check("Swift full address",decode([16,2,0,0,192,0,2,1,0,0,0,0,0,0,0,0],mask:false)==0xc0000201)
        check("Swift refuses short address",decode([8,2,0,0,192,0,2,1],mask:false)==nil)
        check("Swift refuses noncontiguous mask",decode([8,2,0,0,255,0,255,0],mask:true)==nil)
        check("Swift refuses declared length mismatch",decode([16,2,0,0,255],mask:true)==nil)
        check("Swift refuses empty buffer",decode([],mask:true)==nil)
        print("TOTAL \(n)/\(n)")
    }
}
