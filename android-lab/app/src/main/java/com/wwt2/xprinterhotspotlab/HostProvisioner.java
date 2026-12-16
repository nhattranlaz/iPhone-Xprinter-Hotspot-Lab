package com.wwt2.xprinterhotspotlab;

import android.net.wifi.WifiManager;
import android.os.SystemClock;

import com.espressif.iot.esptouch.protocol.EsptouchGenerator;
import com.espressif.iot.esptouch.task.EsptouchTaskParameter;

import java.io.IOException;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.MulticastSocket;
import java.net.SocketTimeoutException;
import java.util.Arrays;
import java.util.function.Consumer;

/** One foreground V1 session. Reuse Run 11's generator but supply the verified AP address. */
final class HostProvisioner {
    private final WifiManager wifi;
    private final HotspotLink link;
    private final HotspotRoute route;
    private final Consumer<String> progress;
    private final EsptouchTaskParameter params = new EsptouchTaskParameter();
    private int sent, received, early, invalid;
    private String stage = "H06 · Kiểm tra đường mạng";

    HostProvisioner(WifiManager wifi, HotspotLink link, HotspotRoute route, Consumer<String> progress) {
        this.wifi = wifi;
        this.link = link;
        this.route = route;
        this.progress = progress;
        params.setBroadcast(false);
    }

    private static void checkActive() throws InterruptedException {
        if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
    }

    String run(byte[] ssid, byte[] password) throws InterruptedException, HotspotLink.Problem {
        return run(ssid, password, new byte[0]);
    }

    String run(byte[] ssid, byte[] password, byte[] apBssid) throws InterruptedException, HotspotLink.Problem {
        try {
            checkActive();
            if (!PrinterInputs.validBssid(apBssid))
                throw new HotspotLink.Problem("H00 · BSSID không hợp lệ.");
            link.verify(route);
            stage = "H08 · Mở cổng phản hồi";
            WifiManager.MulticastLock lock = wifi.createMulticastLock("Xprinter-Host-V1");
            lock.setReferenceCounted(false);
            lock.acquire();
            try (DatagramSocket rx = new DatagramSocket(null);
                 MulticastSocket tx = new MulticastSocket(null)) {
                // Broadcast replies may not reach a listener bound to a unicast IP.
                rx.setReuseAddress(false);
                rx.bind(new InetSocketAddress(params.getPortListening()));
                rx.setBroadcast(true);
                stage = "H09 · Chọn cổng gửi Hotspot";
                link.pin(tx, route);
                checkActive();
                progress.accept("Đã mở UDP 18266 và chọn đường gửi Hotspot");
                stage = "H10 · Tạo dữ liệu ESP-Touch";
                EsptouchGenerator generator = new EsptouchGenerator(ssid, apBssid, password, route.ip, null);
                int marker = 9 + ssid.length + password.length;
                byte[][] data = generator.getDCBytes2();
                if (data.length != (marker + apBssid.length) * 3) throw new HotspotLink.Problem("H10 · Độ dài dữ liệu không hợp lệ.");
                return exchange(tx, rx, generator.getGCBytes2(), data, marker);
            } finally {
                if (lock.isHeld()) lock.release();
            }
        } catch (HotspotLink.Problem problem) {
            throw problem;
        } catch (IOException | RuntimeException error) {
            throw new HotspotLink.Problem(stage + " (" + error.getClass().getSimpleName() + "). Đã dừng.");
        } finally {
            Arrays.fill(ssid, (byte) 0);
            Arrays.fill(password, (byte) 0);
            Arrays.fill(apBssid, (byte) 0);
            progress.accept("UDP · Gửi " + sent + " · Nhận " + received +
                    " · Quá sớm " + early + " · Không hợp lệ " + invalid);
        }
    }

    private String exchange(MulticastSocket tx, DatagramSocket rx, byte[][] guide, byte[][] data,
                            int marker) throws IOException, InterruptedException {
        // A twelfth byte lets us reject oversized replies instead of accepting a truncated prefix.
        byte[] reply = new byte[12];
        DatagramPacket packet = new DatagramPacket(reply, reply.length);
        long start = SystemClock.elapsedRealtime();
        long stop = start + params.getWaitUdpSendingMillisecond();
        long deadline = start + params.getWaitUdpTotalMillisecond();
        long nextCheck = start;
        int cursor = 0;
        boolean sentCycle = false, listeningOnly = false;
        rx.setSoTimeout(1);
        progress.accept("Đang cấp Wi-Fi qua Hotspot…");
        while (SystemClock.elapsedRealtime() < deadline) {
            checkActive();
            long now = SystemClock.elapsedRealtime();
            if (now >= nextCheck) {
                stage = "H07 · Xác minh lại Hotspot";
                link.verifyPinned(tx, route);
                nextCheck = now + 250;
            }
            long elapsed = SystemClock.elapsedRealtime() - start;
            if (elapsed < params.getWaitUdpSendingMillisecond()) {
                boolean guiding = elapsed % params.getTimeoutTotalCodeMillisecond() <
                        params.getTimeoutGuideCodeMillisecond();
                byte[][] frames = guiding ? guide : data;
                int count = guiding ? guide.length : 3;
                stage = "H11 · Gửi qua Hotspot";
                InetAddress destination = InetAddress.getByName(params.getTargetHostname());
                for (int i = 0; i < count; i++) {
                    checkActive();
                    if (SystemClock.elapsedRealtime() >= stop) break;
                    byte[] frame = frames[guiding ? i : cursor];
                    tx.send(new DatagramPacket(frame, frame.length, destination, params.getTargetPort()));
                    sent++;
                    if (!guiding) {
                        cursor = (cursor + 1) % data.length;
                        if (cursor == 0) sentCycle = true;
                    }
                    Thread.sleep(guiding ? params.getIntervalGuideCodeMillisecond()
                            : params.getIntervalDataCodeMillisecond());
                }
            } else if (!listeningOnly) {
                listeningOnly = true;
                rx.setSoTimeout(100);
                progress.accept("Đã hết thời gian gửi. Đang chờ máy in phản hồi…");
            }
            stage = "H12 · Nhận phản hồi";
            packet.setLength(reply.length);
            try {
                rx.receive(packet);
            } catch (SocketTimeoutException empty) {
                continue;
            }
            checkActive();
            received++;
            if (!sentCycle) {
                early++;
                continue;
            }
            if (packet.getPort() > 0 && SystemClock.elapsedRealtime() < deadline &&
                    route.ack(reply, packet.getLength(), packet.getAddress(), marker)) {
                link.verifyPinned(tx, route);
                return packet.getAddress().getHostAddress();
            }
            invalid++;
        }
        link.verifyPinned(tx, route);
        return null;
    }
}
