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

package com.reactopenconnect.core;

import android.Manifest.permission;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Uri;
import android.net.VpnService;
import android.os.Binder;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.preference.PreferenceManager;
import android.util.Log;

import androidx.annotation.RequiresApi;

import org.infradead.libopenconnect.LibOpenConnect;
import org.infradead.libopenconnect.LibOpenConnect.VPNStats;

import java.net.InetAddress;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.Set;


import com.reactopenconnect.VpnProfile;
import com.reactopenconnect.api.GrantPermissionsActivity;
import com.reactopenconnect.core.VPNLog.LogArrayAdapter;
import com.segas.services.Globals;

import io.github.segas.myvpn.Utils;
import com.myvpn.app.R;
import io.github.segas.myvpn.common.constants.Constants;
import io.github.segas.myvpn.common.utils.PreferenceUtils;
import io.github.segas.myvpn.exempt.data.ExemptAppDataManager;
import io.github.segas.myvpn.exempt.data.ExemptAppDataSource;


public class OpenVpnService extends VpnService {

	public static final String TAG = "OpenConnect";

	public static final String START_SERVICE = "com.reactopenconnect.START_SERVICE";
	public static final String START_SERVICE_STICKY = "com.reactopenconnect.START_SERVICE_STICKY";
	public static final String STOP_VPN_ACTION = "com.reactopenconnect.STOP_VPN";

	public static final String ACTION_VPN_STATUS = "com.reactopenconnect.VPN_STATUS";
	public static final String EXTRA_CONNECTION_STATE = "com.reactopenconnect.connectionState";
	public static final String EXTRA_UUID = "com.reactopenconnect.UUID";

	// These are valid in the CONNECTED state
	public VpnProfile profile;
	public LibOpenConnect.IPInfo ipInfo;
	public String serverName;
	public Date startTime;

	private DeviceStateReceiver mDeviceStateReceiver;
	private SharedPreferences mPrefs;

	private KeepAlive mKeepAlive;

	private final IBinder mBinder = new LocalBinder();

	private String mUUID;
	private int mStartId;

	private Thread mVPNThread;
	private OpenConnectManagementThread mVPN;

	private UserDialog mDialog;
	private Context mDialogContext;

	private final int NOTIFICATION_ID = 1;
	private int mActivityConnections;
	private boolean mNotificationActive;

	private int mConnectionState = OpenConnectManagementThread.STATE_DISCONNECTED;
	private String mConnectionStateNames[];
	private VPNStats mStats = new VPNStats();

	private VPNLog mVPNLog = new VPNLog();
	private Handler mHandler = new Handler();

	public class LocalBinder extends Binder {
		public OpenVpnService getService() {
			// Return this instance of LocalService so clients can call public methods
			return OpenVpnService.this;
		}
	}

	@Override
	public IBinder onBind(Intent intent) {
		String action = intent.getAction();
		Log.w("lll", "startCiscoVPN: 12a"  );

		if( action !=null && action.equals(START_SERVICE))



			return mBinder;
		else
			return super.onBind(intent);




	}

	@Override
	public void onRevoke() {
		Log.i(TAG, "VPN access has been revoked");
		stopVPN();
	}





	@Override
	public void onCreate() {
		// Restore service state from disk if available
		// This gets overwritten if somebody calls startService()
		mPrefs = PreferenceManager.getDefaultSharedPreferences(getApplicationContext());
		mUUID = mPrefs.getString("service_mUUID", "");
		createNotificationChannel();
		//mVPNLog.restoreFromFile(getCacheDir().getAbsolutePath() + "/logdata.ser");
		mConnectionStateNames = getResources().getStringArray(R.array.connection_states);



		Log.w("lll", "startCiscoVPN: 10a"  );




	}

	@Override
	public void onDestroy() {
		// Stop foreground service first
		stopForeground(true);
		
		killVPNThread(true);
		if (mDeviceStateReceiver != null) {
			this.unregisterReceiver(mDeviceStateReceiver);
		}

		mVPNLog.saveToFile(getCacheDir().getAbsolutePath() + "/logdata.ser");
	}

	private synchronized boolean doStopVPN() {
		if (mVPN != null) {

			mVPN.stopVPN();
			return true;
		}
		return false;

	}

