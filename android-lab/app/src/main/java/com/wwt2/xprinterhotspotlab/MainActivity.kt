package com.wwt2.xprinterhotspotlab

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Bundle
import android.view.View
import android.view.inputmethod.InputMethodManager
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.location.LocationManagerCompat
import com.espressif.iot.esptouch.EsptouchTask
import com.espressif.iot.esptouch.protocol.TouchData
import com.espressif.iot.esptouch.task.EsptouchTaskParameter
import com.espressif.iot.esptouch.task.__EsptouchTask
import com.wwt2.xprinterhotspotlab.LabJournal.Channel
import com.wwt2.xprinterhotspotlab.LabJournal.Entry
import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.function.Supplier

class MainActivity : AppCompatActivity() {
    private val wifi by lazy { applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager }
    private val networks by lazy { getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager }
    private val journal by lazy { LabJournal(noBackupFilesDir) }
    private lateinit var ui: LabScreen
    private lateinit var ap: ActiveHotspot
    private val hosting get() = ui.host.isChecked
    private val name get() = ui.ssid.editText!!
    private val password get() = ui.password.editText!!
    private val mac get() = ui.bssid.editText!!
    private val ip get() = ui.ip.editText!!
    private var link: HotspotLink? = null
    private var route: HotspotRoute? = null
    private var baseline: HotspotLink? = null
    private var confirmed: HotspotRoute? = null
    private var oldName: String? = null
    private var oldMac: String? = null
    private var restored: String? = null
    private var active = false
    private var pendingRead = false
    private var worker: Thread? = null
    private var operation: Entry? = null
    @Volatile private var cancelClient: (() -> Unit)? = null
    private var cancelled = false
    private var printing = false
    private var checking = false
    private var paperLog: Entry? = null
    private var confirm: AlertDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ui = LabScreen(this)
        ap = ActiveHotspot(this) {
            if (active && hosting) {
                confirm?.dismiss()
                confirmed = null
                if (worker != null) cancel()
                inspect()
            }
        }
        ui.host.isChecked = true
        ui.modes.setOnCheckedChangeListener { _, _ ->
            confirm?.dismiss()
            ap.stop()
            resetRoute()
            baseline = null
            listOf(name, password, mac, ip).forEach { it.text?.clear() }
            oldName = null
            oldMac = null
            restored = null
            ui.ip.helperText = null
            ui.sendBssid.isChecked = !hosting
            ui.status.text = ""
            ui.paper.visibility = View.GONE
            if (hosting) ap.start()
            inspect()
        }
        ui.connections.setOnClickListener { showLog(Channel.CONNECTION) }
        ui.prints.setOnClickListener { showLog(Channel.PRINT) }
        ui.refresh.setOnClickListener {
            if (hosting && ap.supported() && !ap.ready()) {
                ap.stop()
                ap.start()
            }
            inspect(true)
        }
        ui.configure.setOnClickListener { authorize(true) { provision() } }
        ui.stop.setOnClickListener { cancel() }
        ui.test.setOnClickListener { authorize(false) { tcp(false) } }
        ui.print.setOnClickListener { authorize(false) { tcp(true) } }
        ui.paperYes.setOnClickListener { paper("Đã ra giấy") }
        ui.paperNo.setOnClickListener { paper("Chưa ra giấy") }
        refresh()
    }

    private fun showLog(channel: Channel) {
        val title = if (channel == Channel.PRINT) "Nhật ký in" else "Nhật ký kết nối"
        ui.showLog(title, { journal.read(channel) }) {
            val cleared = journal.clear(channel)
            if (cleared && channel == Channel.PRINT) {
                paperLog = null
                ui.paper.visibility = View.GONE
            }
            cleared
        }
    }

    override fun onResume() {
        super.onResume()
        active = true
        if (hosting) ap.start()
        inspect()
    }

    override fun onPause() {
        active = false
        confirm?.dismiss()
        if (worker != null) cancel()
        ap.stop()
        resetRoute()
        password.text?.clear()
        super.onPause()
    }

    private fun resetRoute() {
        link = null
        route = null
        confirmed = null
    }

    private fun refresh() {
        val idle = worker == null
        val ready = idle && (!hosting || route != null)
        listOf(ui.host, ui.client, ui.refresh, ui.ssid, ui.password, ui.sendBssid, ui.bssid, ui.ip,
            ui.connections, ui.prints, ui.paperYes, ui.paperNo).forEach { it.isEnabled = idle }
        listOf(ui.configure, ui.test, ui.print).forEach { it.isEnabled = ready }
        ui.stop.visibility = if (!idle && !cancelled && !checking) View.VISIBLE else View.GONE
    }

    // Only a foreground completion can change the form or commit a reply. Never replay an action.
    private fun work(entry: Entry, message: String, isPrint: Boolean = false,
                     inspecting: Boolean = false, task: () -> (() -> Unit)) {
        if (worker != null || !active) return
        cancelled = false
        operation = entry
        printing = isPrint
        checking = inspecting
        if (inspecting) {
            ui.network.text = message
        } else {
            currentFocus?.let { field ->
                getSystemService(InputMethodManager::class.java)?.hideSoftInputFromWindow(field.windowToken, 0)
                field.clearFocus()
            }
            ui.status.text = message
        }
        val thread = Thread {
            val done = try {
                task()
            } catch (e: Exception) {
                val reason = if (e is HotspotLink.Problem) e.message.orEmpty()
                    else message + " · " + e.javaClass.simpleName
                entry.add(reason)
                val failure: () -> Unit = {
                    if (hosting && (inspecting || reason.startsWith("H0"))) {
                        resetRoute()
                        ui.network.text = reason
                    }
                    if (!inspecting) ui.status.text = if (isPrint)
                        "Chưa xác nhận bản in. Kiểm tra giấy và nhật ký in." else reason
                }
                failure
            }
            runOnUiThread {
                if (isDestroyed || isFinishing) return@runOnUiThread
                worker = null
                operation = null
                if (active && !cancelled) done()
                refresh()
                if (active && pendingRead) inspect()
            }
        }
        worker = thread
        refresh()
        thread.start()
    }

    private fun cancel() {
        if (worker == null || cancelled) return
        cancelled = true
        worker?.interrupt()
        cancelClient?.invoke()
        val message = if (printing) "Đã yêu cầu dừng. Kiểm tra giấy trước khi in lại."
            else "Đã dừng. Không tự gửi lại."
        operation?.add(if (checking) "Đã dừng đọc trạng thái" else message)
        if (!checking) ui.status.text = message
        refresh()
    }

    private fun inspect(ask: Boolean = false) {
        if (!active) return
        pendingRead = worker != null
        if (pendingRead) return
        if (!hosting) {
            readClient(ask)
            return
        }
        resetRoute()
        if (ap.supported() && !ap.ready()) {
            refresh()
            ui.network.text = "Android chưa xác nhận Hotspot. Bấm kiểm tra lại nếu cần."
            journal.start(Channel.CONNECTION, "Chưa có thông tin Hotspot từ hệ thống")
            return
        }
        val entry = journal.start(Channel.CONNECTION, "Kiểm tra Hotspot đang phát")
        val previous = baseline
        baseline = null
        val source = if (ap.supported()) Supplier<String?> { ap.interfaceName() } else null
        work(entry, "Đang kiểm tra Hotspot…", inspecting = true) {
            val current = previous ?: HotspotLink(networks, source)
            if (source == null && current.observedOff() && previous == null) {
                entry.add("Chưa thấy Hotspot đang phát")
                return@work {
                    baseline = current
                    ui.network.text = "Chưa thấy Hotspot. Bật 2,4 GHz hoặc kiểm tra lại."
                }
            }
            val selected = current.identify()
            val saved = PrinterProfile(noBackupFilesDir, true).restore(selected)
            val assisted = current.needsConfirmation()
            entry.add(when {
                source != null -> "Đã đối chiếu Hotspot với Android"
                current.observedOff() -> "Đã nhận diện Hotspot vừa bật"
                else -> "Một đường Wi-Fi ổn định · cần xác nhận trên máy"
            })
            return@work {
                link = current
                route = selected
                setNetworkFields(ap.ssid(), ap.bssid())
                ui.network.text = if (assisted) "Hotspot · Xác nhận khi gửi" else "Hotspot đã sẵn sàng"
                restore(saved, entry)
            }
        }
    }

    private fun setNetworkFields(ssid: String?, bssid: String?) {
        if (name.text.isNullOrEmpty() || name.text.toString() == oldName) {
            oldName = ssid?.takeIf { it.isNotBlank() && it != WifiManager.UNKNOWN_SSID }
            name.setText(oldName.orEmpty())
        }
        if (mac.text.isNullOrEmpty() || mac.text.toString() == oldMac) {
            oldMac = bssid?.takeIf { PrinterInputs.bssid(it) != null }
            mac.setText(oldMac.orEmpty())
        }
    }

    private fun clientRoute(network: Network?): HotspotRoute? {
        if (network == null || networks.activeNetwork != network) return null
        val caps = networks.getNetworkCapabilities(network) ?: return null
        if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
            caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) return null
        val props = networks.getLinkProperties(network) ?: return null
        val iface = props.interfaceName ?: return null
        val local = props.linkAddresses.singleOrNull { it.address is Inet4Address } ?: return null
        val index = NetworkInterface.getByName(iface)?.index ?: return null
        return HotspotRoute(iface, index, local.address as Inet4Address, local.prefixLength, true)
            .takeIf { it.candidate() }
    }

    @Suppress("DEPRECATION")
    private fun readClient(ask: Boolean) {
        val entry = journal.start(Channel.CONNECTION, "Đọc Wi-Fi đang kết nối")
        try {
            val local = clientRoute(networks.activeNetwork)
            restore(PrinterProfile(noBackupFilesDir, false).restore(local), entry)
            setNetworkFields(null, null)
            val location = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val message = when {
                local == null -> "Chưa có kết nối Wi-Fi phù hợp."
                ActivityCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED -> {
                    if (ask) ActivityCompat.requestPermissions(this, arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 21)
                    "Cần quyền vị trí để tự đọc Wi-Fi. Có thể nhập tay."
                }
                !LocationManagerCompat.isLocationEnabled(location) -> "Bật vị trí để tự đọc hoặc nhập tay."
                else -> {
                    val info = wifi.connectionInfo
                    setNetworkFields(info?.ssid?.removeSurrounding("\""), info?.bssid)
                    if (name.text.isNullOrBlank()) "Nhập tên Wi-Fi." else "Đã kết nối Wi-Fi"
                }
            }
            ui.network.text = message
            entry.add(message)
        } catch (e: Exception) {
            ui.network.text = "Không đọc được Wi-Fi."
            entry.add("Đọc Wi-Fi · " + e.javaClass.simpleName)
        }
        refresh()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 21 && active && !hosting && worker == null) readClient(false)
    }

    private fun restore(value: String?, entry: Entry) {
        if (!ip.text.isNullOrEmpty() && ip.text.toString() != restored) return
        restored = value
        ip.setText(value.orEmpty())
        ui.ip.helperText = if (value == null) null else "IP lần trước · kiểm tra trước khi in"
        if (value != null) entry.add("Đã điền IP lần trước · chưa kiểm tra TCP")
    }

    private fun authorize(provision: Boolean, start: () -> Unit) {
        if (!active || worker != null) return
        val selected = route
        if (hosting && (selected == null || link == null)) return
        val check = hosting && link?.needsConfirmation() == true && selected !== confirmed
        val oldIp = !provision && !ui.ip.helperText.isNullOrEmpty() && ip.text.toString().isNotBlank()
        if (!check && !provision && !oldIp) {
            start()
            return
        }
        val note = buildString {
            if (hosting) append("Xác nhận máy chỉ đang phát Hotspot Wi-Fi 2,4 GHz, không chia sẻ qua USB hoặc Bluetooth. IP ${selected?.ip?.hostAddress}.")
            if (oldIp) append("\nXác nhận IP ${ip.text} vẫn thuộc máy in của bạn.")
            if (provision) append("\nESP-Touch V1 gửi thông tin Wi-Fi không mã hóa. Chỉ dùng trên mạng tin cậy.")
        }
        confirm = AlertDialog.Builder(this)
            .setTitle(if (provision) "Cấp Wi-Fi cho máy in?" else "Xác nhận kết nối")
            .setMessage(note.trim())
            .setNegativeButton("Hủy", null)
            .setPositiveButton(if (provision) "Đúng, gửi một lần" else "Đúng, tiếp tục") { _, _ ->
                if (active && worker == null && selected === route) {
                    confirmed = selected
                    if (oldIp) ui.ip.helperText = null
                    start()
                }
            }.show()
    }

    private fun reject(entry: Entry, reason: String) {
        ui.status.text = reason
        entry.add(reason)
    }

    private fun provision() {
        val asHost = hosting
        ui.paper.visibility = View.GONE
        val withMac = ui.sendBssid.isChecked
        val entry = journal.start(Channel.CONNECTION,
            (if (asHost) "Cấp từ Hotspot" else "Cấp qua Wi-Fi") +
                (if (withMac) " · Có BSSID" else " · Bỏ BSSID"))
        val ssid = name.text.toString()
        val bssid = mac.text.toString().trim()
        val address = if (withMac) PrinterInputs.bssid(bssid) else ByteArray(0)
        if (address == null) return reject(entry, "BSSID chưa hợp lệ. Nhập lại hoặc bỏ chọn Gửi BSSID.")
        if (ssid.isBlank()) return reject(entry, "Nhập tên Wi-Fi.")
        val key = password.text.toString()
        if (!ip.text.isNullOrBlank()) ui.ip.helperText = "IP cũ · chưa được xác nhận lại"
        if (asHost) {
            val current = link ?: return
            val selected = route ?: return
            val network = ssid.toByteArray(Charsets.UTF_8)
            val secret = key.toByteArray(Charsets.UTF_8)
            if (network.size !in 1..32 || secret.size !in 8..63 || 0.toByte() in network || 0.toByte() in secret) {
                network.fill(0)
                secret.fill(0)
                return reject(entry, "Kiểm tra tên Hotspot (1–32 byte) và mật khẩu (8–63 byte).")
            }
            password.text?.clear()
            work(entry, "Đang cấp Wi-Fi qua Hotspot…") {
                val reply = try {
                    HostProvisioner(wifi, current, selected) { line ->
                        entry.add(line)
                        if (line.startsWith("Đã hết")) runOnUiThread {
                            if (active && operation === entry && !cancelled) ui.status.text = line
                        }
                    }.run(network, secret, address)
                } finally {
                    network.fill(0)
                    secret.fill(0)
                    address.fill(0)
                }
                current.verify(selected)
                entry.add("Đã đóng UDP")
                return@work {
                    if (route === selected) finishAck(entry, true, selected, PrinterInputs.ipv4(reply))
                }
            }
        } else {
            password.text?.clear()
            work(entry, "Đang cấp Wi-Fi qua mạng đã kết nối…") {
                val activeWifi = networks.activeNetwork
                val local = clientRoute(activeWifi)
                    ?: throw HotspotLink.Problem("Kết nối Wi-Fi của thiết bị khác trước khi cấp.")
                val result = if (withMac) {
                    val task = EsptouchTask(ssid, bssid, key, applicationContext)
                    task.setPackageBroadcast(false)
                    runClient({ task.interrupt() }) { task.executeForResult() }
                } else {
                    val params = EsptouchTaskParameter().apply { setBroadcast(false) }
                    val task = __EsptouchTask(applicationContext, TouchData(ssid), TouchData(ByteArray(0)),
                        TouchData(key), null, params)
                    runClient({ task.interrupt() }) { task.executeForResult() }
                }
                if (!local.same(clientRoute(activeWifi))) throw HotspotLink.Problem("Wi-Fi đã thay đổi.")
                val peer = if (result.isSuc) result.inetAddress as? Inet4Address else null
                return@work { finishAck(entry, false, local, peer) }
            }
        }
    }

    private fun <T> runClient(stop: () -> Unit, runTask: () -> T): T {
        cancelClient = stop
        try {
            if (Thread.currentThread().isInterrupted) {
                stop()
                throw InterruptedException()
            }
            return runTask()
        } finally {
            cancelClient = null
        }
    }

    private fun finishAck(entry: Entry, asHost: Boolean, local: HotspotRoute, peer: Inet4Address?) {
        if (peer == null || !local.peer(peer)) {
            if (!ip.text.isNullOrBlank()) ui.ip.helperText = "IP cũ · chưa được xác nhận lại"
            reject(entry, "Chưa nhận phản hồi hợp lệ. Kiểm tra máy in đã vào mạng chưa.")
            return
        }
        entry.add("Đã nhận ACK hợp lệ")
        val saved = PrinterProfile(noBackupFilesDir, asHost).save(local, peer)
        restored = peer.hostAddress
        ip.setText(restored)
        ui.ip.helperText = null
        val message = if (saved) "Đã nhận phản hồi và lưu IP máy in."
            else "Đã nhận IP nhưng chưa lưu được trên máy."
        ui.status.text = message
        entry.add(message)
    }

    private fun tcp(sendPrint: Boolean) {
        val entry = if (sendPrint) journal.start(Channel.PRINT, "In thử")
            else journal.start(Channel.CONNECTION, "Kiểm tra TCP 9100")
        val peer = PrinterInputs.ipv4(ip.text.toString().trim())
            ?: return reject(entry, "Nhập IPv4 hợp lệ của máy in.")
        val selected = route
        val current = link
        val asHost = hosting
        if (asHost && (selected == null || current == null))
            return reject(entry, "Chưa xác minh Hotspot.")
        if (sendPrint) ui.paper.visibility = View.GONE
        work(entry, "Đang kết nối TCP 9100…", isPrint = sendPrint) {
            val clientPath = if (asHost) null else {
                val network = networks.activeNetwork ?: throw HotspotLink.Problem("Không có mạng Wi-Fi.")
                val local = clientRoute(network)?.takeIf { it.peer(peer) }
                    ?: throw HotspotLink.Problem("IP máy in nằm ngoài mạng Wi-Fi.")
                PrinterTcp.ClientPath { socket, connected ->
                    if (!local.same(clientRoute(network)) || (connected && socket.localAddress != local.ip))
                        throw HotspotLink.Problem("Đường Wi-Fi đã thay đổi.")
                    if (!connected) network.bindSocket(socket)
                }
            }
            PrinterTcp.run(peer, current, selected, clientPath, sendPrint) { line -> entry.add(line) }
            return@work {
                if (sendPrint) {
                    ui.status.text = "Đã gửi bản in thử. Kiểm tra giấy ở máy in."
                    paperLog = entry
                    ui.paper.visibility = View.VISIBLE
                } else {
                    ui.status.text = "Kết nối TCP 9100 thành công."
                }
            }
        }
    }

    private fun paper(result: String) {
        paperLog?.add("Người dùng xác nhận · " + result)
        paperLog = null
        ui.paper.visibility = View.GONE
        ui.status.text = "Đã ghi nhật ký in · " + result
    }
}
