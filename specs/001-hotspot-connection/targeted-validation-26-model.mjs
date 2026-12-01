// Offline source-derived ASCII clear V2 comparison; synthetic inputs only. Not vendor SDK execution.
function runVectors(){
const crcTable=Array.from({length:256},(_,n)=>{for(let b=0;b<8;b++)n=(n>>>1)^((n&1)?0x8c:0);return n});
const crc=a=>a.reduce((r,b)=>crcTable[(r^b)&255],0);
const ascii=s=>Array.from(s,c=>c.charCodeAt(0));
const pad=(a,n)=>a.concat(Array((n-a.length%n)%n).fill(0));
function model(ssid,pwd,port,mode){
 const s=ascii(ssid),p=ascii(pwd),header=[s.length,p.length,0,crc([0,0,0,0,0,0]),1|(port<<3)];header.push(crc(header));
 const password=mode==="official"?pad(p,6):p,buffer=[...header,...password,...pad(s,6)];
 let blocks=[],offset=0;
 while(offset<buffer.length){let read=buffer.slice(offset,offset+6),b=pad(read,6),tail=offset!==0;offset+=read.length;blocks.push({read,b,tail,crc:crc(read)});}
 let lengths=[1048,1072+blocks.length-1,1048,1072+blocks.length-1];
 blocks.forEach((v,i)=>{if(i)lengths.push(127+i,127+i,127+i);for(let bit=0;bit<(v.tail?7:8);bit++){let n=0;for(let k=0;k<6;k++)n|=((v.b[5-k]>>bit)&1)<<k;lengths.push((bit<<7)|64|n);}if(v.tail)lengths.push(896|64|v.crc);});
 return {header,lengths,blocks:blocks.map(x=>x.read)};
}
const results=[];for(const n of [8,9,11,12,13,18,63]){let p="P".repeat(n),s="LabSSID";const a=model(s,p,0,"official"),b=model(s,p,0,"dart");results.push({passwordBytes:n,officialPackets:a.lengths.length,dartPackets:b.lengths.length,identical:JSON.stringify(a.lengths)===JSON.stringify(b.lengths),firstDifference:a.lengths.findIndex((x,i)=>x!==b.lengths[i]),header:a.header,official:a,dart:b});}
const checks=[{name:"CRC known vector",pass:crc(ascii("123456789"))===161},{name:"zero omission CRC",pass:crc(Array(6).fill(0))===0},{name:"aligned passwords equal",pass:results.filter(x=>x.passwordBytes%6===0).every(x=>x.identical)},{name:"unaligned passwords differ",pass:results.filter(x=>x.passwordBytes%6!==0).every(x=>!x.identical)},{name:"all four port flags",pass:[0,1,2,3].every(p=>model("LabSSID","PPPPPPPP",p,"official").header[4]===(1|(p<<3)))}];return {results,checks};
}
const result=runVectors(); console.log(JSON.stringify(result,null,2)); if(!result.checks.every(x=>x.pass)) process.exitCode=1;
