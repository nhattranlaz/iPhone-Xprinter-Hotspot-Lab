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

/** Foreground, owner-assisted OFF/ON comparison for the existing system hotspot. */
final class HotspotLink {
    static final class Problem extends IOException {
        Problem(String reason) { super(reason); }
    }

    private final ConnectivityManager connectivity;
    private final long recordedAt;
    private final List<HotspotRoute> off;

    HotspotLink(ConnectivityManager connectivity) throws IOException {
        this.connectivity = connectivity;
        off = snapshot();
        for (HotspotRoute link : off) {
            if (link.candidate()) throw new Problem("H01 · Hãy tắt Hotspot, chia sẻ USB và Bluetooth trước khi ghi nhận.");
        }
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
        HotspotRoute route = HotspotRoute.afterSwitch(off, snapshot(), SystemClock.elapsedRealtime() - recordedAt);
        if (route == null)
            throw new Problem("H05 · Không thấy một cổng Hotspot duy nhất hoặc đã quá 3 phút. Chưa gửi dữ liệu.");
        Thread.sleep(500);
        try (MulticastSocket probe = new MulticastSocket(null)) {
            pin(probe, route); // no packets or credentials in this check
        }
        return route;
    }

    void verify(HotspotRoute expected) throws IOException {
        if (expected == null || !expected.same(HotspotRoute.unique(snapshot())))
            throw new Problem("H06 · Đường mạng đã thay đổi. Đã dừng, hãy kiểm tra từ bước 1.");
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
