/*
 * Adapted from OpenVPN for Android
 * Copyright (c) 2012-2013, Arne Schwabe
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

package com.reactopenconnect.api;

import android.app.Activity;
import android.content.Intent;
import android.net.VpnService;
import android.os.Bundle;
import android.util.Log;


import com.reactopenconnect.core.OpenVpnService;


import com.myvpn.app.R;

public class GrantPermissionsActivity extends Activity {
	public static final String EXTRA_START_ACTIVITY = ".start_activity";
	public static final String EXTRA_UUID = ".UUID";

	private String mUUID;
	private String mStartActivity;


	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		Log.w("lll", "startCiscoVPN: 1a" );

		Intent myIntent = getIntent();
		mUUID = myIntent.getStringExtra(getPackageName() + EXTRA_UUID);
		if (mUUID == null) {
			Log.w("lll", "startCiscoVPN: 2a" );

			finish();

			return;
		}

		mStartActivity = myIntent.getStringExtra(getPackageName() + EXTRA_START_ACTIVITY);

		Intent prepIntent;
		try {
			Log.w("lll", "startCiscoVPN: 3a" + mStartActivity );

			prepIntent = VpnService.prepare(this);
		} catch (Exception e) {
			//reportBadRom(e);
			Log.w("lll", "startCiscoVPN: 4a" );

			finish();
			return;
		}

		if (prepIntent != null) {
			try {
				Log.w("lll", "startCiscoVPN: 5a" );

				startActivityForResult(prepIntent, 0);
			} catch (Exception e) {
			//	reportBadRom(e);
				Log.w("lll", "startCiscoVPN: 6a" );

				finish();
				return;
			}
		} else {
			Log.w("lll", "startCiscoVPN: 7a" );

			onActivityResult(0, RESULT_OK, null);
		}
	}

	/* Called by Android OS after user clicks "OK" on VpnService.prepare() dialog */ 
	@Override
	protected void onActivityResult(int requestCode, int resultCode, Intent data) {
		super.onActivityResult(requestCode, resultCode, data);
		setResult(resultCode);
		Log.w("lll", "startCiscoVPN: 8a"  + resultCode);

		if (resultCode == RESULT_OK) {
	    	Intent intent = new Intent(getBaseContext(), OpenVpnService.class);
	    	intent.putExtra(OpenVpnService.EXTRA_UUID, mUUID);
	    	startService(intent);
			Log.w("lll", "startCiscoVPN: 9a"  + resultCode);


			if (mStartActivity != null) {
	    		intent = new Intent();
	    		intent.setClassName(this, mStartActivity);
				Log.w("lll", "startCiscoVPN: 10a"  + resultCode);

				startActivity(intent);
	    	}
		}
		finish();
	}
}
