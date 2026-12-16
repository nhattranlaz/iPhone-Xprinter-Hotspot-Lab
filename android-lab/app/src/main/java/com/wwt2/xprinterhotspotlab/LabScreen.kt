package com.wwt2.xprinterhotspotlab

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Typeface
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.widget.*
import androidx.appcompat.app.AlertDialog
import com.google.android.material.textfield.TextInputEditText
import com.google.android.material.textfield.TextInputLayout

/** One scrollable form. Logs are independent of the connection and never initiate work. */
internal class LabScreen(private val activity: Activity) {
    private fun dp(n: Int) = (n * activity.resources.displayMetrics.density).toInt()
    private val column = LinearLayout(activity).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(16), dp(10), dp(16), dp(24))
    }
    private fun <T : View> add(view: T): T = view.also { column.addView(it) }
    private fun row(vararg items: View) = add(LinearLayout(activity).apply {
        items.forEach { addView(it, LinearLayout.LayoutParams(0, -2, 1f)) }
    })
    private fun label(title: String, size: Float = 14f) = TextView(activity).apply {
        text = title
        textSize = size
        if (size >= 17) setTypeface(null, Typeface.BOLD)
        setPadding(dp(4), dp(6), dp(4), dp(5))
    }
    private fun button(title: String, light: Boolean = false) =
        Button(activity, null, if (light) android.R.attr.borderlessButtonStyle else android.R.attr.buttonStyle).apply {
            text = title
            setAllCaps(false)
            minHeight = dp(48)
            setPadding(dp(6), 0, dp(6), 0)
        }
    private fun field(title: String, secret: Boolean = false) = TextInputLayout(activity).apply {
        boxBackgroundMode = TextInputLayout.BOX_BACKGROUND_OUTLINE
        hint = title
        addView(TextInputEditText(context).apply {
            setSingleLine()
            inputType = InputType.TYPE_CLASS_TEXT or (if (secret)
                InputType.TYPE_TEXT_VARIATION_PASSWORD else InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS)
            isSaveEnabled = false
            importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
        }, LinearLayout.LayoutParams(-1, -2))
        if (secret) endIconMode = TextInputLayout.END_ICON_PASSWORD_TOGGLE
        setPadding(0, dp(3), 0, dp(2))
    }

    val connections = button("Nhật ký kết nối", true)
    val prints = button("Nhật ký in", true)
    val host = RadioButton(activity).apply { id = View.generateViewId(); text = "Phát Hotspot" }
    val client = RadioButton(activity).apply { id = View.generateViewId(); text = "Dùng Wi-Fi" }
    val modes = RadioGroup(activity).apply {
        orientation = RadioGroup.HORIZONTAL
        addView(host, RadioGroup.LayoutParams(0, -2, 1f))
        addView(client, RadioGroup.LayoutParams(0, -2, 1f))
    }
    val network = label("")
    val refresh = button("Kiểm tra lại", true)
    val ssid = field("Tên Wi-Fi (SSID)")
    val password = field("Mật khẩu Wi-Fi", true)
    val sendBssid = CheckBox(activity).apply { text = "Gửi BSSID" }
    val bssid = field("BSSID của điểm phát").apply { visibility = View.GONE }
    val configure = button("Cấp Wi-Fi cho máy in")
    val stop = button("Dừng", true)
    val status = label("").apply { setTextIsSelectable(true) }
    val ip = field("IP máy in")
    val test = button("Kiểm tra TCP")
    val print = button("In thử")
    val paperYes = button("Đã ra giấy", true)
    val paperNo = button("Chưa ra giấy", true)
    val paper: LinearLayout
    init {
        add(label("Xprinter  ·  0.11", 20f))
        row(connections, prints)
        add(modes)
        add(LinearLayout(activity).apply {
            gravity = Gravity.CENTER_VERTICAL
            addView(network, LinearLayout.LayoutParams(0, -2, 1f))
            addView(refresh)
        })
        add(ssid)
        add(password)
        add(sendBssid)
        add(bssid)
        sendBssid.setOnCheckedChangeListener { _, enabled ->
            bssid.visibility = if (enabled) View.VISIBLE else View.GONE
        }
        add(configure)
        add(stop).visibility = View.GONE
        add(status)
        add(ip)
        row(test, print)
        paper = row(paperYes, paperNo).apply { visibility = View.GONE }
        activity.setContentView(ScrollView(activity).apply { addView(column) })
    }

    fun showLog(title: String, read: () -> String, clearLog: () -> Boolean) {
        val lines = label("", 13f).apply {
            setTextIsSelectable(true)
            setPadding(dp(16), dp(6), dp(16), dp(6))
        }
        val dialog = AlertDialog.Builder(activity).setTitle(title)
            .setView(ScrollView(activity).apply { addView(lines) })
            .setNegativeButton("Đóng", null).setNeutralButton("Xóa", null)
            .setPositiveButton("Sao chép", null).create()
        fun toast(text: String) = Toast.makeText(activity, text, Toast.LENGTH_SHORT).show()
        fun reload() {
            val value = read()
            lines.text = value.ifEmpty { "Chưa có nhật ký." }
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled = value.isNotEmpty()
            dialog.getButton(AlertDialog.BUTTON_NEUTRAL).isEnabled = value.isNotEmpty()
        }
        dialog.show()
        reload()
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
            val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText(title, lines.text.toString()))
            toast("Đã sao chép nhật ký")
        }
        dialog.getButton(AlertDialog.BUTTON_NEUTRAL).setOnClickListener {
            AlertDialog.Builder(activity).setTitle("Xóa $title?")
                .setNegativeButton("Hủy", null).setPositiveButton("Xóa") { _, _ ->
                    if (!clearLog()) toast("Không thể xóa nhật ký")
                    reload()
                }.show()
        }
    }
}
