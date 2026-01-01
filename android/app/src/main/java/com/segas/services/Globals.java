/*
 * MegaVPN Globals
 * Copyright (c) 2025 MegaVPN
 * All rights reserved.
 */

package com.segas.services;

import android.content.Context;
import java.io.File;

public class Globals {
    private static Context context;
    
    public static void init(Context ctx) {
        context = ctx;
    }
    
    public static String getBlockedAppListPath() {
        if (context == null) return null;
        File dir = new File(context.getFilesDir(), "vpn");
        if (!dir.exists()) {
            dir.mkdirs();
        }
        return new File(dir, "blocked_apps.txt").getAbsolutePath();
    }
    
    public static String getAllowedAppListPath() {
        if (context == null) return null;
        File dir = new File(context.getFilesDir(), "vpn");
        if (!dir.exists()) {
            dir.mkdirs();
        }
        return new File(dir, "allowed_apps.txt").getAbsolutePath();
    }
}
