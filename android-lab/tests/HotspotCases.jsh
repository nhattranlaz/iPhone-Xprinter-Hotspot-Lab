import java.nio.charset.StandardCharsets;

class HotspotCases {
    int checks;
    void check(boolean ok, String label) {
        if (!ok) throw new AssertionError(label);
        checks++;
    }
    HotspotLink existing(String prefix, Supplier<String> system, boolean overlap) throws IOException {
        Fake.reset();
        Fake.initial = false;
        Fake.nicPrefix = prefix;
        Fake.overlap = overlap;
        return new HotspotLink(new ConnectivityManager(), system);
    }
    void refused(String prefix, Supplier<String> system, boolean overlap) throws Exception {
        HotspotLink link = existing(prefix, system, overlap);
        try {
            link.identify();
            throw new AssertionError("Unexpected route " + prefix);
        } catch (HotspotLink.Problem e) {
            check(e.getMessage().startsWith("H05"), "wrong route error");
        }
        check(Fake.packets == 0 && Fake.acquired == 0, "rejected route sent data");
    }
    void attempt(String test, byte[] mac, String failure) throws Exception {
        HotspotLink link = existing("ap", () ->
            test.equals("changed") && Fake.packets > 0 ? "ap3" : "ap7", false);
        HotspotRoute route = link.identify();
        check(!link.needsConfirmation() && !link.observedOff(), "API 36 already on");
        check(Fake.packets == 0 && Fake.closed == 1, "passive selection");
        Fake.expectedBssid = mac.clone();
        Fake.giveAck = !test.equals("none");
        Fake.wrongSource = test.equals("badReply");
        Fake.failedSend = test.equals("send");
        Fake.badLength = test.equals("length");
        byte[] ssid = "Máy thử".getBytes(StandardCharsets.UTF_8);
        byte[] password = "private-test".getBytes(StandardCharsets.UTF_8);
        List<String> log = new ArrayList<>();
        String result = null;
        try {
            result = new HostProvisioner(new WifiManager(), link, route, log::add).run(ssid, password, mac);
            check(failure == null, test + " missing failure");
        } catch (HotspotLink.Problem e) {
            check(failure != null && e.getMessage().startsWith(failure), test + " " + e.getMessage());
            check(!e.getMessage().contains("DO NOT EXPOSE"), "exception text");
        }
        check(Arrays.equals(ssid,new byte[ssid.length]) && Arrays.equals(password,new byte[password.length])
            && Arrays.equals(mac,new byte[mac.length]), "credential cleanup");
        check(Fake.acquired == Fake.released && Fake.closed == 1 + 2 * Fake.acquired, "cleanup");
        String text = String.join(" ",log);
        check(!text.contains("Máy thử") && !text.contains("private-test") && !text.contains("DO NOT EXPOSE")
            && !text.contains("10.9.8.") && !text.contains("02:09:08") && !text.contains("ap7"), "private log token");
        String summary = log.get(log.size()-1);
        String prefix = "UDP · Gửi " + Fake.packets + " · Nhận " + Fake.replies + " · Quá sớm ";
        check(summary.startsWith(prefix), "wrong send / receive counters");
        String[] rest = summary.substring(prefix.length()).split(" · Không hợp lệ ");
        int early = Integer.parseInt(rest[0]), invalid = Integer.parseInt(rest[1]);
        boolean accepted = test.equals("omit") || test.equals("include");
        check(early + invalid + (accepted ? 1 : 0) == Fake.replies, "reply accounting");
        check(accepted ? "10.9.8.12".equals(result) : result == null, "accepted reply");
        if (accepted) {
            check(Fake.dataPackets == 3 * (Fake.marker + mac.length), "one full cycle");
            check(early > 0 && invalid == 0 && text.contains("18266"), "early counters and bind");
        } else if (test.equals("badReply")) {
            check(invalid > 0 && early > 0, "wrong sender not counted");
        } else if (test.equals("changed")) {
            check(Fake.packets > 0 && Fake.lastTx < 800, "route changed mid-flight");
        } else if (test.equals("none")) {
            check(Fake.packets > 0 && Fake.replies == 0, "no response");
        } else check(Fake.packets == 0, "error before first send");
    }
    void run() throws Exception {
        for (String prefix : List.of("wlan", "swlan", "ap", "ap_br_wlan", "softap")) {
            HotspotLink link = existing(prefix, null, false);
            check(link.identify().name.equals(prefix+"7") && link.needsConfirmation(), "require owner confirmation");
            check(!link.observedOff() && Fake.packets == 0, "no toggle or transmission");
        }
        for (String prefix : List.of("usb","rndis","bnep","rmnet","p2p","eth","cellular")) refused(prefix, null, false);
        refused("wlan", () -> null, false);
        refused("wlan", () -> "ap7", false);
        refused("wlan", () -> "wlan7", true);
        refused("ap", null, true);
        for (String prefix : List.of("wlan", "local-", "usb", "rndis", "bnep", "eth", "p2p")) {
            Fake.reset();
            Fake.nicPrefix = prefix;
            HotspotLink cold = new HotspotLink(new ConnectivityManager());
            check(cold.observedOff(), "automatic baseline");
            Fake.initial = false;
            boolean wifiCandidate = prefix.equals("wlan") || prefix.equals("local-");
            try {
                cold.identify();
                check(wifiCandidate && cold.needsConfirmation(), "transition must ask");
            } catch (HotspotLink.Problem e) {
                check(!wifiCandidate && e.getMessage().startsWith("H05"), "reject non-Wi-Fi");
            }
            check(Fake.packets == 0, "transition probe must not send");
        }
        byte[] valid = PrinterInputs.bssid("02:09:08:07:06:05");
        attempt("omit", new byte[0], null);
        attempt("include", valid.clone(), null);
        attempt("length", valid.clone(), "H10");
        attempt("malformed", new byte[3], "H00");
        attempt("placeholder", new byte[]{2,0,0,0,0,0}, "H00");
        attempt("changed", valid.clone(), "H06");
        attempt("badReply", valid.clone(), null);
        attempt("none", valid.clone(), null);
        attempt("send", new byte[0], "H11");
        System.out.println("ExistingHotspot PASS " + checks);
    }
}
new HotspotCases().run();
