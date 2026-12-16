"""Static wiring guards. No APK, device, network or credential inputs."""
import os
from pathlib import Path

here = Path(__file__).resolve().parent
src = Path(os.environ.get("LAB_SOURCE", here.parent / "app/src/main/java/com/wwt2/xprinterhotspotlab"))
code = (src / 'MainActivity.kt').read_text()
screen = (src / 'LabScreen.kt').read_text()
tcp = (src / 'PrinterTcp.java').read_text()
def section(a, b):
    return code.split('fun ' + a, 1)[1].split('fun ' + b, 1)[0]
launch = section('onResume', 'onPause')
ack = section('finishAck', 'tcp')
confirm = section('authorize', 'reject')
provision = section('provision', '<T> runClient')
paper = code.split('private fun paper(', 1)[1]
checks = {
    "no manual pair of switches": all(x not in screen + code for x in ('captureOff(', 'checkHotspot(', 'Tắt Hotspot', 'bước 2')),
    "resume only observes": 'inspect()' in launch and all(x not in launch for x in ('tcp(', 'provision(')),
    "mode A and B": 'if (withMac) PrinterInputs.bssid(bssid) else ByteArray(0)' in provision,
    "host default": 'ui.host.isChecked = true' in code and 'ui.sendBssid.isChecked = !hosting' in code,
    "show optional field": 'bssid.visibility = if (enabled) View.VISIBLE else View.GONE' in screen,
    "client implementations retained": 'EsptouchTask(ssid, bssid, key' in provision and 'TouchData(ByteArray(0))' in provision,
    "cancel sdk": 'cancelClient?.invoke()' in code and 'task.interrupt()' in provision,
    "consent": 'selected === route' in confirm and 'không mã hóa' in confirm and 'needsConfirmation()' in confirm,
    "no unattended use of saved hint": 'oldIp' in confirm and 'Xác nhận IP' in confirm,
    "do not send on resume": code.count('authorize(true) { provision() }') == 1 and code.count('provision()') == 2,
    "owner-approved only": code.count('tcp(true)') == 1 and 'ui.print.setOnClickListener { authorize(false) { tcp(true) } }' in code,
    "current operation": 'if (active && !cancelled) done()' in code,
    "route check after close": provision.index('current.verify(selected)') < provision.index('finishAck('),
    "peer gate": ack.index('!local.peer(peer)') < ack.index('.save('),
    "save once": code.count('.save(') == 1 and 'ip.setText(restored)' in ack,
    "no post-ack network": all(x not in ack for x in ('tcp(', 'PrinterTcp', 'inspect(', 'Socket', 'provision(')),
    "no action in log or paper response": all(x not in screen + paper for x in ('tcp(', 'Socket(', 'provision(', 'HostProvisioner')),
    "two separate logs": 'showLog(Channel.PRINT)' in code and 'showLog(Channel.CONNECTION)' in code,
    "private location": 'LabJournal(noBackupFilesDir)' in code,
    "copy and confirm deletion": 'ClipData.newPlainText' in screen and 'if (!clearLog())' in screen and 'setNegativeButton("Hủy"' in screen,
    "paper recorded separately": 'paper("Đã ra giấy")' in code and 'paper("Chưa ra giấy")' in code and 'paperLog?.add' in paper,
    "one TCP send": tcp.count('output.write(') == 1 and tcp.count('output.flush()') == 1 and tcp.count('socket.connect(') == 1,
    "no raw user input to journal": all(x not in code for x in ('entry.add(key', 'entry.add(ssid', 'entry.add(bssid', 'entry.add(ip.', 'entry.add(password', 'entry.add(e.message')),
    "no external logging": all(x not in code+screen for x in ('Log.d(', 'Log.i(', 'println(', 'printStackTrace(')),
}
for label, ok in checks.items():
    if not ok:
        raise AssertionError(label)
print("Screen static PASS", len(checks))
