package com.wwt2.xprinterhotspotlab;

import android.net.ConnectivityManager;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.SystemClock;

import java.io.IOException;
import java.net.Inet4Address;
import java.net.InetSocketAddress;
import java.net.InterfaceAddress;
import java.net.MulticastSocket;
import java.net.NetworkInterface;
import java.util.ArrayList;
import java.util.Enumeration;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.function.Supplier;

/** Observe an existing hotspot. A candidate alone never authorizes credential transfer. */
final class HotspotLink {
    static final class Problem extends IOException {
        Problem(String reason) { super(reason); }
    }

    private final ConnectivityManager connectivity;
    private final long recordedAt;
    private final List<HotspotRoute> off;

    private final Supplier<String> systemWifi;
    private boolean assisted;

    HotspotLink(ConnectivityManager connectivity) throws IOException {
        this(connectivity, null);
    }

    // The supplier is absent only on Android versions without a public tether interface callback.
    HotspotLink(ConnectivityManager connectivity, Supplier<String> systemWifi) throws IOException {
        this.systemWifi = systemWifi;
        this.connectivity = connectivity;
        List<HotspotRoute> initial = snapshot();
        off = initial.stream().anyMatch(HotspotRoute::candidate) ? null : initial;
        recordedAt = SystemClock.elapsedRealtime();
    }

    // Framework networks are exclusions. A Wi-Fi client Network is not proof of a tether interface.
    @SuppressWarnings("deprecation")
    private List<HotspotRoute> snapshot() throws IOException {
        Set<String> managed = new HashSet<>();
        for (Network network : connectivity.getAllNetworks()) {
            NetworkCapabilities caps = connectivity.getNetworkCapabilities(network);
            LinkProperties props = connectivity.getLinkProperties(network);
            if (caps == null || props == null || props.getInterfaceName() == null)
                throw new Problem("H02 · Android chưa cung cấp đủ thông tin đường mạng.");
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN))
                throw new Problem("H03 · Không thể xác minh Hotspot khi VPN đang hoạt động.");
            managed.add(props.getInterfaceName());
        }
        Enumeration<NetworkInterface> interfaces = NetworkInterface.getNetworkInterfaces();
        if (interfaces == null) throw new Problem("H04 · Không đọc được danh sách cổng mạng.");
        List<HotspotRoute> result = new ArrayList<>();
        while (interfaces.hasMoreElements()) {
            NetworkInterface nic = interfaces.nextElement();
            if (nic.isLoopback() || !nic.isUp()) continue;
            boolean eligible = !managed.contains(nic.getName()) && !nic.isPointToPoint()
                    && nic.supportsMulticast() && !nic.isVirtual();
            for (InterfaceAddress address : nic.getInterfaceAddresses()) {
                if (!(address.getAddress() instanceof Inet4Address)) continue;
                result.add(new HotspotRoute(nic.getName(), nic.getIndex(),
                        (Inet4Address) address.getAddress(), address.getNetworkPrefixLength(),
                        eligible && address.getBroadcast() != null));
            }
        }
        return result;
    }

    HotspotRoute identify() throws IOException, InterruptedException {
        List<HotspotRoute> live = snapshot();
        HotspotRoute route = HotspotRoute.unique(live);
        if (route == null)
            throw new Problem("H05 · Chưa xác định được một đường Hotspot duy nhất. Kiểm tra chia sẻ mạng.");
        if (systemWifi != null) {
            if (!route.name.equals(systemWifi.get()))
                throw new Problem("H05 · Android chưa xác nhận cổng Hotspot Wi-Fi.");
        } else if (off != null) {
            // Retain the transition evidence, reject known non-Wi-Fi tethers and require confirmation.
            if (route.name.matches("(?i)(usb|bnep|bt-pan|rndis|ncm|eth|p2p|rmnet|ccmni|tun|vpn).*"))
                throw new Problem("H05 · Cổng chia sẻ này không phải Wi-Fi.");
            assisted = true;
            if (HotspotRoute.afterSwitch(off, live, SystemClock.elapsedRealtime() - recordedAt) == null)
                throw new Problem("H05 · Dữ liệu mạng cũ đã hết hạn. Bấm kiểm tra lại.");
        } else {
            // Pre-36. Only present a stable candidate to the owner for explicit confirmation.
            // Never guess USB, Bluetooth, peer-to-peer, cellular or an arbitrary private interface.
            if (!route.name.matches("(?i)(wlan|swlan|ap|softap|wifi|ap_br_wlan|bridged_ap|br_ap)[0-9]+"))
                throw new Problem("H05 · Chưa nhận diện cổng Wi-Fi. Mở app trước khi bật Hotspot để xác minh.");
            assisted = true;
        }
        Thread.sleep(500);
        try (MulticastSocket probe = new MulticastSocket(null)) {
            pin(probe, route); // no packets or credentials in this check
        }
        return route;
    }

    boolean needsConfirmation() { return assisted; }
    boolean observedOff() { return off != null; }

    void verify(HotspotRoute expected) throws IOException {
        if (expected == null || !expected.same(HotspotRoute.unique(snapshot())) ||
                (systemWifi != null && !expected.name.equals(systemWifi.get())))
            throw new Problem("H06 · Đường mạng đã thay đổi. Hãy kiểm tra lại.");
    }

    void pin(MulticastSocket socket, HotspotRoute route) throws IOException {
        verify(route);
        NetworkInterface nic = NetworkInterface.getByName(route.name);
        if (nic == null || nic.getIndex() != route.index)
            throw new Problem("H06 · Hotspot đã thay đổi.");
        socket.setReuseAddress(false);
        socket.bind(new InetSocketAddress(route.ip, 0));
        socket.setNetworkInterface(nic);
        socket.setTimeToLive(1);
        verifyPinned(socket, route);
    }

    void verifyPinned(MulticastSocket socket, HotspotRoute route) throws IOException {
        verify(route);
        NetworkInterface nic = socket.getNetworkInterface();
        if (!route.ip.equals(socket.getLocalAddress()) || nic == null ||
                !route.name.equals(nic.getName()) || nic.getIndex() != route.index ||
                socket.getTimeToLive() != 1)
            throw new Problem("H07 · Không giữ được cổng gửi của Hotspot.");
    }
}
