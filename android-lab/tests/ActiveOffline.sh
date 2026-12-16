#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="${LAB_SOURCE:-../app/src/main/java/com/wwt2/xprinterhotspotlab}"
# Offline API simulation. Replace three runtime class lookups with Java fake class literals.
# Registration, proxy identity, public method reflection and listener cancellation use the Lab code.
result=$(
{
cat <<'EOF'
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.concurrent.Executor;
class Build { public static class VERSION { static int SDK_INT = 35; } }
class MacAddress {
    final String mac;
    MacAddress(String mac) { this.mac = mac; }
    public byte[] toByteArray() {
        String[] parts = mac.split(":");
        byte[] bytes = new byte[parts.length];
        for (int i=0; i<parts.length; i++) bytes[i]=(byte)Integer.parseInt(parts[i],16);
        return bytes;
    }
    public String toString() { return mac; }
}
class WifiManager { static final String UNKNOWN_SSID="<unknown ssid>"; }
class SoftApConfiguration {
    final String ssid;
    final MacAddress mac;
    SoftApConfiguration(String ssid,String mac){this.ssid=ssid;this.mac=mac==null?null:new MacAddress(mac);}
    public String getSsid() { return ssid; }
    public MacAddress getBssid(){ return mac; }
}
class TetheringInterface {
    final String name;
    final int type;
    final SoftApConfiguration config;
    TetheringInterface(String name,int type,SoftApConfiguration config){this.name=name;this.type=type;this.config=config;}
    public int getType(){ return type; }
    public String getInterface(){ return name; }
    public SoftApConfiguration getSoftApConfiguration(){if("denied".equals(name))throw new SecurityException();return config;}
}
class TetheringManager {
    public static final int TETHERING_WIFI=11;
    public interface TetheringEventCallback {
        default void onTetheredInterfacesChanged(Set<TetheringInterface> ifaces) {}
        default void onTetheredInterfacesChanged(List<String> legacy) {}
    }
    TetheringEventCallback listener;
    boolean reject;
    public void registerTetheringEventCallback(Executor ex,TetheringEventCallback cb) {
        if (reject) throw new SecurityException();
        listener = cb;
        ex.execute(()->cb.onTetheredInterfacesChanged(Set.of()));
    }
    public void unregisterTetheringEventCallback(TetheringEventCallback cb) {if(listener==cb)listener=null;}
}
class Context {
    TetheringManager manager = new TetheringManager();
    public Context getApplicationContext() {return this;}
    public Object getSystemService(Class<?> type){return manager;}
    public Executor getMainExecutor(){return Runnable::run;}
}
EOF
sed '/^package /d' "$src/PrinterInputs.java"
sed -E '/^(package|import|    @android\.annotation)/d;s/Class.forName\("android.net.TetheringManager\$TetheringEventCallback"\)/TetheringManager.TetheringEventCallback.class/;s/Class.forName\("android.net.TetheringManager"\)/TetheringManager.class/;s/Class.forName\("android.net.TetheringInterface"\)/TetheringInterface.class/' "$src/ActiveHotspot.java"
cat ActiveCases.jsh
} | java --module jdk.jshell/jdk.internal.jshell.tool.JShellToolProvider --execution local -s - 2>&1
)
printf '%s\n' "$result"
[[ "$result" == "ActiveHotspot fake PASS 18" ]]
