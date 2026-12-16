// Test doubles for source-level JShell checks. No Android services or sockets are opened.
import java.util.*;
import java.util.function.*;
import java.io.*;
import java.net.InetAddress;
import java.net.Inet4Address;
import java.net.InetSocketAddress;
import java.net.SocketTimeoutException;
import java.net.DatagramPacket;

class Fake {
    static long ms, firstData, lastTx;
    static int packets, closed, acquired, released, ignored, cycles;
    static int dataPackets, replies;
    static String nicPrefix;
    static byte[] expectedBssid;
    static boolean badLength;
    static boolean initial, vpn, change, overlap, badPin, failedSend, giveAck, wrongSource, cancel;
    static byte[] ap = {10, 9, 8, 3}, client = {10, 9, 8, 12};
    static int marker;
    static String failure;
    static Inet4Address addr(byte[] ip) {
        try { return (Inet4Address)InetAddress.getByAddress(ip); }
        catch (Exception e) { throw new AssertionError(e); }
    }
    static void reset() {
        ms = firstData = lastTx = packets = closed = acquired = released = ignored = cycles = 0;
        initial = true;
        nicPrefix = "local-";
        expectedBssid = new byte[0];
        dataPackets = replies = 0;
        badLength = false;
        vpn = change = overlap = badPin = failedSend = giveAck = wrongSource = cancel = false;
        failure = null;
    }
    static void require(boolean ok) { if (!ok) throw new AssertionError("Unexpected transport"); }
}
class SystemClock { static long elapsedRealtime() { return Fake.ms; } }
class FakeClock {
    static void sleep(long time) throws InterruptedException {
        if (Fake.cancel && Fake.packets > 0) throw new InterruptedException();
        Fake.ms += time;
    }
}
class Network {}
class NetworkCapabilities {
    static final int TRANSPORT_VPN = 4;
    boolean hasTransport(int n) { return Fake.vpn; }
}
class LinkProperties { String getInterfaceName() { return "cell"; } }
class ConnectivityManager {
    Network[] getAllNetworks() { return new Network[]{new Network()}; }
    NetworkCapabilities getNetworkCapabilities(Network n) { return new NetworkCapabilities(); }
    LinkProperties getLinkProperties(Network n) { return new LinkProperties(); }
}
class InterfaceAddress {
    Inet4Address getAddress() { return Fake.addr(Fake.ap); }
    Inet4Address getBroadcast() { return Fake.addr(new byte[]{10,9,8,-1}); }
    short getNetworkPrefixLength() { return 24; }
}
class FakeNic {
    int id;
    FakeNic(int id) { this.id = id; }
    int getIndex() { return id; }
    String getName() { return Fake.nicPrefix + id; }
    boolean isLoopback() { return false; }
    boolean isUp() { return true; }
    boolean isPointToPoint() { return false; }
    boolean supportsMulticast() { return true; }
    boolean isVirtual() { return false; }
    List<InterfaceAddress> getInterfaceAddresses() { return List.of(new InterfaceAddress()); }
    static FakeNic getByName(String name) { return new FakeNic(7); }
    static Enumeration<FakeNic> getNetworkInterfaces() {
        List<FakeNic> n = new ArrayList<>();
        if (!Fake.initial && !(Fake.change && Fake.packets > 0)) n.add(new FakeNic(7));
        if (Fake.overlap) n.add(new FakeNic(9));
        return Collections.enumeration(n);
    }
}
class WifiManager {
    static class MulticastLock {
        boolean held;
        void setReferenceCounted(boolean b) {}
        void acquire() { held = true; Fake.acquired++; }
        void release() { held = false; Fake.released++; }
        boolean isHeld() { return held; }
    }
    MulticastLock createMulticastLock(String name) { return new MulticastLock(); }
}
class EsptouchTaskParameter {
    boolean mode;
    void setBroadcast(boolean b) { mode = !b; }
    String getTargetHostname() { Fake.require(mode); return "234.1.1.1"; }
    int getPortListening() { return 18266; }
    int getTargetPort() { return 7001; }
    int getWaitUdpSendingMillisecond() { return 45000; }
    int getWaitUdpTotalMillisecond() { return 60000; }
    int getTimeoutTotalCodeMillisecond() { return 6000; }
    int getTimeoutGuideCodeMillisecond() { return 2000; }
    int getIntervalGuideCodeMillisecond() { return 8; }
    int getIntervalDataCodeMillisecond() { return 8; }
}
class EsptouchGenerator {
    EsptouchGenerator(byte[] s, byte[] b, byte[] p, InetAddress ip, Object encryptor) {
        Fake.require(Arrays.equals(b, Fake.expectedBssid) && ip.equals(Fake.addr(Fake.ap)) && encryptor == null);
        Fake.marker = 9 + s.length + p.length;
    }
    byte[][] getGCBytes2() { return new byte[4][515]; }
    byte[][] getDCBytes2() {
        return new byte[(Fake.marker + (Fake.badLength ? 0 : Fake.expectedBssid.length)) * 3][101];
    }
}
class FakeTx implements AutoCloseable {
    FakeNic nic;
    InetAddress ip;
    int ttl;
    FakeTx(Object empty) {}
    void setReuseAddress(boolean b) { Fake.require(!b); }
    void bind(InetSocketAddress sa) { ip = sa.getAddress(); }
    void setNetworkInterface(FakeNic ni) { nic = ni; }
    void setTimeToLive(int n) { ttl = n; }
    int getTimeToLive() { return ttl; }
    InetAddress getLocalAddress() { return ip; }
    FakeNic getNetworkInterface() { return Fake.badPin ? null : nic; }
    void send(DatagramPacket packet) throws IOException {
        Fake.require(nic.getIndex() == 7 && ip.equals(Fake.addr(Fake.ap)) && ttl == 1);
        Fake.require(packet.getAddress().isMulticastAddress() && packet.getPort() == 7001);
        if (Fake.failedSend) throw new IOException("DO NOT EXPOSE");
        if (packet.getLength() == 101) Fake.dataPackets++;
        if (packet.getLength() == 101 && Fake.firstData == 0) Fake.firstData = Fake.ms;
        Fake.lastTx = Fake.ms;
        Fake.packets++;
    }
    public void close() { Fake.closed++; }
}
class FakeRx implements AutoCloseable {
    int timeout;
    FakeRx(Object empty) {}
    void setReuseAddress(boolean b) { Fake.require(!b); }
    void bind(InetSocketAddress sa) { Fake.require(sa.getPort() == 18266); }
    void setBroadcast(boolean b) {}
    void setSoTimeout(int n) { timeout = n; }
    void receive(DatagramPacket p) throws IOException {
        Fake.require(p.getLength() == 12);
        Fake.ms += timeout;
        if (!Fake.giveAck) throw new SocketTimeoutException();
        Fake.replies++;
        p.setLength(11);
        p.setPort(18266);
        p.setAddress(Fake.addr(Fake.client));
        p.getData()[0] = (byte)Fake.marker;
        p.getData()[1] = 2;
        System.arraycopy(Fake.wrongSource ? Fake.ap : Fake.client, 0, p.getData(), 7, 4);
    }
    public void close() { Fake.closed++; }
}
