package com.wwt2.xprinterhotspotlab

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Bundle
import android.text.InputType
import android.view.View
import android.widget.*
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.location.LocationManagerCompat
import com.espressif.iot.esptouch.EsptouchTask
import com.espressif.iot.esptouch.protocol.TouchData
import com.espressif.iot.esptouch.task.EsptouchTaskParameter
import com.espressif.iot.esptouch.task.__EsptouchTask
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket

class MainActivity : AppCompatActivity() {
    private val wifi by lazy { applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager }
    private val networks by lazy { getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager }
    private lateinit var host: RadioButton
    private lateinit var client: RadioButton
    private lateinit var ssid: EditText
    private lateinit var password: EditText
    private lateinit var bssid: EditText
    private lateinit var omit: CheckBox
    private lateinit var ip: EditText
    private lateinit var note: TextView
    private lateinit var status: TextView
    private lateinit var record: Button
    private lateinit var identify: Button
    private lateinit var readWifi: Button
    private lateinit var configure: Button
    private lateinit var test: Button
    private lateinit var print: Button
    private lateinit var stop: Button
    private var link: HotspotLink? = null
    private var route: HotspotRoute? = null
    private var autoSsid: String? = null
    private var autoBssid: String? = null
    private var worker: Thread? = null
    private var cancelled = false
    private var confirm: AlertDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val scroll = ScrollView(this)
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(36, 42, 36, 60)
        }
        fun <T : View> add(v: T): T = v.also { panel.addView(it) }
        fun button(title: String, action: () -> Unit) = add(Button(this).apply {
            text = title
            setOnClickListener { action() }
        })
        fun field(title: String) = add(EditText(this).apply {
            hint = title
            setSingleLine()
            isSaveEnabled = false
            importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
        })
        add(TextView(this).apply { text = "Xprinter · 0.10-host"; textSize = 23f })
        val modes = add(RadioGroup(this))
        host = RadioButton(this).apply { id = View.generateViewId(); text = "Máy này phát Hotspot" }
        client = RadioButton(this).apply { id = View.generateViewId(); text = "Máy này kết nối Wi-Fi từ thiết bị khác" }
        modes.addView(host)
        modes.addView(client)
        note = add(TextView(this))
        record = button("1. Ghi nhận khi Hotspot đang tắt") { captureOff() }
        identify = button("2. Kiểm tra sau khi bật Hotspot") { checkHotspot() }
        readWifi = button("Đọc Wi-Fi hiện tại") { readClient(true) }
        status = add(TextView(this).apply { setTextIsSelectable(true); setPadding(0, 18, 0, 18) })
        ssid = field("Tên Wi-Fi (SSID)")
        password = field("Mật khẩu Wi-Fi").apply {
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        }
        bssid = field("BSSID thật")
        omit = add(CheckBox(this).apply { text = "Không gửi BSSID (A/B thử nghiệm)" })
        configure = button("Cấu hình máy in") { provision() }
        stop = button("Dừng thao tác") { cancelHost() }
        ip = field("IPv4 máy in")
        test = button("Test TCP 9100") { tcp(false) }
        print = button("In thử") { tcp(true) }
        scroll.addView(panel)
        setContentView(scroll)
        modes.setOnCheckedChangeListener { _, _ -> changeMode() }
        host.isChecked = true
    }

    private fun changeMode() {
        link = null
        route = null
        clearFields()
        omit.isChecked = host.isChecked
        note.text = if (host.isChecked)
            "Tắt Hotspot và các hình thức chia sẻ mạng khác, bấm bước 1. Chỉ bật Hotspot Wi-Fi 2,4 GHz trên máy này, quay lại bấm bước 2. Mode B không cần BSSID."
        else "Kết nối Wi-Fi router hoặc Hotspot của máy khác. Có thể nhập tay SSID và mật khẩu."
        status.text = ""
        refresh()
        if (client.isChecked) readClient(false)
    }

    private fun clearFields() {
        autoSsid = null
        autoBssid = null
        listOf(ssid, password, bssid, ip).forEach { it.text.clear() }
    }

    private fun refresh() {
        val idle = worker == null
        val hosting = host.isChecked
        val ready = idle && (!hosting || route != null)
        listOf(host, client).forEach { it.isEnabled = idle }
        listOf(record, identify).forEach { it.visibility = if (hosting) View.VISIBLE else View.GONE }
        listOf(readWifi, bssid, omit).forEach {
            it.visibility = if (hosting) View.GONE else View.VISIBLE
            it.isEnabled = idle
        }
        record.isEnabled = idle
        identify.isEnabled = idle && link != null && route == null
        listOf(ssid, password, configure, ip, test, print).forEach { it.isEnabled = ready }
        stop.visibility = if (hosting && !idle && !cancelled) View.VISIBLE else View.GONE
    }

    // Only the current foreground operation may update the UI. No automatic retry.
    private fun work(label: String, keepForTcp: Boolean = false, task: () -> (() -> Unit)) {
        if (worker != null) return
        val hosting = host.isChecked
        cancelled = false
        status.text = label
        val job = Thread {
            val done = try {
                task()
            } catch (e: Exception) {
                val reason = if (e is HotspotLink.Problem) e.message.orEmpty()
                    else label + " · " + e.javaClass.simpleName
                val failure: () -> Unit = {
                    if (hosting && (!keepForTcp || reason.startsWith("H0"))) {
                        route = null
                        clearFields()
                    }
                    status.text = reason
                }
                failure
            }
            runOnUiThread {
                if (!isDestroyed && !isFinishing) {
                    worker = null
                    if (!cancelled) done()
                    refresh()
                }
            }
        }
        worker = job
        refresh()
        job.start()
    }

    private fun captureOff() {
        route = null
        link = null
        clearFields()
        work("H01 · Đọc mạng khi Hotspot đang tắt") {
            val baseline = HotspotLink(networks)
            return@work {
                link = baseline
                status.text = "Đã ghi nhận. Bật riêng Hotspot Wi-Fi rồi bấm bước 2 trong 3 phút."
            }
        }
    }

    private fun checkHotspot() {
        val baseline = link ?: return
        work("H05 · Đang kiểm tra IP và cổng Hotspot") {
            val selected = baseline.identify()
            return@work {
                route = selected
                status.text = "Đã chọn ${selected.name} · ${selected.ip.hostAddress}/${selected.prefix}. " +
                    "Nhập đúng tên và mật khẩu Hotspot. Đưa máy in vào chế độ nhận Wi-Fi."
            }
        }
    }

    private fun cancelHost() {
        cancelled = true
        worker?.interrupt()
        link = null
        route = null
        clearFields()
        status.text = "Đã dừng. Không tự gửi lại. Kiểm tra từ bước 1 để tiếp tục."
        refresh()
    }

    override fun onPause() {
        confirm?.dismiss()
        if (host.isChecked && worker != null) cancelHost()
        // Idle users may open Settings to read the printer IP. Revalidate before each action.
        if (client.isChecked && worker == null) discardAutomaticFields()
        password.text.clear()
        super.onPause()
    }

    private fun discardAutomaticFields() {
        if (ssid.text.toString() == autoSsid) ssid.text.clear()
        if (bssid.text.toString() == autoBssid) bssid.text.clear()
        autoSsid = null
        autoBssid = null
    }

    @Suppress("DEPRECATION")
    private fun readClient(ask: Boolean) {
        if (!client.isChecked || worker != null) return
        discardAutomaticFields()
        if (ActivityCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                != PackageManager.PERMISSION_GRANTED) {
            if (ask) ActivityCompat.requestPermissions(this, arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 21)
            status.text = "Đọc tự động cần quyền vị trí chính xác. Có thể nhập tay."
            return
        }
        try {
            val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            if (!LocationManagerCompat.isLocationEnabled(manager)) {
                status.text = "Bật Vị trí để đọc tự động hoặc nhập tay."
                return
            }
            val info = wifi.connectionInfo
            val name = info?.ssid?.removeSurrounding("\"").orEmpty()
            val mac = info?.bssid.orEmpty()
            if (realMac(mac) && (ask || bssid.text.isEmpty())) {
                autoBssid = mac
                bssid.setText(mac)
            }
            if (name.isNotBlank() && name != "<unknown ssid>") {
                if (ask || ssid.text.isEmpty()) {
                    autoSsid = name
                    ssid.setText(name)
                }
                status.text = "Đã đọc tên mạng. Kiểm tra lại trước khi gửi."
            } else {
                status.text = "Không đọc được tên mạng. Hãy xác nhận tên bằng tay."
            }
        } catch (e: Exception) {
            status.text = "Đọc Wi-Fi · " + e.javaClass.simpleName
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 21) readClient(false)
    }

    private fun realMac(value: String) = value.matches(Regex("(?i)^([0-9a-f]{2}:){5}[0-9a-f]{2}$")) &&
        value != "02:00:00:00:00:00" && value != "00:00:00:00:00:00"

    private fun provision() {
        if (worker != null) return
        if (!host.isChecked) {
            configureClient()
            return
        }
        val current = link ?: return
        val selected = route ?: return
        confirm = AlertDialog.Builder(this)
            .setTitle("Cấp Wi-Fi từ Hotspot máy này?")
            .setMessage("Xác nhận chỉ Hotspot Wi-Fi đã được bật, IP ${selected.ip.hostAddress}. " +
                "ESP-Touch V1 phát thông tin Wi-Fi không mã hóa. Chỉ gửi trên mạng thử nghiệm tin cậy.")
            .setNegativeButton("Hủy", null)
            .setPositiveButton("Gửi một lần") { _, _ ->
                if (selected === route && current === link && worker == null) startHost(current, selected)
            }.show()
    }

    private fun startHost(current: HotspotLink, selected: HotspotRoute) {
        val name = ssid.text.toString().toByteArray(Charsets.UTF_8)
        val key = password.text.toString().toByteArray(Charsets.UTF_8)
        if (name.size !in 1..32 || key.size !in 8..63 || 0.toByte() in name || 0.toByte() in key) {
            name.fill(0)
            key.fill(0)
            status.text = "H00 · Kiểm tra tên Hotspot (1–32 byte) và mật khẩu (8–63 byte)."
            return
        }
        password.text.clear()
        ip.text.clear()
        work("Kiểm tra lại Hotspot") {
            val reply: String? = try {
                HostProvisioner(wifi, current, selected) { message ->
                    runOnUiThread { if (!cancelled && route === selected) status.text = message }
                }.run(name, key)
            } finally {
                name.fill(0)
                key.fill(0)
            }
            return@work {
                if (reply == null) {
                    status.text = "H13 · Không có phản hồi hợp lệ. Kiểm tra danh sách thiết bị Hotspot. " +
                        "Nếu có máy in, nhập IP để kiểm tra TCP."
                } else {
                    ip.setText(reply)
                    status.text = "Đã nhận phản hồi từ $reply. Xác nhận đúng máy in rồi kiểm tra TCP 9100."
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun configureClient() {
        val name = ssid.text.toString()
        val key = password.text.toString()
        val mac = bssid.text.toString().trim()
        val modeB = omit.isChecked
        if (name.isEmpty() || (!modeB && !realMac(mac))) {
            status.text = "Cần tên mạng và BSSID thật cho Mode A. Mode B chỉ cần tên mạng và mật khẩu."
            return
        }
        val mode = if (modeB) "MODE B" else "MODE A"
        password.text.clear()
        ip.text.clear()
        work("$mode · Cấp Wi-Fi qua mạng đang kết nối") {
            val active = networks.activeNetwork
            val caps = active?.let { networks.getNetworkCapabilities(it) }
            if (caps == null || !caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) {
                throw HotspotLink.Problem("Cần kết nối Wi-Fi từ thiết bị khác. Nếu máy này phát Hotspot, chọn chế độ đầu.")
            }
            val result = if (!modeB) {
                EsptouchTask(name, mac, key, applicationContext).apply { setPackageBroadcast(false) }.executeForResult()
            } else {
                val params = EsptouchTaskParameter().apply { setBroadcast(false) }
                __EsptouchTask(applicationContext, TouchData(name), TouchData(ByteArray(0)),
                    TouchData(key), null, params).executeForResult()
            }
            return@work {
                val address = result.inetAddress?.hostAddress.orEmpty()
                if (result.isSuc && address.isNotEmpty()) {
                    ip.setText(address)
                    status.text = "$mode · Đã nhận phản hồi từ $address. Hãy kiểm tra TCP."
                } else status.text = "$mode · ACK TIMEOUT. Kiểm tra máy in đã vào mạng chưa."
            }
        }
    }

    private fun tcp(sendPrint: Boolean) {
        val address = ip.text.toString().trim()
        if (!address.matches(Regex("[0-9]{1,3}([.][0-9]{1,3}){3}"))) {
            status.text = "Nhập IPv4 của máy in."
            return
        }
        val selected = route
        val current = link
        if (host.isChecked && (selected == null || current == null)) return
        work("TCP 9100 · Đang kết nối", keepForTcp = true) {
            val octets = address.split('.').map { it.toInt() }
            if (octets.any { it > 255 }) throw HotspotLink.Problem("IPv4 máy in không hợp lệ.")
            val peer = InetAddress.getByAddress(octets.map { it.toByte() }.toByteArray()) as Inet4Address
            Socket().use { socket ->
                if (selected != null && current != null) {
                    current.verify(selected)
                    if (!selected.peer(peer)) throw HotspotLink.Problem("IP máy in nằm ngoài mạng Hotspot.")
                    socket.bind(InetSocketAddress(selected.ip, 0))
                }
                if (Thread.currentThread().isInterrupted) throw InterruptedException()
                socket.connect(InetSocketAddress(peer, 9100), 2500)
                if (selected != null && current != null) {
                    current.verify(selected)
                    if (socket.localAddress != selected.ip) throw HotspotLink.Problem("TCP sai đường mạng.")
                }
                if (sendPrint && !Thread.currentThread().isInterrupted) {
                    socket.getOutputStream().apply {
                        write("\u001b@XPRINTER ROUTER LAB\nTCP 9100 PASS\n\n\n".toByteArray())
                        flush()
                    }
                }
            }
            return@work {
                status.text = if (sendPrint) "Đã gửi bản in thử. Kiểm tra giấy tại máy in."
                    else "Kết nối TCP 9100 thành công."
            }
        }
    }
}
