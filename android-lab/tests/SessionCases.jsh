class SessionCases {
    int checked;
    void check(boolean ok, String what) {
        if (!ok) throw new AssertionError(what);
        checked++;
    }
    void runCase(String scenario, String expected) throws Exception {
        Fake.reset();
        HotspotLink link = new HotspotLink(new ConnectivityManager());
        Fake.initial = false;
        Fake.overlap = scenario.equals("many");
        Fake.vpn = scenario.equals("vpn");
        Fake.badPin = scenario.equals("pin");
        Fake.giveAck = scenario.equals("ok") || scenario.equals("badAck");
        Fake.wrongSource = scenario.equals("badAck");
        Fake.change = scenario.equals("lost");
        Fake.failedSend = scenario.equals("send");
        Fake.cancel = scenario.equals("cancel");
        String result = null;
        byte[] name = {1, 2}, key = {1,2,3,4,5,6,7,8};
        HotspotRoute route = null;
        try {
            route = link.identify();
            Fake.ms = 0;
            if (scenario.equals("stale")) Fake.initial = true;
            result = new HostProvisioner(new WifiManager(), link, route, s -> {}).run(name, key);
        } catch (HotspotLink.Problem e) {
            check(!e.getMessage().contains("DO NOT EXPOSE"), "raw exception message");
            result = e.getMessage().substring(0, 3);
        } catch (InterruptedException e) {
            result = "cancelled";
        }
        check(Objects.equals(expected, result), scenario + " returned " + result);
        check(Fake.acquired == Fake.released, scenario + " lock leaked");
        if (List.of("vpn","many","pin","stale","send").contains(scenario))
            check(Fake.packets == 0, scenario + " must not send");
        if (Fake.acquired > 0) {
            check(Fake.closed == 3, scenario + " sockets");
            check(Arrays.equals(name, new byte[2]) && Arrays.equals(key, new byte[8]), "clear bytes");
        }
        if (scenario.equals("lost")) check(Fake.lastTx < 300, "bounded route recheck");
        if (scenario.equals("cancel")) check(Fake.packets == 1, "stop immediately");
        if (scenario.equals("ok")) check(Fake.firstData >= 2000 && Fake.ms >= 2400, "premature ACK");
        if (expected == null) check(Fake.lastTx < 45000 && Fake.ms >= 60000 && Fake.ms < 60200, "timeout");
    }
    void run() throws Exception {
        runCase("ok","10.9.8.12");
        runCase("vpn","H03");
        runCase("many","H05");
        runCase("pin","H07");
        runCase("stale","H06");
        runCase("lost","H06");
        runCase("send","H11");
        runCase("cancel","cancelled");
        runCase("badAck",null);
        runCase("timeout",null);
        System.out.println("HotspotSession PASS " + checked);
    }
}
new SessionCases().run();
