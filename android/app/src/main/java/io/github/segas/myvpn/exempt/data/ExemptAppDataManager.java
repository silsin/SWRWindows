/*
 * FoxVPN Exempt App Data Manager
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package io.github.segas.myvpn.exempt.data;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.util.Log;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.File;
import java.io.FileReader;
import java.io.FileWriter;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

public class ExemptAppDataManager implements ExemptAppDataSource {
    private static final String TAG = "ExemptAppDataManager";
    
    private Context context;
    private String blockedAppListPath;
    private String allowedAppListPath;
    private Set<String> blockedApps;
    private Set<String> allowedApps;
    
    public ExemptAppDataManager(Context context, String blockedAppListPath, String allowedAppListPath) {
        this.context = context;
        this.blockedAppListPath = blockedAppListPath;
        this.allowedAppListPath = allowedAppListPath;
        this.blockedApps = new HashSet<>();
        this.allowedApps = new HashSet<>();
        
        loadAppLists();
    }
    
    private void loadAppLists() {
        loadAppList(blockedAppListPath, blockedApps);
        loadAppList(allowedAppListPath, allowedApps);
    }
    
    private void loadAppList(String filePath, Set<String> appSet) {
        if (filePath == null) return;
        
        File file = new File(filePath);
        if (!file.exists()) {
            Log.d(TAG, "App list file does not exist: " + filePath);
            return;
        }
        
        try (BufferedReader reader = new BufferedReader(new FileReader(file))) {
            String line;
            while ((line = reader.readLine()) != null) {
                line = line.trim();
                if (!line.isEmpty() && !line.startsWith("#")) {
                    appSet.add(line);
                }
            }
            Log.d(TAG, "Loaded " + appSet.size() + " apps from " + filePath);
        } catch (IOException e) {
            Log.e(TAG, "Error loading app list from " + filePath, e);
        }
    }
    
    private void saveAppList(String filePath, Set<String> appSet) {
        if (filePath == null) return;
        
        File file = new File(filePath);
        try {
            File parentDir = file.getParentFile();
            if (parentDir != null && !parentDir.exists()) {
                parentDir.mkdirs();
            }
            
            try (BufferedWriter writer = new BufferedWriter(new FileWriter(file))) {
                for (String packageName : appSet) {
                    writer.write(packageName);
                    writer.newLine();
                }
            }
            Log.d(TAG, "Saved " + appSet.size() + " apps to " + filePath);
        } catch (IOException e) {
            Log.e(TAG, "Error saving app list to " + filePath, e);
        }
    }
    
    @Override
    public List<ApplicationInfo> getBlockedApps() {
        return getApplicationInfoList(blockedApps);
    }
    
    @Override
    public List<ApplicationInfo> getAllowedApps() {
        return getApplicationInfoList(allowedApps);
    }
    
    private List<ApplicationInfo> getApplicationInfoList(Set<String> packageNames) {
        List<ApplicationInfo> appInfoList = new ArrayList<>();
        PackageManager pm = context.getPackageManager();
        
        for (String packageName : packageNames) {
            try {
                ApplicationInfo appInfo = pm.getApplicationInfo(packageName, 0);
                appInfoList.add(appInfo);
            } catch (PackageManager.NameNotFoundException e) {
                Log.w(TAG, "App not found: " + packageName);
            }
        }
        
        return appInfoList;
    }
    
    @Override
    public void addBlockedApp(String packageName) {
        if (packageName != null && !packageName.trim().isEmpty()) {
            blockedApps.add(packageName.trim());
            saveAppList(blockedAppListPath, blockedApps);
        }
    }
    
    @Override
    public void addAllowedApp(String packageName) {
        if (packageName != null && !packageName.trim().isEmpty()) {
            allowedApps.add(packageName.trim());
            saveAppList(allowedAppListPath, allowedApps);
        }
    }
    
    @Override
    public void removeBlockedApp(String packageName) {
        if (blockedApps.remove(packageName)) {
            saveAppList(blockedAppListPath, blockedApps);
        }
    }
    
    @Override
    public void removeAllowedApp(String packageName) {
        if (allowedApps.remove(packageName)) {
            saveAppList(allowedAppListPath, allowedApps);
        }
    }
    
    @Override
    public boolean isAppBlocked(String packageName) {
        return blockedApps.contains(packageName);
    }
    
    @Override
    public boolean isAppAllowed(String packageName) {
        return allowedApps.contains(packageName);
    }
    
    @Override
    public Set<String> loadAllowAppPackageNameSet() {
        return new HashSet<>(allowedApps);
    }
    
    @Override
    public Set<String> loadBlockAppPackageNameSet() {
        return new HashSet<>(blockedApps);
    }
}
