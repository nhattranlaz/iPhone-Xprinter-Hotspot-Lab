import json
from pathlib import Path

def crc(data):
    r = 0
    for b in data:
        for i in range(8):
            mix = (r ^ (b >> i)) & 1
            r = (r >> 1) ^ (140 if mix else 0)
    return r

def model(name, ssid, password, port, pad):
    s, p = ssid.encode(), password.encode()
    flag = lambda a: len(a) + 128 * any(b >= 128 for b in a)
    header = [flag(s), flag(p), 0, 0, 1 + 8 * port]
    header.append(crc(header))
    groups = [(header, False)]
    for field in (p,s):
        encoded = any(x >= 128 for x in field)
        w = 5 if encoded else 6
        raw = field + bytes([pad]) * (-len(field) % w)
        for start in range(0,len(raw),w):
            chunk = list(raw[start:start+w])
            if encoded: chunk.append(crc(chunk))
            groups.append((chunk, not encoded))
    packets = [1048,1071+len(groups)] * 2
    for i,(block,tail) in enumerate(groups):
        if i: packets.extend([127+i]*3)
        columns = list(zip(*(f'{b:08b}'[::-1] for b in block)))
        packets.extend(128*j+64+int(''.join(col),2) for j,col in enumerate(columns[:7 if tail else 8]))
        if tail: packets.append(960 | crc(block))
    return dict(name=name,ssid=ssid,password=password,portMark=port,padding=pad,header=header,lengths=packets)

cases = [ ('utf8-ssid','Mạng','testpass',0,0), ('utf8-password','LabSSID','pấssword',1,0), ('both-utf8','Mạng','pấssword',2,17), ('max-ascii','S'*32,'P'*63,3,127), ('min-ascii','S','P'*8,0,1), ('max-utf8-ssid','ế'*10+'AB','testpass',2,0) ]
Path('extended-vectors.json').write_text(json.dumps([model(*c) for c in cases],ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
