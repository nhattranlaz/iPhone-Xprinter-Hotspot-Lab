class ProfileCases {
    static final File dir = new File(System.getenv("PROFILE_TMP"));
    static final PrinterProfile host = new PrinterProfile(dir, true);
    static final PrinterProfile client = new PrinterProfile(dir, false);
    static final HotspotRoute ap = route("192.168.7.1", 24);
    static final Inet4Address peer = PrinterInputs.ipv4("192.168.7.8");
    static final Inet4Address second = PrinterInputs.ipv4("192.168.7.9");
    static int count;

    static HotspotRoute route(String ip, int prefix) {
        return new HotspotRoute("fixture", 2, PrinterInputs.ipv4(ip), prefix, true);
    }
    static void check(boolean ok) {
        if (!ok) throw new AssertionError("Profile case " + (count + 1));
        count++;
    }
    static void inputs() {
        check(peer.getHostAddress().equals("192.168.7.8"));
        for (String literal : new String[]{null, "", "example.invalid", "127.1", "1.2.3.4.5",
                "-1.0.0.1", "192.168.7.256", "192.168.7.8 ", "::1", "1.2.3.4:9100"})
            check(PrinterInputs.ipv4(literal) == null);
        check(PrinterInputs.validBssid(new byte[0]));
        check(!PrinterInputs.validBssid(null));
        check(!PrinterInputs.validBssid(new byte[5]));
        check(!PrinterInputs.validBssid(new byte[7]));
        check(!PrinterInputs.validBssid(new byte[6]));
        check(Arrays.equals(PrinterInputs.bssid("02:aa:0B:01:02:FE"),
                new byte[]{2, (byte) 0xaa, 11, 1, 2, (byte) 0xfe}));
        for (String literal : new String[]{null, "", "02:00:00:00:00:00", "00:00:00:00:00:00",
                "01:22:33:44:55:66", "ff:ff:ff:ff:ff:ff", "02-11-22-33-44-55", "02:11:22:33:44",
                "0g:11:22:33:44:55", "02:11:22:33:44:55 "})
            check(PrinterInputs.bssid(literal) == null);
    }
    static void exercise() throws Exception {
        inputs();
        check(host.restore(ap) == null);
        check(host.save(ap, peer));
        check(peer.getHostAddress().equals(host.restore(ap)));
        check(client.restore(ap) == null);
        check(client.save(ap, second));
        check(second.getHostAddress().equals(client.restore(ap)));
        check(peer.getHostAddress().equals(host.restore(ap)));
        check(host.restore(route("192.168.7.2", 24)) == null);
        check(host.restore(route("192.168.7.1", 25)) == null);
        check(host.restore(route("192.168.8.1", 24)) == null);
        check(host.restore(null) == null);
        check(!host.save(null, peer));
        check(!host.save(ap, null));
        for (String target : new String[]{"192.168.7.1", "192.168.7.0", "192.168.7.255",
                "192.168.8.8", "127.0.0.1", "0.0.0.0", "224.0.0.1", "255.255.255.255"})
            check(!host.save(ap, PrinterInputs.ipv4(target)));
        check(peer.getHostAddress().equals(host.restore(ap)));
        // Block only the temporary write, so a failed save must preserve the previous ACK.
        var temporary = new File(dir, "last-host-ip.tmp").toPath();
        Files.createDirectory(temporary);
        check(!host.save(ap, second));
        check(peer.getHostAddress().equals(host.restore(ap)));
        Files.delete(temporary);
        check(host.save(ap, second));
        check(second.getHostAddress().equals(host.restore(ap)));
        check(host.save(ap, peer));
        System.out.println("Profile PASS " + count);
    }
    static void restart() throws Exception {
        check(peer.getHostAddress().equals(host.restore(ap)));
        check(second.getHostAddress().equals(client.restore(ap)));
        var path = new File(dir, "last-host-ip").toPath();
        String record = Files.readString(path);
        check(record.contains("\n192.168.7.8\n9100\n"));
        for (String changed : new String[]{record.replace("9100", "9191"), record + "extra\n",
                record.replace("192.168.7.8", "bad"), record.replace("192.168.7.8", "192.168.9.8"),
                record.replace("192.168.7.8", "192.168.7.1"), "x".repeat(65), ""}) {
            Files.writeString(path, changed);
            check(host.restore(ap) == null);
        }
        check(second.getHostAddress().equals(client.restore(ap)));
        System.out.println("Profile restart PASS " + count);
    }
}
