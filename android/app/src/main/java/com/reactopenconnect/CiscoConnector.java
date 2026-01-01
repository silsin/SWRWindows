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

package com.reactopenconnect;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.widget.Button;


import com.reactopenconnect.api.GrantPermissionsActivity;
import com.reactopenconnect.core.ProfileManager;

 import static io.github.segas.myvpn.Utils.mConn;


public class CiscoConnector {


	private Button mReconnectButton;
	public VpnProfile profile = null;



	public  void  onDisconnect(){
		mConn.service.stopVPN();
	}
	public void onConnect(String host, Activity activity,Context context) {


		profile = ProfileManager.create(host);

		startVPN(profile,activity,context);





	}






	private void startVPN(VpnProfile profile,Activity activity,Context context) {
		Intent intent = new Intent(activity, GrantPermissionsActivity.class);
		String pkg = activity.getPackageName();

		intent.putExtra(pkg + GrantPermissionsActivity.EXTRA_UUID, profile.getUUID().toString());
		intent.setAction(Intent.ACTION_MAIN);
		context.startActivity(intent);
	}
}
