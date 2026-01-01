/*
 * FoxVPN Preference Utilities
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package io.github.segas.myvpn.common.utils;

import android.content.ContentResolver;
import android.database.Cursor;
import android.net.Uri;
import android.util.Log;

public class PreferenceUtils {
    private static final String TAG = "PreferenceUtils";
    
    public static boolean getBooleanPreference(ContentResolver resolver, Uri uri, String key, boolean defaultValue) {
        try {
            Cursor cursor = resolver.query(uri, null, key, null, null);
            if (cursor != null && cursor.moveToFirst()) {
                int columnIndex = cursor.getColumnIndex("value");
                if (columnIndex >= 0) {
                    String value = cursor.getString(columnIndex);
                    cursor.close();
                    return Boolean.parseBoolean(value);
                }
                cursor.close();
            }
        } catch (Exception e) {
            Log.e(TAG, "Error reading preference: " + key, e);
        }
        return defaultValue;
    }
    
    public static String getStringPreference(ContentResolver resolver, Uri uri, String key, String defaultValue) {
        try {
            Cursor cursor = resolver.query(uri, null, key, null, null);
            if (cursor != null && cursor.moveToFirst()) {
                int columnIndex = cursor.getColumnIndex("value");
                if (columnIndex >= 0) {
                    String value = cursor.getString(columnIndex);
                    cursor.close();
                    return value != null ? value : defaultValue;
                }
                cursor.close();
            }
        } catch (Exception e) {
            Log.e(TAG, "Error reading preference: " + key, e);
        }
        return defaultValue;
    }
    
    public static int getIntPreference(ContentResolver resolver, Uri uri, String key, int defaultValue) {
        try {
            Cursor cursor = resolver.query(uri, null, key, null, null);
            if (cursor != null && cursor.moveToFirst()) {
                int columnIndex = cursor.getColumnIndex("value");
                if (columnIndex >= 0) {
                    String value = cursor.getString(columnIndex);
                    cursor.close();
                    return value != null ? Integer.parseInt(value) : defaultValue;
                }
                cursor.close();
            }
        } catch (Exception e) {
            Log.e(TAG, "Error reading preference: " + key, e);
        }
        return defaultValue;
    }
}
