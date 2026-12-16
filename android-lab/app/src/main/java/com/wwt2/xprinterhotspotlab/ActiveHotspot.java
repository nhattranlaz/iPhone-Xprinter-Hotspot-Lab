package com.wwt2.xprinterhotspotlab;

import android.content.Context;
import android.net.MacAddress;
import android.net.wifi.SoftApConfiguration;
import android.net.wifi.WifiManager;
import android.os.Build;

import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.Executor;

/** Observe the existing Wi-Fi tether. Start, stop and callbacks run on the main thread. */
final class ActiveHotspot {
    private final Context context;
    private final Runnable onChange;
    private Object manager, callback;
    private Method unregister;
    private volatile String name;
    private volatile boolean ready;
    private String ssid, bssid;

    ActiveHotspot(Context context, Runnable onChange) {
        this.context = context.getApplicationContext();
        this.onChange = onChange;
    }

    boolean supported() { return Build.VERSION.SDK_INT >= 36; }
    boolean ready() { return ready; }
    String interfaceName() { return name; }
    String ssid() { return ssid; }
    String bssid() { return bssid; }

    // compileSdk 35. Resolve only the documented API 36 contract, never earlier system APIs.
    void start() {
        if (Build.VERSION.SDK_INT < 36 || callback != null) return;
        try {
            Class<?> service = Class.forName("android.net.TetheringManager");
            Class<?> listener = Class.forName("android.net.TetheringManager$TetheringEventCallback");
            Class<?> tether = Class.forName("android.net.TetheringInterface");
            int wifi = service.getField("TETHERING_WIFI").getInt(null);
            manager = context.getSystemService(service);
            if (manager == null) return;
            unregister = service.getMethod("unregisterTetheringEventCallback", listener);
            callback = Proxy.newProxyInstance(ActiveHotspot.class.getClassLoader(),
                    new Class<?>[]{listener}, (self, method, args) -> {
                        switch (method.getName()) {
                            case "hashCode": return System.identityHashCode(self);
                            case "equals": return self == args[0];
                            case "toString": return "ActiveHotspot";
                            case "onTetheredInterfacesChanged":
                                if (self == callback && args != null && args.length == 1
                                        && args[0] instanceof Set<?>) {
                                    update((Set<?>) args[0], tether, wifi);
                                }
                        }
                        return null;
                    });
            service.getMethod("registerTetheringEventCallback", Executor.class, listener)
                    .invoke(manager, context.getMainExecutor(), callback);
        } catch (ReflectiveOperationException | RuntimeException | LinkageError unavailable) {
            stop();
        }
    }

    @android.annotation.TargetApi(30)
    @SuppressWarnings("deprecation")
    private void update(Set<?> active, Class<?> tether, int wifi) {
        String nextName = null, nextSsid = null, nextBssid = null;
        try {
            Method type = tether.getMethod("getType");
            Object match = null;
            for (Object item : active) {
                if ((int) type.invoke(item) != wifi) continue;
                if (match != null) {
                    match = null;
                    break;
                }
                match = item;
            }
            if (match != null) {
                String iface = (String) tether.getMethod("getInterface").invoke(match);
                if (iface != null && !iface.isEmpty()) {
                    nextName = iface;
                    SoftApConfiguration config = (SoftApConfiguration)
                            tether.getMethod("getSoftApConfiguration").invoke(match);
                    if (config != null) {
                        String value = config.getSsid();
                        if (value != null && !value.isEmpty() && !WifiManager.UNKNOWN_SSID.equals(value)
                                && value.indexOf(0) == -1) nextSsid = value;
                        MacAddress mac = config.getBssid();
                        if (mac != null && PrinterInputs.validBssid(mac.toByteArray()))
                            nextBssid = mac.toString();
                    }
                }
            }
        } catch (ReflectiveOperationException | RuntimeException | LinkageError unavailable) {
            // Restricted configuration can still leave a verified interface name.
        }
        if (ready && Objects.equals(name, nextName) && Objects.equals(ssid, nextSsid)
                && Objects.equals(bssid, nextBssid)) return;
        ssid = nextSsid;
        bssid = nextBssid;
        name = nextName;
        ready = true;
        onChange.run();
    }

    void stop() {
        Object previous = callback;
        callback = null; // Ignore queued notifications, including after a later restart.
        name = ssid = bssid = null;
        ready = false;
        if (previous != null) {
            try {
                unregister.invoke(manager, previous);
            } catch (ReflectiveOperationException | RuntimeException | LinkageError ignored) {
                // Already detached locally.
            }
        }
        manager = unregister = null;
    }
}
