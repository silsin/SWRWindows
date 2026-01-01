/*
 * Copyright (c) 2013, Kevin Cernekee
 * All rights reserved.
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License
 * as published by the Free Software Foundation; either version 2
 * of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301,
 * USA.
 *
 * In addition, as a special exception, the copyright holders give
 * permission to link the code of portions of this program with the
 * OpenSSL library.
 */

package com.reactopenconnect.core;

import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.net.Uri;
import android.preference.PreferenceManager;
import android.util.Log;

import com.reactopenconnect.VpnProfile;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.Collection;
import java.util.HashMap;
import java.util.Locale;
import java.util.UUID;



public class ProfileManager {
	public static final String TAG = "OpenConnect";

	public static String fileSelectKeys[] =
		{ "ca_certificate", "user_certificate", "private_key", "custom_csd_wrapper" };

	private static final String PROFILE_PFX = "profile-";
	private static HashMap<String, VpnProfile> mProfiles;

	private static Context mContext;
	private static SharedPreferences mAppPrefs;

	private static final String ON_BOOT_PROFILE = "onBootProfile";
	private static final String RESTART_ON_BOOT = "restartvpnonboot" + "_FIXME"; // FIXME

	private static VpnProfile mLastConnectedVpn=null;










	public static void init(Context context) {
		mContext = context;
 	 String[] list;
		mContext = context;
		mAppPrefs = PreferenceManager.getDefaultSharedPreferences(context);
		mProfiles = new HashMap<>();
		File file = new File(context.getApplicationInfo().dataDir, "shared_prefs");
		if (file.exists() && file.isDirectory()) {
			for (String str : file.list()) {
				if (str.startsWith(PROFILE_PFX)) {
					VpnProfile vpnProfile = new VpnProfile(context.getSharedPreferences(str.replaceFirst(".xml", ""), 0));
					if (!vpnProfile.isValid()) {
						StringBuilder sb = new StringBuilder();
						sb.append("removing bogus profile '");
						sb.append(str);
						sb.append("'");
						Log.w("OpenConnect", sb.toString());
						new File(str).delete();
					} else {
						mProfiles.put(vpnProfile.getUUIDString(), vpnProfile);
					}
				}
			}
		}




	}

	public synchronized static Collection<VpnProfile> getProfiles() {
		Collection<VpnProfile> values;
		synchronized (ProfileManager.class) {
			init(mContext);
			values = mProfiles.values();
		}
		return values;
	}

	public synchronized static VpnProfile get(String key) {
		VpnProfile vpnProfile;
		synchronized (ProfileManager.class) {
			vpnProfile = key == null ? null : (VpnProfile) mProfiles.get(key);
		}
		return vpnProfile;	}

	public static String getPrefsName(String uuid) {
		return PROFILE_PFX + uuid;
	}

	private static String capitalize(String in) {
		if (in.length() <= 4) {
			// These are almost always abbreviations
			return in.toUpperCase(Locale.getDefault());
		} else {
			// Longer names -> capitalize first letter only
			return Character.toUpperCase(in.charAt(0)) + in.substring(1);
		}
	}

	private static String makeProfName(String s, int index) {
		String orig = s;
		String suffix;

		if (index > 0) {
			suffix = " (" + index + ")";
		} else {
			suffix = "";
		}

		// leave IP addresses alone
		if ((s.matches("[0-9.]+") && s.matches(".*\\..*")) ||
			(s.matches("[0-9a-fA-F:]+") && s.matches(".*:.*"))) {
			return s + suffix;
		}

		// try to parse the hostname out of an URL
		if (s.matches(".*/.*")) {
			if (!s.matches("https://.*")) {
				s = "https://" + s;
			}

			s = Uri.parse(s).getHost();
			if (s == null || s.trim().equals("")) {
				// failed
				return orig + suffix;
			}
		}

		String ss[] = s.split("\\.");
		if (ss.length < 2) {
			// unqualified hostname (or junk)
			return capitalize(s) + suffix;
		}

		// Try to find the first private part of the FQDN.
		// This should probably use something like the Apache Public Suffix List, but it's not
		// worth the trouble right now.
		int i = ss.length - 1;
		if (ss[i].length() <= 2 && i > 1) {
			// if the TLD looks like a country code, check for a public SLD like .co
			String sld = ss[i - 1];
			if (sld.length() <= 2 || sld.equals("com")) {
				i--;
			}
		}

		s = ss[i - 1];
		if (s.length() < 2) {
			return orig + suffix;
		} else {
			return capitalize(s) + suffix;
		}
	}

