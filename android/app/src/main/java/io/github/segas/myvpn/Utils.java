/*
 * MegaVPN Utilities
 * Copyright (c) 2025 MegaVPN
 * All rights reserved.
 */

package io.github.segas.myvpn;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import com.reactopenconnect.core.VPNConnector;
import java.util.List;
import java.util.ArrayList;

public class Utils {
    public static VPNConnector mConn;
    public static boolean telegram_Selector = false;
    
    public static void setVPNConnector(VPNConnector connector) {
        mConn = connector;
    }
    
    public static VPNConnector getVPNConnector() {
        return mConn;
    }
    
    public static List<ApplicationInfo> getAllApp(Context context) {
        PackageManager pm = context.getPackageManager();
        List<ApplicationInfo> apps = pm.getInstalledApplications(PackageManager.GET_META_DATA);
        return apps != null ? apps : new ArrayList<>();
    }
}