	private void killVPNThread(boolean joinThread) {
		if (doStopVPN() && joinThread) {
			try {
				mVPNThread.join(1000);
			} catch (InterruptedException e) {
				Log.e("www","OpenConnect thread did not exit");
			}
		}


	}

	private PendingIntent getMainActivityIntent() {

		Intent intent = new Intent("Stop");
		intent.setAction(Intent.ACTION_MAIN);
		intent.addCategory(Intent.CATEGORY_LAUNCHER);
		intent.putExtra("success",true);

		PendingIntent pendingIntent = null;

		if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
 			pendingIntent = PendingIntent.getActivity(
					this,
					0, intent,
					PendingIntent.FLAG_IMMUTABLE);
		}
		else
		{
			pendingIntent = PendingIntent.getActivity(
					this,
					0, intent,
					PendingIntent.FLAG_UPDATE_CURRENT);
		}
		return pendingIntent;
	}

	private void registerDeviceStateReceiver(OpenVPNManagement management) {
		// Registers BroadcastReceiver to track network connection changes.
		IntentFilter filter = new IntentFilter();
		filter.addAction(ConnectivityManager.CONNECTIVITY_ACTION);
		filter.addAction(DeviceStateReceiver.PREF_CHANGED);
		filter.addAction(Intent.ACTION_SCREEN_OFF);
		filter.addAction(Intent.ACTION_SCREEN_ON);
		mDeviceStateReceiver = new DeviceStateReceiver(management, mPrefs);
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			registerReceiver(mDeviceStateReceiver, filter, Context.RECEIVER_NOT_EXPORTED);
		}else{
			registerReceiver(mDeviceStateReceiver, filter);

		}
	}

	private synchronized void registerKeepAlive() {
		String DNSServer = "8.8.8.8";
		try {
			String dns = ipInfo.DNS.get(0);
			if (InetAddress.getByName(dns) != null) {
				DNSServer = dns;
			}
		} catch (IndexOutOfBoundsException e) {
			/* empty DNS server list */
		} catch (Exception e) {
			Log.i(TAG, "server DNS IP is bogus, falling back to " + DNSServer + " for KeepAlive", e);
		}

		int idle = 1800;
		try {
			int val = Integer.parseInt(ipInfo.CSTPOptions.get("X-CSTP-Idle-Timeout"));
			if (val >= 60 && val <= 7200) {
				idle = val;
			}
		} catch (Exception e) {
		}

		// set to 40% of the idle timeout value, to buy a little margin in case
		// the first 1-2 attempts fail
		idle = idle * 4 / 10;
		Log.d(TAG, "calculated KeepAlive interval: " + idle + " seconds");
		IntentFilter filter = new IntentFilter(KeepAlive.ACTION_KEEPALIVE_ALARM);
		mKeepAlive = new KeepAlive(idle, DNSServer, mDeviceStateReceiver);
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			registerReceiver(mKeepAlive, filter, Context.RECEIVER_NOT_EXPORTED);
		}else{
			registerReceiver(mKeepAlive, filter);

		}
		mKeepAlive.start(this);
	}

	private void unregisterReceivers() {
		try {
			if (mDeviceStateReceiver != null) {
				unregisterReceiver(mDeviceStateReceiver);
			}
			mDeviceStateReceiver = null;
		} catch (IllegalArgumentException iae) {
			// catch "Receiver not registered" error
			Log.w(TAG, "can't unregister DeviceStateReceiver", iae);
		}

		try {
			if (mKeepAlive != null) {
				mKeepAlive.stop(this);
				unregisterReceiver(mKeepAlive);
			}
			mKeepAlive = null;
		} catch (IllegalArgumentException iae) {
			Log.w(TAG, "can't unregister KeepAlive", iae);
		}
	}

	@Override
	public int onStartCommand(Intent intent, int flags, int startId) {

		if (intent == null) {
			Log.e(TAG, "OpenVpnService started with null intent");
			stopSelf();
			return START_NOT_STICKY;
		}

		String action = intent.getAction();
		if (START_SERVICE.equals(action)) {
			return START_NOT_STICKY;
		} else if (START_SERVICE_STICKY.equals(action)) {
			return START_REDELIVER_INTENT;
		} else if (STOP_VPN_ACTION.equals(action)) {
			android.util.Log.d(TAG, "🛑 STOP_VPN_ACTION received - disconnecting...");
			stopVPN();
			// Properly unregister receivers before stopping service
			unregisterReceivers();
			stopSelf();
			return START_NOT_STICKY;
		}

		// Extract information from the intent.
		mUUID = intent.getStringExtra(EXTRA_UUID);
		if (mUUID == null) {
			return START_NOT_STICKY;
		}
		mPrefs.edit().putString("service_mUUID", mUUID).apply();

		profile = ProfileManager.get(mUUID);
		if (profile == null) {
			return START_NOT_STICKY;
		}

		killVPNThread(true);

		// stopSelfResult(most_recent_startId) will kill the service
		// stopSelfResult(previous_startId) will not
		mStartId = startId;

        mVPN = new OpenConnectManagementThread(getApplicationContext(), profile, this);
        mVPNThread = new Thread(mVPN, "OpenVPNManagementThread");
        
        // Start as foreground service immediately
        android.util.Log.d(TAG, "Starting VPN thread, showing connecting notification");
        showForegroundNotification("Connecting...", false);
        
        mVPNThread.start();

		unregisterReceivers();
		registerDeviceStateReceiver(mVPN);

		ProfileManager.setConnectedVpnProfile(profile);

        return START_NOT_STICKY;
    }

	@RequiresApi(api = Build.VERSION_CODES.LOLLIPOP)
	public Builder getVpnServiceBuilder() {
		Builder b = new Builder();


		applyApplicationOrientedRule(b);

/*
		try {
			b.addDisallowedApplication("io.github.segas.myvpn");
		} catch (PackageManager.NameNotFoundException e) {

		}
*/
		b.setSession(getString(R.string.app_name));
		b.setConfigureIntent(getMainActivityIntent());
		return b;
	}
	private ExemptAppDataSource mExemptAppDataSource;

	private Set<String> getExemptAppPackageNames(boolean allowMode) {
		if (mExemptAppDataSource == null) {
			mExemptAppDataSource = new ExemptAppDataManager(getApplicationContext(),
					Globals.getBlockedAppListPath(), Globals.getAllowedAppListPath());
		}
		if (allowMode) {
			return mExemptAppDataSource.loadAllowAppPackageNameSet();
		}
		// ensures that new exempted app list can be applied on proxy after modification.
		return mExemptAppDataSource.loadBlockAppPackageNameSet();
	}

	interface RuleApplier {
		void applyRule(VpnService.Builder builder, String packageName) throws PackageManager.NameNotFoundException;
	}
	private void applyApplicationOrientedRule(VpnService.Builder builder) {
		boolean workInAllowMode = PreferenceUtils.getBooleanPreference(getContentResolver(),
				Uri.parse(Constants.PREFERENCE_URI),
				Constants.PREFERENCE_KEY_PROXY_IN_ALLOW_MODE, false);

		//"org.telegram.messenger"
		if (Utils.telegram_Selector == true) {
			RuleApplier applier;


			List<ApplicationInfo> exemptAppPackageNames = Utils.getAllApp(getApplicationContext());

			//getExemptAppPackageNames(workInAllowMode);






			applier = Builder::addDisallowedApplication;

			for (ApplicationInfo packageName : exemptAppPackageNames) {
				try {
					if(packageName.packageName.equals("org.telegram.messenger")==false) {

						applier.applyRule(builder, packageName.packageName);

					}else{
						Log.w("eee", "applyApplicationOrientedRule: " + packageName.packageName );
					}
				} catch (PackageManager.NameNotFoundException e) {
					e.printStackTrace();
				}
			}


		} else {
			RuleApplier applier;

			Set<String> exemptAppPackageNames = getExemptAppPackageNames(workInAllowMode);
 			if (workInAllowMode) {
				exemptAppPackageNames.remove(getPackageName()); // disallow Igniter
				applier = Builder::addAllowedApplication;
			} else {
				exemptAppPackageNames.add(getPackageName()); // disallow Igniter
				applier = Builder::addDisallowedApplication;
			}
			for (String packageName : exemptAppPackageNames) {
				try {
					applier.applyRule(builder, packageName);
				} catch (PackageManager.NameNotFoundException e) {
					e.printStackTrace();
				}
			}
		}


	}



	// From: http://stackoverflow.com/questions/3758606/how-to-convert-byte-size-into-human-readable-format-in-java
	public static String humanReadableByteCount(long bytes, boolean mbit) {
		if(mbit)
			bytes = bytes *8;
		int unit = mbit ? 1000 : 1024;
		if (bytes < unit)
			return bytes + (mbit ? " bit" : " B");

		int exp = (int) (Math.log(bytes) / Math.log(unit));
		String pre = (mbit ? "kMGTPE" : "KMGTPE").charAt(exp-1) + (mbit ? "" : "");
		if(mbit)
			return String.format(Locale.getDefault(),"%.1f %sbit", bytes / Math.pow(unit, exp), pre);
		else
			return String.format(Locale.getDefault(),"%.1f %sB", bytes / Math.pow(unit, exp), pre);
	}

	public static String formatElapsedTime(long startTime) {
		StringBuilder sb = new StringBuilder();
		startTime = (new Date().getTime() - startTime) / 1000;
		if (startTime >= 60 * 60 * 24) {
			// days
			sb.append(String.format("%1$d:", startTime / (60 * 60 * 24)));
		}
		if (startTime >= 60 * 60) {
			// hours
			startTime %= 60 * 60 * 24;
			sb.append(String.format("%1$02d:", startTime / (60 * 60)));
			startTime %= 60 * 60;
		}
		// minutes:seconds
		sb.append(String.format("%1$02d:%2$02d", startTime / 60, startTime % 60));
		return sb.toString();
	}

	/* called from the activity on broadcast receipt, or startup */
	public synchronized void startActiveDialog(Context context) {
		if (mDialog != null && mDialogContext == null) {
			mDialogContext = context;
			mDialog.onStart(context);
		}
	}

	/* called when the activity shuts down (mDialog will be re-rendered when the activity starts again) */
	public synchronized void stopActiveDialog(Context context) {
		if (mDialogContext != context) {
			return;
		}
		if (mDialog != null) {
			mDialog.onStop(mDialogContext);
		}
		mDialogContext = null;
	}

	private synchronized void setDialog(Context context, UserDialog dialog) {
		mDialogContext = context;
		mDialog = dialog;
	}

	@SuppressWarnings("deprecation")
	private void updateNotification() {
		if (mDialog != null && mActivityConnections == 0 && !mNotificationActive) {
			mNotificationActive = true;

			Notification.Builder builder = null;
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			builder = new Notification.Builder(this,NOTIFICATION_CHANNEL)
					.setSmallIcon(R.drawable.ic_vpn_notification)
					.setContentTitle(getString(R.string.notification_input_needed))
					.setContentText(getString(R.string.notification_touch_here))

						.setContentIntent(getMainActivityIntent());
		}else{
			builder = new Notification.Builder(this)
					.setSmallIcon(R.drawable.ic_vpn_notification)
					.setContentTitle(getString(R.string.notification_input_needed))
					.setContentText(getString(R.string.notification_touch_here))

						.setContentIntent(getMainActivityIntent());
			}

			NotificationManager manager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);

            manager.notify(NOTIFICATION_ID, builder.getNotification());
            mNotificationActive = true;
		} else if ((mDialog == null || mActivityConnections > 0) && mNotificationActive) {
            NotificationManager manager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            manager.cancel(NOTIFICATION_ID);
            mNotificationActive = false;
		}
	}
	private static final String NOTIFICATION_CHANNEL = "E_NOTIFICATION222";
	private void createNotificationChannel()
	{
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
		{
			android.util.Log.d(TAG, "Creating notification channel");
			NotificationChannel channel;
			channel = new NotificationChannel(NOTIFICATION_CHANNEL, getString(R.string.permanent_notification_name),
					NotificationManager.IMPORTANCE_HIGH);
			channel.setDescription(getString(R.string.permanent_notification_description));
			channel.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
			channel.setShowBadge(true);
			channel.setSound(null, null);
			channel.enableVibration(false);
			NotificationManager notificationManager = getSystemService(NotificationManager.class);
			if (notificationManager != null) {
				notificationManager.createNotificationChannel(channel);
				android.util.Log.d(TAG, "Notification channel created successfully");
			} else {
				android.util.Log.e(TAG, "NotificationManager is null!");
			}
		}
	}
	private void wakeUpActivity() {
		mHandler.post(new Runnable() {
			@Override
			public void run() {
				Intent vpnstatus = new Intent(ACTION_VPN_STATUS);
				vpnstatus.putExtra(EXTRA_CONNECTION_STATE, mConnectionState);
				vpnstatus.putExtra(EXTRA_UUID, mUUID);
				sendBroadcast(vpnstatus, permission.ACCESS_NETWORK_STATE);

				updateNotification();

				if (mConnectionState == OpenConnectManagementThread.STATE_CONNECTED &&
						mKeepAlive == null) {
					registerKeepAlive();
					//FeedbackFragment.recordUse(getApplicationContext(), true);
				}
			}
		});




	}

	public void updateActivityRefcount(int num) {
		mActivityConnections += num;
		updateNotification();
	}

	/* called from the VPN thread; blocks until user responds */
	public Object promptUser(UserDialog dialog) {
		Object ret;

		ret = dialog.earlyReturn();
		if (ret != null) {
			return ret;
		}


		setDialog(getApplicationContext(), dialog);
		wakeUpActivity();
		ret = mDialog.waitForResponse();

		setDialog(null, null);
		return ret;
	}

	public synchronized void threadDone() {
		final int startId = mStartId;

		Log.i(TAG, "VPN thread has terminated");
		mVPN = null;
		mHandler.post(new Runnable() {

			@Override
			public void run() {
				if (stopSelfResult(startId) == false) {
					Log.w(TAG, "not stopping service due to startId mismatch");
				} else {
					unregisterReceivers();
				}
			}
		});
	}

	public synchronized void setConnectionState(int state) {
		android.util.Log.d(TAG, "setConnectionState: " + state + " (current: " + mConnectionState + ")");
		
		if (state == OpenConnectManagementThread.STATE_CONNECTED &&
				mConnectionState != OpenConnectManagementThread.STATE_CONNECTED) {
			startTime = new Date();
			android.util.Log.d(TAG, "State changed to CONNECTED, showing notification");
			// Update notification to show connected
			showForegroundNotification("Connected - Your connection is secure", true);
		} else if (state == OpenConnectManagementThread.STATE_DISCONNECTED) {
			android.util.Log.d(TAG, "State changed to DISCONNECTED, stopping foreground");
			// Stop foreground service when disconnected
			stopForeground(true);
		}
		mConnectionState = state;
		wakeUpActivity();
	}
	
	private void showForegroundNotification(String message, boolean isConnected) {
		android.util.Log.d(TAG, "showForegroundNotification called: " + message + ", isConnected: " + isConnected);
		
		try {
			Notification notification;
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
				notification = new Notification.Builder(this, NOTIFICATION_CHANNEL)
						.setSmallIcon(R.drawable.ic_vpn_notification)
						.setContentTitle("My VPN - Cisco")
						.setContentText(message)
						.setOngoing(isConnected)
						.setCategory(Notification.CATEGORY_SERVICE)
						.setOnlyAlertOnce(true)
						.setShowWhen(false)
						.setContentIntent(getMainActivityIntent())
						.build();
			} else {
				notification = new Notification.Builder(this)
						.setSmallIcon(R.drawable.ic_vpn_notification)
						.setContentTitle("My VPN - Cisco")
						.setContentText(message)
						.setOngoing(isConnected)
						.setPriority(Notification.PRIORITY_HIGH)
						.setCategory(Notification.CATEGORY_SERVICE)
						.setOnlyAlertOnce(true)
						.setShowWhen(false)
						.setContentIntent(getMainActivityIntent())
						.build();
			}
			
			startForeground(NOTIFICATION_ID, notification);
			android.util.Log.d(TAG, "Foreground service started with notification ID: " + NOTIFICATION_ID);
			
			// Also notify via NotificationManager to ensure it appears
			NotificationManager notificationManager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
			if (notificationManager != null) {
				notificationManager.notify(NOTIFICATION_ID, notification);
				android.util.Log.d(TAG, "Notification sent to NotificationManager");
			}
		} catch (Exception e) {
			android.util.Log.e(TAG, "Error showing notification: " + e.getMessage(), e);
		}
	}

	public synchronized int getConnectionState() {
		return mConnectionState;
	}

	public String getConnectionStateName() {
		return mConnectionStateNames[getConnectionState()];
	}

	public void requestStats() {
		if (mVPN != null) {
			mVPN.requestStats();

		}
	}

	public synchronized void setStats(VPNStats stats) {
		if (stats != null) {
			mStats = stats;
		}
		wakeUpActivity();
	}

	public synchronized VPNStats getStats() {
		return mStats;
	}

	public synchronized void setIPInfo(LibOpenConnect.IPInfo ipInfo, String serverName) {
		this.ipInfo = ipInfo;
		this.serverName = serverName;
	}

	public LogArrayAdapter getArrayAdapter(Context context) {
		return mVPNLog.getArrayAdapter(context);
	}

	public void putArrayAdapter(LogArrayAdapter adapter) {
		if (adapter != null) {
			mVPNLog.putArrayAdapter(adapter);
		}
	}

	public void log(final int level, final String msg) {
		mHandler.post(new Runnable() {

			@Override
			public void run() {
				mVPNLog.add(level, msg);
			}
		});
	}

	public void clearLog() {
		mVPNLog.clear();
	}

	public String dumpLog() {
		return mVPNLog.dump();
	}

	public String getReconnectName() {
		VpnProfile p = ProfileManager.get(mUUID);


		return p == null ? null : p.getName();


	}

	public void startReconnectActivity(Context context) {
		Intent intent = new Intent(context, GrantPermissionsActivity.class);
		intent.putExtra(getPackageName() + GrantPermissionsActivity.EXTRA_UUID, mUUID);
		context.startActivity(intent);





	}

	public void stopVPN() {
		killVPNThread(false);
		ProfileManager.setConnectedVpnProfileDisconnected();
	}
}
/*




public class MainActivity extends Activity {

    public static final String TAG = "OpenConnect";


    private int mConnectionState = OpenConnectManagementThread.STATE_DISCONNECTED;
    private VPNConnector mConn;

    @Override
    protected void onCreate(Bundle savedInstanceState) {

        super.onCreate(savedInstanceState);

        mTabsActive = false;
        if (savedInstanceState != null) {
            mLastTab = savedInstanceState.getInt("active_tab");
        }

        mBar = getActionBar();
        mBar.setNavigationMode(ActionBar.NAVIGATION_MODE_TABS);
        mBar.setBackgroundDrawable(new ColorDrawable(Color.WHITE));
        mBar.setTitle(Html.fromHtml("<font color='#000000'>Synclovis VPN Demo</font>"));
        mTabList.add(new TabContainer(0, R.string.vpn_list_title, new VPNProfileList()));
        //mTabList.add(new TabContainer(1, R.string.log, new LogFragment()));
        //mTabList.add(new TabContainer(2, R.string.faq, new FaqFragment()));

        mConnectionTab = mTabList.get(0);

        ListFragment fragment = new VPNProfileList();
        Bundle args = new Bundle();
        args.putString("status", "Connect");
        fragment.setArguments(args);

        mConnectionTab.replace(R.string.vpn_list_title, fragment);
        FeedbackFragment.recordUse(this, false);
    }

    @Override
    protected void onSaveInstanceState(Bundle b) {
        super.onSaveInstanceState(b);
        b.putInt("active_tab", mLastTab);
    }

    private void updateUI(OpenVpnService service) {
        int newState = service.getConnectionState();

        service.startActiveDialog(this);

        ListFragment fragment = new VPNProfileList();
        Bundle args = new Bundle();



        if (mConnectionState != newState) {
            if (newState == OpenConnectManagementThread.STATE_DISCONNECTED) {
                args.putString("status", "Connect");
                fragment.setArguments(args);
                mConnectionTab.replace(R.string.vpn_list_title, fragment);
            } else if (mConnectionState == OpenConnectManagementThread.STATE_DISCONNECTED) {
                args.putString("status", "Disconnect");
                fragment.setArguments(args);
                mConnectionTab.replace(R.string.vpn_list_title, fragment);
            }
            mConnectionState = newState;
        }
//
//		if (!mTabsActive) {
//			// NOTE: addTab may cause mLastTab to change, so cache the value here
//			int lastTab = mLastTab;
//			for (TabContainer tc : mTabList) {
//				mBar.addTab(tc.tab);
//				if (tc.idx == lastTab) {
//					mBar.selectTab(tc.tab);
//				}
//			}
//			mTabsActive = true;
//		}
    }

    @Override
    protected void onResume() {
        super.onResume();

        mConn = new VPNConnector(this, true) {
            @Override
            public void onUpdate(OpenVpnService service) {
                updateUI(service);
            }
        };
    }

    @Override
    protected void onPause() {
        mConn.stopActiveDialog();
        mConn.unbind();
        super.onPause();
    }

    protected class TabContainer implements ActionBar.TabListener {
        private Fragment mFragment;
        private boolean mActive;
        public Tab tab;
        public int idx;

        public void replace(int titleResId, Fragment frag) {
            if (mActive) {
                getFragmentManager().beginTransaction().remove(mFragment).commit();
            }

            mFragment = frag;
            tab.setText(titleResId);

            if (idx == mLastTab) {
                getFragmentManager().beginTransaction()
                        .setCustomAnimations(R.animator.fade_in, R.animator.fade_out)
                        .replace(android.R.id.content, mFragment)
                        .commit();
                mActive = true;
            } else {
                mActive = false;
            }
        }

        public TabContainer(int idx, int titleResId, Fragment frag) {
            this.idx = idx;
            this.mFragment = frag;
            ActionBar bar = getActionBar();
            bar.setBackgroundDrawable(new ColorDrawable(Color.WHITE));
            tab = bar.newTab()
                    .setText(titleResId)
                    .setTabListener(this);

        }

        @Override
        public void onTabSelected(Tab tab, FragmentTransaction ft) {
            if (mTabsActive) {
                if (idx < mLastTab) {
                    ft.setCustomAnimations(R.animator.fragment_slide_right_enter,
                            R.animator.fragment_slide_right_exit);
                } else if (idx > mLastTab) {
                    ft.setCustomAnimations(R.animator.fragment_slide_left_enter,
                            R.animator.fragment_slide_left_exit);
                }
            }

            mLastTab = idx;
            ft.replace(android.R.id.content, mFragment);
            mActive = true;
        }


    }
}







 /*
public class VPNProfileList extends ListFragment {

    private static final int MENU_ADD_PROFILE = 1;

    private ArrayAdapter<VpnProfile> mArrayadapter;

    public VpnProfile profile = null;

    private VPNConnector mConn;


    private class VPNArrayAdapter extends ArrayAdapter<VpnProfile> {

        public VPNArrayAdapter(Context context, int resource, int textViewResourceId) {
            super(context, resource, textViewResourceId);
        }

        @Override
        public View getView(final int position, View convertView, ViewGroup parent) {
            View v = super.getView(position, convertView, parent);

            View titleview = v.findViewById(R.id.vpn_list_item_left);
            titleview.setOnClickListener(new OnClickListener() {
                @Override
                public void onClick(View v) {
                    VpnProfile profile =(VpnProfile) getListAdapter().getItem(position);
                    startVPN(profile);
                }
            });

            View settingsview = v.findViewById(R.id.quickedit_settings);
            settingsview.setOnClickListener(new OnClickListener() {
                @Override
                public void onClick(View v) {
                    VpnProfile editProfile = (VpnProfile) getListAdapter().getItem(position);
                    editVPN(editProfile);
                }
            });

            return v;
        }
    }





    @Override
    public View onCreateView(LayoutInflater inflater, ViewGroup container,
                             Bundle savedInstanceState) {
        final View v = inflater.inflate(R.layout.vpn_profile_list, container,false);

        TextView newvpntext = (TextView) v.findViewById(R.id.add_new_vpn_hint);
        //newvpntext.setText(Html.fromHtml(getString(R.string.add_new_vpn_hint),new MiniImageGetter(),null));

        mArrayadapter = new VPNArrayAdapter(getActivity(), R.layout.vpn_list_item, R.id.vpn_item_title);
        //setListAdapter(mArrayadapter);
        Button server1 = (Button) v.findViewById(R.id.);
        //Button server2 = (Button) v.findViewById(R.id.server_two);

        final String text = getArguments().getString("status");
        server1.setText(text);


        server1.setOnClickListener(new OnClickListener() {
            @Override
            public void onClick(View view) {
                if(text.equals("Connect")) {
                    profile = ProfileManager.create("");
                    startVPN(profile);
                }else{
                    mConn.service.stopVPN();
                }
            }
        });




        mReconnectButton = (Button)v.findViewById(R.id.reconnect_button);
        mReconnectButton.setOnClickListener(new OnClickListener() {
            @Override
            public void onClick(View arg0) {
                if (mConn.service.getConnectionState() ==
                        OpenConnectManagementThread.STATE_DISCONNECTED) {
                    mConn.service.startReconnectActivity(getActivity());
                }
            }
        });



        return v;
    }



    class VpnProfileNameComperator implements Comparator<VpnProfile> {

        @Override
        public int compare(VpnProfile lhs, VpnProfile rhs) {
            return lhs.mName.compareTo(rhs.mName);
        }

    }

    @Override
    public void onResume() {
        super.onResume();

        // always refresh this on resume, as the list may have changed
        List<VpnProfile> allvpn = new ArrayList<VpnProfile>(ProfileManager.getProfiles());
        Collections.sort(allvpn);

        mArrayadapter.clear();
        mArrayadapter.addAll(allvpn);

        String s = FragCache.get("VPNProfileList", "mDialogEntry");
        if (s != null) {
            onAddProfileClicked(s);
        }
    }



    private void handleNewVPNEntry() {
        String name = mDialogEntry.getText().toString();

        mDialog.dismiss();
        mDialog = null;

        name = name.replaceAll("\\s", "");
        if (!name.equals("")) {
            FeedbackFragment.recordProfileAdd(getActivity());
            editVPN(ProfileManager.create(name));
        }
    }

    private void onAddProfileClicked(String savedEntry) {
        final Context context = getActivity();
        if (context != null) {
            View v = View.inflate(context, R.layout.add_new_vpn, null);

            mDialogEntry = (EditText)v.findViewById(R.id.entry);
            mDialogEntry.setText(savedEntry);

            AlertDialog.Builder builder = new AlertDialog.Builder(context)
                    .setTitle(R.string.menu_add_profile)
                    .setMessage(R.string.add_profile_hostname_prompt)
                    .setView(v);

            builder.setPositiveButton(android.R.string.ok,
                    new DialogInterface.OnClickListener() {
                        @Override
                        public void onClick(DialogInterface dialog, int which) {
                            handleNewVPNEntry();
                        }
                    });
            builder.setNegativeButton(android.R.string.cancel, null);

            EditText et = (EditText)v.findViewById(R.id.entry);
            et.setOnEditorActionListener(new TextView.OnEditorActionListener() {
                @Override
                public boolean onEditorAction(TextView textView, int actionId, KeyEvent keyEvent) {
                    if (actionId == EditorInfo.IME_ACTION_DONE ||
                            (keyEvent != null &&
                                    keyEvent.getKeyCode() == KeyEvent.KEYCODE_ENTER &&
                                    keyEvent.getAction() == KeyEvent.ACTION_DOWN)) {
                        handleNewVPNEntry();
                        return true;
                    } else {
                        return false;
                    }
                }
            });

            mDialog = builder.create();

            mDialog.setOnDismissListener(new DialogInterface.OnDismissListener() {
                @Override
                public void onDismiss(DialogInterface dialog) {
                    mDialog = null;
                }
            });

            mDialog.show();

            // Block user from entering an empty hostname

            final Button okButton = mDialog.getButton(AlertDialog.BUTTON_POSITIVE);
            okButton.setEnabled(!savedEntry.equals(""));

            mDialogEntry.addTextChangedListener(new TextWatcher() {
                @Override
                public void afterTextChanged(Editable arg0) {
                    okButton.setEnabled(mDialogEntry.getText().length() != 0);
                }

                @Override
                public void beforeTextChanged(CharSequence s, int start, int count, int after) {
                }

                @Override
                public void onTextChanged(CharSequence s, int start, int before, int count) {
                }
            });
        }

    }

    private void editVPN(VpnProfile profile) {
        String pfx = getActivity().getPackageName();
        Intent vprefintent = new Intent(getActivity(), ConnectionEditorActivity.class)
                .putExtra(pfx + ".profileUUID", profile.getUUID().toString())
                .putExtra(pfx + ".profileName", profile.getName());

        startActivity(vprefintent);
    }

    private void startVPN(VpnProfile profile) {
        Intent intent = new Intent(getActivity(), GrantPermissionsActivity.class);
        String pkg = getActivity().getPackageName();

        intent.putExtra(pkg + GrantPermissionsActivity.EXTRA_UUID, profile.getUUID().toString());
        intent.setAction(Intent.ACTION_MAIN);
        startActivity(intent);
    }
}






















 */