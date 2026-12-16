// Load the production HotspotRoute.java without its package declaration first.
// JShell fixtures use byte addresses only. No sockets, DNS, devices or credentials.
import java.net.*;
import java.util.*;

class RouteCases {
    private int checked;

    private void check(boolean ok, String label) {
        if (!ok) throw new AssertionError(label);
        checked++;
    }

    private static Inet4Address ip(int a, int b, int c, int d) throws UnknownHostException {
        return (Inet4Address) InetAddress.getByAddress(new byte[]{(byte)a, (byte)b, (byte)c, (byte)d});
    }

    private static HotspotRoute link(Inet4Address ip, int prefix) {
        return new HotspotRoute("local", 7, ip, prefix, true);
    }

    void run() throws Exception {
        Inet4Address host = ip(172, 23, 47, 97);
        Inet4Address peer = ip(172, 23, 47, 110);
        Inet4Address external = ip(10, 3, 0, 4);
        HotspotRoute ap = link(host, 28);
        HotspotRoute uplink = new HotspotRoute("managed", 4, external, 24, false);
        HotspotRoute other = new HotspotRoute("other", 8, ip(192, 168, 49, 9), 24, true);
        List<HotspotRoute> off = List.of(uplink);
        List<HotspotRoute> on = List.of(uplink, ap);

        check(HotspotRoute.afterSwitch(off, on, 1000) == ap, "one new private link");
        check(HotspotRoute.afterSwitch(off, on, 180000) == ap, "last valid millisecond");
        check(HotspotRoute.afterSwitch(off, on, 180001) == null, "expired evidence");
        check(HotspotRoute.afterSwitch(off, on, -1) == null, "clock moved backwards");
        check(HotspotRoute.afterSwitch(null, on, 1) == null, "missing OFF evidence");
        check(HotspotRoute.afterSwitch(off, off, 1) == null, "only managed links");
        check(HotspotRoute.afterSwitch(off, List.of(), 1) == null, "no interfaces");
        check(HotspotRoute.afterSwitch(on, on, 1) == null, "unchanged route");
        check(HotspotRoute.afterSwitch(List.of(other), on, 1) == null, "ambiguous baseline");
        HotspotRoute reused = new HotspotRoute("old", 3, host, 24, false);
        check(HotspotRoute.afterSwitch(List.of(reused), on, 1) == null, "address reused after switch");
        check(HotspotRoute.afterSwitch(off, List.of(ap, other), 1) == null, "two new candidates");
        check(HotspotRoute.unique(List.of(ap, reused)) == null, "same address on another link");
        check(HotspotRoute.unique(List.of(ap, new HotspotRoute("parent", 5, ip(172, 23, 47, 1), 24, false))) == null, "overlap wider");
        check(HotspotRoute.unique(List.of(ap, new HotspotRoute("child", 5, peer, 30, false))) == null, "overlap narrower");
        check(HotspotRoute.unique(List.of(ap, new HotspotRoute("local", 7, external, 24, false))) == null, "two IPv4s on one index");
        check(HotspotRoute.unique(List.of(ap, new HotspotRoute("next", 5, ip(172, 23, 47, 113), 28, false))) == ap, "adjacent subnet");
        check(HotspotRoute.unique(List.of(ap, new HotspotRoute("zero", 5, external, 0, false))) == null, "unknown competing prefix");

        check(!link(ip(0, 0, 0, 0), 24).candidate(), "unspecified");
        check(!link(ip(127, 0, 0, 1), 8).candidate(), "loopback");
        check(!link(ip(169, 254, 7, 1), 16).candidate(), "link local");
        check(!link(ip(203, 0, 113, 1), 24).candidate(), "non-private");
        check(!link(ip(172, 23, 47, 96), 28).candidate(), "network");
        check(!link(ip(172, 23, 47, 111), 28).candidate(), "broadcast");
        check(!link(host, 31).candidate(), "point-to-point");
        check(!link(host, 32).candidate(), "host-only");
        check(!link(host, 0).candidate(), "zero prefix");
        check(!new HotspotRoute("", 7, host, 28, true).candidate(), "unidentified");
        check(!new HotspotRoute("local", 0, host, 28, true).candidate(), "missing index");

        check(ap.same(link(host, 28)), "same route after refresh");
        check(!ap.same(null), "route removed");
        check(!ap.same(new HotspotRoute("changed", 7, host, 28, true)), "interface renamed");
        check(!ap.same(new HotspotRoute("local", 8, host, 28, true)), "index changed");
        check(!ap.same(link(peer, 28)), "IPv4 changed");
        check(!ap.same(link(host, 24)), "network size changed");
        check(!ap.same(new HotspotRoute("local", 7, host, 28, false)), "eligibility lost");

        check(ap.peer(peer), "on-link peer");
        check(!ap.peer(null), "missing peer");
        check(!ap.peer(InetAddress.getByAddress(new byte[16])), "IPv6");
        check(!ap.peer(host), "self");
        check(!ap.peer(ip(172, 23, 47, 96)), "network cannot be peer");
        check(!ap.peer(ip(172, 23, 47, 111)), "broadcast cannot be peer");
        check(!ap.peer(ip(172, 23, 47, 113)), "adjacent subnet cannot be peer");
        check(!uplink.peer(ip(10, 3, 0, 5)), "ineligible interface");

        byte[] packet = {27, 2, 3, 4, 5, 6, 7, (byte)172, 23, 47, 110, 0};
        check(ap.ack(packet, 11, peer, 27), "valid reply in a larger receive buffer");
        check(!ap.ack(packet, 12, peer, 27), "oversized datagram");
        check(!ap.ack(packet, 10, peer, 27), "short datagram");
        check(!ap.ack(Arrays.copyOf(packet, 10), 11, peer, 27), "truncated buffer");
        check(!ap.ack(packet, 11, peer, 26), "wrong marker");
        check(!ap.ack(packet, 11, null, 27), "no sender");
        check(!ap.ack(packet, 11, ip(172, 23, 47, 100), 27), "embedded IP differs");
        packet[10] = 97;
        check(!ap.ack(packet, 11, host, 27), "self reply");
        packet[10] = 113;
        check(!ap.ack(packet, 11, ip(172, 23, 47, 113), 27), "off-link sender with matching payload");
        packet[10] = 110;
        packet[1] = 3;
        check(!ap.ack(packet, 11, peer, 27), "group MAC");
        Arrays.fill(packet, 1, 7, (byte)0);
        check(!ap.ack(packet, 11, peer, 27), "zero MAC");

        System.out.println("HotspotRoute PASS " + checked);
    }
}
new RouteCases().run();
