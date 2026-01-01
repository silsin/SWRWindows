/*
 * FoxVPN Constants
 * Copyright (c) 2025 FoxVPN
 * All rights reserved.
 */

package io.github.segas.myvpn.common.constants;

public class Constants {
    public static final String PREFERENCE_URI = "content://com.mega_vpn.preferences";
    public static final String PREFERENCE_KEY_PROXY_IN_ALLOW_MODE = "proxy_in_allow_mode";
    
    // VPN related constants
    public static final String VPN_STATE_CONNECTED = "CONNECTED";
    public static final String VPN_STATE_DISCONNECTED = "DISCONNECTED";
    public static final String VPN_STATE_CONNECTING = "CONNECTING";
    
    // App preferences
    public static final String PREF_VPN_AUTO_CONNECT = "vpn_auto_connect";
    public static final String PREF_VPN_PROTOCOL = "vpn_protocol";
    public static final String PREF_VPN_SERVER = "vpn_server";
}
