package com.wwt2.xprinterhotspotlab;

import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.UnknownHostException;

/** Parse literals locally. No DNS, synthesized BSSID or inferred gateway. */
final class PrinterInputs {
    static byte[] bssid(String value) {
        if (value == null || !value.matches("(?i)([0-9a-f]{2}:){5}[0-9a-f]{2}")) return null;
        byte[] bytes = new byte[6];
        for (int i = 0; i < 6; i++)
            bytes[i] = (byte) Integer.parseInt(value.substring(i * 3, i * 3 + 2), 16);
        return validBssid(bytes) ? bytes : null;
    }

    static boolean validBssid(byte[] mac) {
        if (mac == null) return false;
        if (mac.length == 0) return true;
        if (mac.length != 6 || (mac[0] & 1) != 0) return false;
        for (int i = 1; i < 6; i++) if (mac[i] != 0) return true;
        return mac[0] != 0 && mac[0] != 2;
    }

    static Inet4Address ipv4(String value) {
        if (value == null || !value.matches("[0-9]{1,3}([.][0-9]{1,3}){3}")) return null;
        byte[] data = new byte[4];
        String[] parts = value.split("[.]");
        for (int i = 0; i < 4; i++) {
            int octet = Integer.parseInt(parts[i]);
            if (octet > 255) return null;
            data[i] = (byte) octet;
        }
        try {
            return (Inet4Address) InetAddress.getByAddress(data);
        } catch (UnknownHostException impossible) {
            return null;
        }
    }
}
