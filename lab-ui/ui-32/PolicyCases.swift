// Extract exact ProvisionFormPolicy from app source and prepend it to this file before running swift interpreter.
let cases: [(String,String,String,Bool,Bool,Bool)] = [
("valid","Test Network","12345678",true,false,true),
("empty SSID","","12345678",true,false,false),
("empty password","Test","",true,false,false),
("short password","Test","1234567",true,false,false),
("32 byte SSID",String(repeating:"a",count:32),"12345678",true,false,true),
("33 byte SSID",String(repeating:"a",count:33),"12345678",true,false,false),
("UTF8 SSID","Mạng thử","12345678",true,false,true),
("UTF8 over limit",String(repeating:"ệ",count:11),"12345678",true,false,false),
("63 byte password","Test",String(repeating:"x",count:63),true,false,true),
("64 byte password","Test",String(repeating:"x",count:64),true,false,false),
("inactive","Test","12345678",false,false,false),
("busy","Test","12345678",true,true,false)
]
var count=0
for (name,s,p,a,b,expected) in cases { precondition(ProvisionFormPolicy.canSubmit(ssid:s,password:p,active:a,busy:b)==expected,name); count += 1; print("PASS \(name)") }
print("TOTAL \(count)/\(cases.count)")
