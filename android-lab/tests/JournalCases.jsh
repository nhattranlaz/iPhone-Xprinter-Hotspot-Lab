class JournalCases {
    static final LabJournal.Channel net = LabJournal.Channel.CONNECTION, paper = LabJournal.Channel.PRINT;
    static final File dir = new File(System.getenv("JOURNAL_TMP"));
    static int count;
    static void check(boolean ok) {
        if (!ok) throw new AssertionError("Journal case " + (count + 1));
        count++;
    }
    static boolean saved(File file, String head) throws Exception {
        for (int i = 0; i < 200; i++) {
            if (file.exists() && Files.readAllLines(file.toPath()).get(0).endsWith(head)) return true;
            Thread.sleep(10);
        }
        return false;
    }
    static void exercise() throws Exception {
        var j = new LabJournal(dir);
        check(j.read(net).isEmpty() && j.read(paper).isEmpty());
        var task = j.start(net, "Kết nối");
        task.add("UDP 192.168.1.1 a2:3b:ad:00:ee:12 01-02-03-04-05-06 fe80::af%usb");
        task.add("SSID=privateName");
        task.add("WiFi:T:WPA;S:test;P:secret;;");
        task.add("Mật khẩu: testOnly");
        task.add("ACK\r\nexample");
        var rows = j.read(net).split("\n");
        check(rows.length == 6 && rows[0].endsWith("ACK  example"));
        check(rows[5].matches("[0-9]{2}/[0-9]{2} [0-9:]{8} #[0-9]+ [+][0-9]+ ms · Kết nối"));
        check(rows[5].split(" ")[2].equals(rows[0].split(" ")[2]));
        check(!j.read(net).matches("(?s).*(192\\.|a2:3b|01-02|fe80|privateName|secret|testOnly).*"));
        var print = j.start(paper, "In thử");
        check(!j.read(net).contains("In thử") && !j.read(paper).contains("Kết nối"));
        print.add("x".repeat(600));
        check(j.read(paper).split("\n")[0].length() < 260);
        var other = new LabJournal(dir);
        check(other.read(paper).equals(j.read(paper)));
        check(other.clear(net) && j.read(net).isEmpty() && !j.read(paper).isEmpty());
        var a = new Thread(() -> { for (int i=0; i<40; i++) other.start(net, "A"); });
        var b = new Thread(() -> { for (int i=0; i<40; i++) j.start(net, "B"); });
        a.start(); b.start(); a.join(); b.join();
        check(other.read(net).split("\n").length == 80);
        for (int i=0; i<300; i++) print.add("In " + i);
        var lines = j.read(paper).split("\n");
        check(lines.length == 240 && lines[0].endsWith("In 299") && lines[239].endsWith("In 60"));
        j.start(net, "old");
        check(other.clear(net) && other.read(net).isEmpty());
        check(saved(new File(dir, "lab-PRINT.log"), "In 299"));
        var invalidDir = new File(dir, "ordinaryFile");
        Files.createFile(invalidDir.toPath());
        var bad = new LabJournal(invalidDir);
        bad.start(net, "No directory");
        for (int i=0; i<200 && !bad.read(net).contains("Lỗi lưu"); i++) Thread.sleep(10);
        check(bad.read(net).contains("Lỗi lưu") && bad.read(net).contains("No directory"));
        check(!bad.clear(net));
        check(!new File(dir, "lab-CONNECTION.log").exists());
        System.out.println("Journal PASS " + count);
    }
    static void restart() throws Exception {
        var j = new LabJournal(dir);
        check(j.read(net).isEmpty());
        var lines = j.read(paper).split("\n");
        check(lines.length == 240 && lines[0].endsWith("In 299") && lines[239].endsWith("In 60"));
        check(j.clear(paper) && j.read(paper).isEmpty());
        check(!new File(dir, "lab-PRINT.log").exists());
        System.out.println("Restart PASS " + count);
    }
}
