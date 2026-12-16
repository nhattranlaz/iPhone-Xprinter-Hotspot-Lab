class Cases {
    int count;
    int n;
    void check(boolean condition,String name){if(!condition)throw new AssertionError(name+" #"+count);count++;}
    void run(){
        Context c=new Context();
        var mgr = c.manager;
        ActiveHotspot a=new ActiveHotspot(c,()->n++);
        a.start();
        check(!a.supported()&&!a.ready()&&mgr.listener==null,"35");
        Build.VERSION.SDK_INT=36;
        mgr.reject=true;
        a.start();
        check(a.supported()&&!a.ready()&&mgr.listener==null,"36 reject");
        mgr.reject=false;
        a.start();
        check(a.supported()&&a.ready()&&mgr.listener!=null&&a.interfaceName()==null&&n==1,"36 empty");
        var old=mgr.listener;
        a.start();
        check(mgr.listener==old&&old.equals(old)&&old.hashCode()==System.identityHashCode(old)&&old.toString().equals("ActiveHotspot"),"identity");
        var usb=new TetheringInterface("usb",42,null);
        var hotspot=new TetheringInterface("wlan1",11,new SoftApConfiguration("TEST","04:33:44:55:66:77"));
        var two=new TetheringInterface("wlan2",11,null);
        old.onTetheredInterfacesChanged(Set.of(usb));
        check(n==1&&a.interfaceName()==null,"USB");
        old.onTetheredInterfacesChanged(List.of("test"));
        check(n==1,"legacy");
        old.onTetheredInterfacesChanged(Set.of(usb,hotspot));
        check(n==2&&"wlan1".equals(a.interfaceName())&&"TEST".equals(a.ssid())&&"04:33:44:55:66:77".equals(a.bssid()),"name and config");
        old.onTetheredInterfacesChanged(Set.of(hotspot));
        check(n==2,"duplicate");
        old.onTetheredInterfacesChanged(Set.of(hotspot,two));
        check(a.ready()&&a.interfaceName()==null&&a.ssid()==null&&a.bssid()==null&&n==3,"multi AP");
        old.onTetheredInterfacesChanged(Set.of(two));
        check(n==4&&"wlan2".equals(a.interfaceName())&&a.ssid()==null&&a.bssid()==null,"config unavailable");
        old.onTetheredInterfacesChanged(Set.of(new TetheringInterface("denied",11,null)));
        check(n==5&&"denied".equals(a.interfaceName())&&a.ssid()==null&&a.bssid()==null,"config restricted");
        for (String mac : List.of("03:11:22:33:44:55","02:00:00:00:00:00","00:00:00:00:00:00","ff:ff:ff:ff:ff:ff")) {
            old.onTetheredInterfacesChanged(Set.of(new TetheringInterface("ap",11,new SoftApConfiguration(WifiManager.UNKNOWN_SSID,mac))));
            check(n==6&&"ap".equals(a.interfaceName())&&a.ssid()==null&&a.bssid()==null,"redaction");
        }
        a.stop();
        old.onTetheredInterfacesChanged(Set.of(hotspot));
        check(!a.ready()&&mgr.listener==null&&a.interfaceName()==null&&n==6,"detached");
        a.start();
        old.onTetheredInterfacesChanged(Set.of(hotspot));
        check(a.ready()&&mgr.listener!=old&&a.interfaceName()==null&&n==7,"restarted");
        a.stop();a.stop();
        c.manager=null;
        a.start();
        check(!a.ready()&&a.interfaceName()==null&&n==7,"unavailable");
        System.out.println("ActiveHotspot fake PASS "+count);
    }
}
new Cases().run();
