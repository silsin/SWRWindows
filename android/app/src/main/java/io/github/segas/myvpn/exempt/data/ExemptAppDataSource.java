/*
 * FoxVPN Exempt App Data Source
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package io.github.segas.myvpn.exempt.data;

import android.content.pm.ApplicationInfo;
import java.util.List;
import java.util.Set;

public interface ExemptAppDataSource {
    List<ApplicationInfo> getBlockedApps();
    List<ApplicationInfo> getAllowedApps();
    void addBlockedApp(String packageName);
    void addAllowedApp(String packageName);
    void removeBlockedApp(String packageName);
    void removeAllowedApp(String packageName);
    boolean isAppBlocked(String packageName);
    boolean isAppAllowed(String packageName);
    Set<String> loadAllowAppPackageNameSet();
    Set<String> loadBlockAppPackageNameSet();
}