	public synchronized static VpnProfile create(String hostname) {
		VpnProfile vpnProfile;
		synchronized (ProfileManager.class) {
			int i = 0;
			while (true) {
				String makeProfName = makeProfName(hostname, i);
				try {
					if (getProfileByName(makeProfName) == null) {
						String uuid = UUID.randomUUID().toString();
						SharedPreferences sharedPreferences = mContext.getSharedPreferences(getPrefsName(uuid), 0);
						sharedPreferences.edit().putString("server_address", hostname).commit();
						vpnProfile = new VpnProfile(sharedPreferences, uuid, makeProfName);
						mProfiles.put(uuid, vpnProfile);
						return vpnProfile;

					} else {
						i++;
					}
				}catch (Exception e){
					i++;

				}
			}
		}
	}

	public synchronized static VpnProfile getProfileByName(String name) {
		String lower = name.toLowerCase(Locale.getDefault());
		for (VpnProfile vpnp : mProfiles.values()) {
			String vname = vpnp.getName().toLowerCase(Locale.getDefault());
			if(vname.equals(lower)) {
				return vpnp;
			}
		}
		return null;
	}

	private static String getCertFilename(VpnProfile profile, String key) {
		return 	"cert." + profile.getUUIDString() + "." + key;
	}

	public static String getCertPath() {
		return mContext.getFilesDir().getPath() + File.separator;
	}

	public synchronized static void deleteFilePref(VpnProfile profile, String key) {
		String oldVal = profile.mPrefs.getString(key, null);
		if (getCertFilename(profile, key).equals(oldVal)) {
			File f = new File(getCertPath() + oldVal);
			if (!f.delete()) {
				Log.w(TAG, "error deleting " + oldVal);
			}
		}
	}

	public synchronized static String storeFilePref(VpnProfile profile, String key, String fromPath) {
		String filename = getCertFilename(profile, key);
		String toPath = getCertPath() + filename;

		try {
			FileInputStream in = new FileInputStream(fromPath);
			File outFile = new File(toPath);
			FileOutputStream out = new FileOutputStream(outFile);
			byte buffer[] = new byte[65536];

			int len = in.read(buffer);
			out.write(buffer, 0, len);

			in.close();
			out.close();
			outFile.setExecutable(true);

			return filename;
		} catch (Exception e) {
			Log.e(TAG, "error copying " + fromPath + " -> " + toPath, e);

			try {
				new File(toPath).delete();
			} catch (Exception ee) {
			}

			return null;
		}
	}

	public synchronized static boolean delete(String uuid) {
		VpnProfile profile = get(uuid);
		if (profile == null) {
			Log.w(TAG, "error looking up profile " + uuid);
			return false;
		}

		for (String key : fileSelectKeys) {
			deleteFilePref(profile, key);
		}

		mProfiles.remove(uuid);

		File f = new File(mContext.getApplicationInfo().dataDir + File.separator +
				"shared_prefs" + File.separator + PROFILE_PFX + uuid + ".xml");

		if (f.delete()) {
			Log.i(TAG, "deleted profile " + uuid);
			return true;
		} else {
			Log.w(TAG, "error deleting profile " + uuid);
			return false;
		}
	}

	public synchronized static void setConnectedVpnProfileDisconnected() {
		mLastConnectedVpn = null;
		mAppPrefs.edit()
			.remove(ON_BOOT_PROFILE)
			.commit();
	}

	public synchronized static void setConnectedVpnProfile(VpnProfile connectedProfile) {
		mLastConnectedVpn = connectedProfile;
		mAppPrefs.edit()
			.putString(ON_BOOT_PROFILE, connectedProfile.getUUIDString())
			.commit();
	}

	public synchronized static VpnProfile getOnBootProfile() {
		if (!mAppPrefs.getBoolean(RESTART_ON_BOOT, false)) {
			return null;
		}
		return get(mAppPrefs.getString(ON_BOOT_PROFILE, null));
	}

	public static VpnProfile getLastConnectedVpn() {
		return mLastConnectedVpn;
	}

}
