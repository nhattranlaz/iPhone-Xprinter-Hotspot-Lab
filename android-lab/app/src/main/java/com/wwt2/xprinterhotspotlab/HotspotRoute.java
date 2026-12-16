package com.wwt2.xprinterhotspotlab;

import java.net.Inet4Address;
import java.net.InetAddress;
import java.util.List;

/** Decisions on already observed local links. No DNS, network scans or assumed gateway. */
final class HotspotRoute {
    final String name;
    final int index, prefix;
    final Inet4Address ip;
    final boolean eligible;

    HotspotRoute(String name, int index, Inet4Address ip, int prefix, boolean eligible) {
        this.name = name;
        this.index = index;
        this.ip = ip;
        this.prefix = prefix;
        this.eligible = eligible;
    }

    private static int number(InetAddress ip) {
        byte[] b = ip.getAddress();
        return (b[0] << 24) | ((b[1] & 255) << 16) | ((b[2] & 255) << 8) | (b[3] & 255);
    }

    private static boolean usable(Inet4Address addr, int bits) {
        if (bits < 1 || bits > 30 || !addr.isSiteLocalAddress()) return false;
        int hostMask = -1 >>> bits;
        int host = number(addr) & hostMask;
        return host != 0 && host != hostMask;
    }

    boolean candidate() {
        return eligible && index > 0 && !name.isEmpty() && usable(ip, prefix);
    }

    boolean same(HotspotRoute other) {
        return other != null && name.equals(other.name) && index == other.index
                && ip.equals(other.ip) && prefix == other.prefix && eligible == other.eligible;
    }

    static HotspotRoute unique(List<HotspotRoute> links) {
        HotspotRoute chosen = null;
        for (HotspotRoute link : links) {
            if (!link.candidate()) continue;
            if (chosen != null) return null;
            chosen = link;
        }
        if (chosen == null) return null;
        for (HotspotRoute other : links) {
            if (other == chosen) continue;
            int bits = Math.min(chosen.prefix, other.prefix);
            if (bits <= 0 || other.index == chosen.index ||
                    (number(chosen.ip) >>> (32 - bits)) == (number(other.ip) >>> (32 - bits))) {
                return null;
            }
        }
        return chosen;
    }

    static HotspotRoute afterSwitch(List<HotspotRoute> off, List<HotspotRoute> on, long ageMs) {
        if (off == null || ageMs < 0 || ageMs > 180000) return null;
        HotspotRoute selected = unique(on);
        if (selected == null) return null;
        for (HotspotRoute old : off) {
            if (old.candidate() || old.ip.equals(selected.ip)) return null;
        }
        return selected;
    }

    boolean peer(InetAddress sender) {
        if (!(sender instanceof Inet4Address) || !candidate() || ip.equals(sender)) return false;
        return usable((Inet4Address) sender, prefix)
                && (number(ip) >>> (32 - prefix)) == (number(sender) >>> (32 - prefix));
    }

    boolean ack(byte[] bytes, int size, InetAddress sender, int marker) {
        if (size != 11 || bytes.length < size || (bytes[0] & 255) != marker ||
                !peer(sender) || (bytes[1] & 1) != 0) return false;
        int mac = 0;
        for (int i = 1; i <= 6; i++) mac |= bytes[i];
        if (mac == 0) return false;
        byte[] source = sender.getAddress();
        for (int i = 0; i < 4; i++) if (bytes[7 + i] != source[i]) return false;
        return true;
    }
}
