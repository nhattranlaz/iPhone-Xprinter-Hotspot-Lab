package com.wwt2.xprinterhotspotlab;

import java.io.IOException;
import java.io.OutputStream;
import java.net.Inet4Address;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.function.Consumer;

/** One explicit TCP test or one test slip. Socket completion cannot confirm paper. */
final class PrinterTcp {
    private PrinterTcp() {}

    interface ClientPath {
        void check(Socket socket, boolean connected) throws IOException;
    }

    static void run(Inet4Address peer, HotspotLink link, HotspotRoute route,
                    ClientPath client, boolean print, Consumer<String> log) throws IOException, InterruptedException {
        String stage = "Mở TCP";
        boolean writeStarted = false;
        try (Socket socket = new Socket()) {
            if ((link == null) != (route == null) || (client == null) == (link == null))
                throw new HotspotLink.Problem("Thiếu thông tin đường mạng Hotspot.");
            if (link != null) {
                stage = "Kiểm tra Hotspot";
                link.verify(route);
                if (!route.peer(peer)) throw new HotspotLink.Problem("IP máy in nằm ngoài mạng Hotspot.");
                stage = "Chọn đường TCP";
                socket.bind(new InetSocketAddress(route.ip, 0));
            } else {
                stage = "Chọn đường Wi-Fi";
                client.check(socket, false);
            }
            stage = "Kết nối TCP 9100";
            log.accept(stage + (link == null ? " · Wi-Fi" : " · Hotspot"));
            if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
            socket.connect(new InetSocketAddress(peer, 9100), 2500);
            if (link != null) {
                stage = "Xác minh đường TCP";
                link.verify(route);
                if (!route.ip.equals(socket.getLocalAddress()))
                    throw new HotspotLink.Problem("TCP sai đường mạng.");
            } else {
                stage = "Xác minh Wi-Fi";
                client.check(socket, true);
            }
            log.accept("Đã kết nối TCP 9100");
            if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
            if (print) {
                stage = "Mở luồng in";
                OutputStream output = socket.getOutputStream();
                byte[] slip = "\u001b@XPRINTER ROUTER LAB\nTCP 9100 PASS\n\n\n".getBytes(StandardCharsets.UTF_8);
                stage = "Ghi dữ liệu in";
                if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
                writeStarted = true;
                output.write(slip);
                log.accept("Đã ghi " + slip.length + " byte");
                stage = "Đẩy dữ liệu in";
                output.flush();
                log.accept("Đã đẩy dữ liệu (flush)");
            }
            stage = "Đóng TCP";
        } catch (IOException | InterruptedException | RuntimeException error) {
            String status = !print ? "" : writeStarted
                    ? " · Chưa rõ kết quả, kiểm tra giấy trước khi in lại"
                    : " · Chưa gửi dữ liệu in";
            log.accept(stage + " · " + error.getClass().getSimpleName() + errno(error) + status);
            throw error;
        }
        log.accept(print ? "Đã đóng TCP · Cần kiểm tra giấy" : "Đã đóng TCP");
    }

    // Read only the numeric public Android errno, never a message containing an address.
    private static String errno(Throwable error) {
        for (int i = 0; i < 4 && error != null; i++, error = error.getCause()) {
            if ("android.system.ErrnoException".equals(error.getClass().getName())) {
                try {
                    return " · errno=" + error.getClass().getField("errno").getInt(error);
                } catch (ReflectiveOperationException | SecurityException ignored) {
                    return "";
                }
            }
        }
        return "";
    }
}
