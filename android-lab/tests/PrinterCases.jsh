// No DNS, real TCP, device, or credentials. PrinterTcp is loaded with a fake Socket.
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.function.Consumer;

class FakeSocket implements AutoCloseable {
    static String mode;
    static int opens, binds, connects, closes, writes, flushes;
    static byte[] sent;
    InetAddress local;
    FakeSocket() { opens++; }
    static void reset(String test) {
        mode = test;
        opens = binds = connects = closes = writes = flushes = 0;
        sent = null;
    }
    void bind(InetSocketAddress address) {
        binds++;
        local = address.getAddress();
        if (address.getPort() != 0 || !local.getHostAddress().equals("10.42.1.1")) throw new AssertionError("bind");
    }
    void connect(InetSocketAddress address, int timeout) throws IOException {
        connects++;
        if (address.getPort() != 9100 || timeout != 2500 ||
            !address.getAddress().getHostAddress().equals("10.42.1.2")) throw new AssertionError("connect");
        if (mode.equals("timeout")) throw new SocketTimeoutException("SECRET 10.42.1.2");
        if (mode.equals("cancel")) Thread.currentThread().interrupt();
    }
    InetAddress getLocalAddress() { return mode.equals("wrong") ? null : local; }
    OutputStream getOutputStream() throws IOException {
        if (mode.equals("stream")) throw new IOException("SECRET");
        return new OutputStream() {
            public void write(int value) { throw new AssertionError("fragmented"); }
            public void write(byte[] value) throws IOException {
                writes++;
                sent = value;
                if (mode.equals("write")) throw new IOException("SECRET");
            }
            public void flush() throws IOException {
                flushes++;
                if (mode.equals("flush")) throw new IOException("SECRET");
            }
        };
    }
    public void close() throws IOException {
        closes++;
        if (mode.equals("close")) throw new IOException("SECRET");
    }
}
class HotspotLink {
    static class Problem extends IOException {
        Problem(String text) { super(text); }
    }
    int checks;
    void verify(HotspotRoute route) throws IOException {
        if (++checks == 2 && FakeSocket.mode.equals("changed")) throw new Problem("SECRET");
    }
}
class PrinterCases {
    int checks;
    void check(boolean ok) {
        if (!ok) throw new AssertionError(FakeSocket.mode + " check " + (checks + 1));
        checks++;
    }
    void one(String mode, int connections, int writes, int flushes, String expected) throws Exception {
        FakeSocket.reset(mode);
        boolean client = mode.startsWith("client");
        boolean print = !mode.equals("probe");
        HotspotLink link = client ? null : new HotspotLink();
        Inet4Address ap = (Inet4Address)InetAddress.getByAddress(new byte[]{10,42,1,1});
        Inet4Address peer = (Inet4Address)InetAddress.getByAddress(new byte[]{10,42,1,2});
        HotspotRoute route = client || mode.equals("missing") ? null : new HotspotRoute("ap",1,ap,24,true);
        List<String> messages = new ArrayList<>();
        Exception failure = null;
        int[] calls = {0};
        PrinterTcp.ClientPath path = !client || mode.equals("clientMissing") ? null : (socket, connected) -> {
            check(connected == (calls[0]++ == 1));
            if (mode.equals("clientLost") && connected) throw new HotspotLink.Problem("SECRET");
        };
        try {
            PrinterTcp.run(mode.equals("self") ? ap : peer, link, route, path, print, messages::add);
        } catch (IOException | InterruptedException error) {
            failure = error;
        } finally {
            Thread.interrupted();
        }
        String log = String.join(" ", messages);
        check(FakeSocket.opens == 1 && FakeSocket.closes == 1);
        check(FakeSocket.binds == (client ? 0 : connections));
        check(FakeSocket.connects == connections && FakeSocket.writes == writes && FakeSocket.flushes == flushes);
        check((failure == null) == List.of("host", "client", "probe").contains(mode));
        check(log.contains(expected) && !log.contains("SECRET") && !log.contains("10.42") && !log.contains("XPRINTER"));
        if (writes != 0) {
            byte[] exact = "\033@XPRINTER ROUTER LAB\nTCP 9100 PASS\n\n\n".getBytes(StandardCharsets.UTF_8);
            check(Arrays.equals(FakeSocket.sent, exact));
            if (failure != null) check(log.contains("Chưa rõ"));
            else check(log.contains(exact.length + " byte") && log.contains("flush"));
        } else if (print) check(log.contains("Chưa gửi"));
        if (client) check(calls[0] == 2 * connections);
        if (!client && connections == 1 && !mode.equals("timeout")) check(link.checks == 2);
    }
    void run() throws Exception {
        one("host",1,1,1,"Cần kiểm tra giấy");
        one("client",1,1,1,"Wi-Fi");
        one("clientLost",1,0,0,"Xác minh Wi-Fi");
        one("clientMissing",0,0,0,"Problem");
        one("probe",1,0,0,"Đã đóng TCP");
        one("missing",0,0,0,"Problem");
        one("self",0,0,0,"Problem");
        one("timeout",1,0,0,"SocketTimeoutException");
        one("cancel",1,0,0,"InterruptedException");
        one("changed",1,0,0,"Xác minh");
        one("wrong",1,0,0,"Xác minh");
        one("stream",1,0,0,"Mở luồng");
        one("write",1,1,0,"Ghi dữ liệu in");
        one("flush",1,1,1,"Đẩy dữ liệu in");
        one("close",1,1,1,"Đóng TCP");
        System.out.println("PrinterTcp PASS " + checks);
    }
}
