# Offline reference fixture derived from abobija/esp-smartconfig-dart ab982cec.
# No sockets or actual Wi-Fi credentials. ASCII clear mode only.
def table_entry(x):
    for _ in range(8): x=(x>>1)^(0x8c if x&1 else 0)
    return x
TABLE=[table_entry(x) for x in range(256)]
def crc(b):
    r=0
    for x in b: r=TABLE[(r^x)&255]
    return r

def vector(p,mark):
    head=[0,len(p),0,crc([0]*6),1|(mark<<3)]
    head.append(crc(head))
    chunks=[head]+[list(p[i:i+6]) for i in range(0,len(p),6)]
    size=1072+len(chunks)-1
    out=[1048,size,1048,size]
    for index,chunk in enumerate(chunks):
        if index: out.extend([127+index]*3)
        padded=chunk+[0]*(6-len(chunk))
        for bit in range(7 if index else 8):
            packed=sum(((v>>bit)&1)<<(5-j) for j,v in enumerate(padded))
            out.append((bit<<7)|64|packed)
        if index: out.append((7<<7)|64|crc(chunk))
    return out
if __name__=='__main__':
    print('let shortVector: [Int] = '+str(vector(b'testpass',0)))
    print('let alignedVector: [Int] = '+str(vector(b'fixture12345',2)))
