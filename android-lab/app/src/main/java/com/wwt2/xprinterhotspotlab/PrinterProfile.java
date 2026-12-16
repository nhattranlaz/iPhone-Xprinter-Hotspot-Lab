package com.wwt2.xprinterhotspotlab;

import java.io.File;
import java.io.IOException;
import java.net.Inet4Address;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.List;

/** Last ACK per mode. Only local IPv4, prefix, peer IP and port. A restored IP is a hint only. */
final class PrinterProfile {
    private final File file;

    PrinterProfile(File localDir, boolean host) {
        file = new File(localDir, host ? "last-host-ip" : "last-client-ip");
    }

    private static String scope(HotspotRoute r) {
        return r.ip.getHostAddress() + "/" + r.prefix;
    }

    synchronized boolean save(HotspotRoute route, Inet4Address peer) {
        if (route == null || !route.peer(peer)) return false;
        File tmp = new File(file.getPath() + ".tmp");
        try {
            String record = scope(route) + "\n" + peer.getHostAddress() + "\n9100\n";
            Files.write(tmp.toPath(), record.getBytes(StandardCharsets.US_ASCII));
            Files.move(tmp.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE,
                    StandardCopyOption.REPLACE_EXISTING);
            return true;
        } catch (IOException | RuntimeException error) {
            return false;
        }
    }

    synchronized String restore(HotspotRoute route) {
        if (route == null) return null;
        try {
            if (!file.isFile() || file.length() > 64) return null;
            List<String> lines = Files.readAllLines(file.toPath(), StandardCharsets.US_ASCII);
            if (lines.size() != 3 || !scope(route).equals(lines.get(0)) || !"9100".equals(lines.get(2)))
                return null;
            Inet4Address peer = PrinterInputs.ipv4(lines.get(1));
            return route.peer(peer) ? peer.getHostAddress() : null;
        } catch (IOException | RuntimeException error) {
            return null;
        }
    }
}
