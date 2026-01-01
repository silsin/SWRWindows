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

package com.reactopenconnect;

import android.app.AlertDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.content.SharedPreferences;
import android.text.InputType;
import android.text.method.PasswordTransformationMethod;
import android.util.Log;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup.LayoutParams;
import android.view.inputmethod.EditorInfo;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Spinner;
import android.widget.TextView;

import org.infradead.libopenconnect.LibOpenConnect;

import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

import com.reactopenconnect.core.UserDialog;

import com.myvpn.app.R;



public class AuthFormHandler extends UserDialog
		implements DialogInterface.OnClickListener, DialogInterface.OnDismissListener {

    public static final String TAG = "OpenConnect";

	private LibOpenConnect.AuthForm mForm;
	private Context mContext;
	private boolean isOK;
	private AlertDialog mAlert;

	private CheckBox savePassword = null;
	private boolean noSave = false;
	private String formPfx;

	private int batchMode = BATCH_MODE_DISABLED;
	private boolean mAuthgroupSet;
	private boolean mAllFilled = true;

	private TextView mFirstEmptyText;
	private TextView mFirstText;
	private Credentials mUserCredentials;

	private static final int BATCH_MODE_DISABLED = 0;
	private static final int BATCH_MODE_EMPTY_ONLY = 1;
	private static final int BATCH_MODE_ENABLED = 2;
	private static final int BATCH_MODE_ABORTED = 3;
	private boolean isPassVerified = false;

	public AuthFormHandler(SharedPreferences prefs, LibOpenConnect.AuthForm form, boolean authgroupSet,
                           String lastFormDigest) {
		super(prefs);

		mForm = form;
		mAuthgroupSet = authgroupSet;
		formPfx = getFormPrefix(mForm);
		noSave = getBooleanPref("disable_username_caching");

		String s = getStringPref("batch_mode");
		if (s.equals("empty_only")) {
			batchMode = BATCH_MODE_EMPTY_ONLY;
		} else if (s.equals("enabled")) {
			batchMode = BATCH_MODE_ENABLED;
		}







    }

	public String getFormDigest() {
		return formPfx;
	}
	public void setCredentials(Credentials credentials) {
		this.mUserCredentials = credentials;
	}

	@Override
	public void onDismiss(DialogInterface dialog) {
		// catches OK, Cancel, and Back button presses
		if (isOK) {
			saveAndStore();
		}
		finish(isOK ? LibOpenConnect.OC_FORM_RESULT_OK : LibOpenConnect.OC_FORM_RESULT_CANCELLED);
	}

	@Override
	public void onClick(DialogInterface dialog, int which) {
		if (which == DialogInterface.BUTTON_POSITIVE) {
			isOK = true;
		}
	}

	private String digest(String s) {
		String out = "";
		if (s == null) {
			s = "";
		}
		try {
			MessageDigest digest = MessageDigest.getInstance("MD5");
			StringBuilder sb = new StringBuilder();
			byte d[] = digest.digest(s.getBytes("UTF-8"));
			for (byte dd : d) {
				sb.append(String.format("%02x", dd));
			}
			out = sb.toString();
		} catch (Exception e) {
			Log.e(TAG, "MessageDigest failed", e);
		}
		return out;
	}

	private String getOptDigest(LibOpenConnect.FormOpt opt) {
		StringBuilder in = new StringBuilder();

		switch (opt.type) {
		case LibOpenConnect.OC_FORM_OPT_SELECT:
			for (LibOpenConnect.FormChoice ch : opt.choices) {
				in.append(digest(ch.name));
				in.append(digest(ch.label));
			}
			/* falls through */
		case LibOpenConnect.OC_FORM_OPT_TEXT:
		case LibOpenConnect.OC_FORM_OPT_PASSWORD:
			in.append(":" + Integer.toString(opt.type) + ":");
			in.append(digest(opt.name));
			in.append(digest(opt.label));
		}
		return digest(in.toString());
	}

	private String getFormPrefix(LibOpenConnect.AuthForm form) {
		StringBuilder in = new StringBuilder();

		for (LibOpenConnect.FormOpt opt : form.opts) {
			in.append(getOptDigest(opt));
		}
		return "FORMDATA-" + digest(in.toString()) + "-";
	}

	private void fixPadding(View v) {
	}

	private LinearLayout.LayoutParams fillWidth =
			new LinearLayout.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT);

	private LinearLayout newHorizLayout(String label) {
		LinearLayout ll = new LinearLayout(mContext);
		ll.setOrientation(LinearLayout.HORIZONTAL);
		ll.setLayoutParams(fillWidth);
		fixPadding(ll);

		TextView tv = new TextView(mContext);
		tv.setText(label);
		ll.addView(tv);

		return ll;
	}

	private LinearLayout newTextBlank(LibOpenConnect.FormOpt opt, String defval) {
		LinearLayout ll = newHorizLayout(opt.label);

		TextView tv = new EditText(mContext);
		tv.setLayoutParams(fillWidth);
		if (defval == null) {
			defval = opt.value != null ? opt.value : "";
		}
		tv.setText(defval);

		if (mFirstEmptyText == null && defval.equals("")) {
			mFirstEmptyText = tv;
		}
		if (mFirstText == null) {
			mFirstText = tv;
		}

		int baseType = (opt.flags & LibOpenConnect.OC_FORM_OPT_NUMERIC) != 0 ?
				InputType.TYPE_CLASS_NUMBER : InputType.TYPE_CLASS_TEXT;
		if (opt.type == LibOpenConnect.OC_FORM_OPT_PASSWORD) {
			tv.setInputType(baseType | InputType.TYPE_TEXT_VARIATION_PASSWORD);
			tv.setTransformationMethod(PasswordTransformationMethod.getInstance());
		} else {
			tv.setInputType(baseType | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);
		}
		tv.setOnEditorActionListener(new TextView.OnEditorActionListener() {
			@Override
			public boolean onEditorAction(TextView textView, int actionId, KeyEvent keyEvent) {
				if (actionId == EditorInfo.IME_ACTION_DONE ||
						(keyEvent != null &&
								keyEvent.getKeyCode() == KeyEvent.KEYCODE_ENTER &&
								keyEvent.getAction() == KeyEvent.ACTION_DOWN)) {
					isOK = true;
					mAlert.dismiss();
					return true;
				} else {
					return false;
				}
			}
		});

		opt.userData = tv;
		ll.addView(tv);
		return ll;
	}

	private void spinnerSelect(LibOpenConnect.FormOpt opt, int index) {
		LibOpenConnect.FormChoice fc = opt.choices.get((int)index);
		String s = fc.name != null ? fc.name : "";

		if (opt.userData == null) {
			// first run
			opt.userData = s;
		} else if (!s.equals(opt.userData)) {
			opt.value = s;
			mAlert.dismiss();
			finish(LibOpenConnect.OC_FORM_RESULT_NEWGROUP);
		}
	}

	private LinearLayout newDropdown(final LibOpenConnect.FormOpt opt, int selection) {
		List<String> choiceList = new ArrayList<String>();

	    ArrayAdapter<String> adapter = new ArrayAdapter<String>(mContext,
	    		android.R.layout.simple_spinner_item, choiceList);
	    adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);

	    for (LibOpenConnect.FormChoice fc : opt.choices) {
	    	choiceList.add(fc.label);
	    };

		Spinner sp = new Spinner(mContext);
		sp.setAdapter(adapter);
		sp.setLayoutParams(fillWidth);

		sp.setSelection(selection);
		spinnerSelect(opt, selection);

		sp.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {

			@Override
			public void onItemSelected(AdapterView<?> parent, View view,
                                       int position, long id) {
				spinnerSelect(opt, (int)id);
			}

			@Override
			public void onNothingSelected(AdapterView<?> arg0) {
			}
		});

		LinearLayout ll = newHorizLayout(opt.label);
		ll.addView(sp);

		return ll;
	}

	private CheckBox newSavePasswordView(boolean isChecked) {
		CheckBox cb = new CheckBox(mContext);
		cb.setText(R.string.save_password);
		cb.setChecked(isChecked);
		fixPadding(cb);
		return cb;
	}
	private void saveAndStore() {
		Iterator it = this.mForm.opts.iterator();
		while (it.hasNext()) {
			LibOpenConnect.FormOpt formOpt = (LibOpenConnect.FormOpt) it.next();
			if ((formOpt.flags & 1) == 0) {
				switch (formOpt.type) {
					case 1:
						TextView textView = (TextView) formOpt.userData;
						Credentials credentials = this.mUserCredentials;
						if (credentials == null) {
							break;
						} else {
							String str = credentials.username;
							if (!this.noSave) {
								StringBuilder sb = new StringBuilder();
								sb.append(this.formPfx);
								sb.append(getOptDigest(formOpt));
								setStringPref(sb.toString(), str);
							}
							formOpt.value = str;
							break;
						}
					case 2:
						TextView textView2 = (TextView) formOpt.userData;
						Credentials credentials2 = this.mUserCredentials;
						if (credentials2 == null) {
							break;
						} else {
							String str2 = credentials2.password;
							CheckBox checkBox = this.savePassword;
							if (checkBox != null) {
								boolean isChecked = checkBox.isChecked();
								StringBuilder sb2 = new StringBuilder();
								sb2.append(this.formPfx);
								sb2.append(getOptDigest(formOpt));
								setStringPref(sb2.toString(), isChecked ? str2 : "");
								StringBuilder sb3 = new StringBuilder();
								sb3.append(this.formPfx);
								sb3.append("savePass");
								setStringPref(sb3.toString(), isChecked ? "true" : "false");
							}
							formOpt.value = str2;
							break;
						}
					case 3:
						String str3 = (String) formOpt.userData;
						if (!this.noSave) {
							StringBuilder sb4 = new StringBuilder();
							sb4.append(this.formPfx);
							sb4.append(getOptDigest(formOpt));
							setStringPref(sb4.toString(), str3);
							if ("group_list".equals(formOpt.name)) {
								setStringPref("authgroup", str3);
							}
						}
						formOpt.value = str3;
						break;
				}
			}
		}
	}
	/*
	private void saveAndStore() {
		for (LibOpenConnect.FormOpt opt : mForm.opts) {
			if ((opt.flags & LibOpenConnect.OC_FORM_OPT_IGNORE) != 0) {
				continue;
			}
			switch (opt.type) {
			case LibOpenConnect.OC_FORM_OPT_TEXT: {
				TextView tv = (TextView)opt.userData;
				String s = "nodevpn";//tv.getText().toString();
				if (!noSave) {
					setStringPref(formPfx + getOptDigest(opt), s);
				}
				opt.value = s;
				break;
			}
			case LibOpenConnect.OC_FORM_OPT_PASSWORD: {
				TextView tv = (TextView)opt.userData;
				String s = "nodevpn";//tv.getText().toString();
				if (savePassword != null) {
					boolean checked = savePassword.isChecked();
					setStringPref(formPfx + getOptDigest(opt), checked ? s : "");
					setStringPref(formPfx + "savePass", checked ? "true" : "false");
				}
				opt.value = s;
				break;
			}
			case LibOpenConnect.OC_FORM_OPT_SELECT:
				String s = (String)opt.userData;
				if (!noSave) {
					setStringPref(formPfx + getOptDigest(opt), s);
					if ("group_list".equals(opt.name)) {
						setStringPref("authgroup", s);
					}
				}
				opt.value = s;
				break;
			}
		}
	}
*/
	// If the user had saved a preferred authgroup, submit a NEWGROUP request before rendering the form
	public boolean setAuthgroup() {
		LibOpenConnect.FormOpt opt = mForm.authgroupOpt;
		if (opt == null) {
			return false;
		}

		String authgroup = getStringPref("authgroup");
		if (authgroup.equals("")) {
			return false;
		}

		LibOpenConnect.FormChoice selected = opt.choices.get(mForm.authgroupSelection);
		if (mAuthgroupSet || authgroup.equals(selected.name)) {
			// already good to go
			opt.value = authgroup;
			return false;
		}
		for (LibOpenConnect.FormChoice ch : opt.choices) {
			if (authgroup.equals(ch.name)) {
				opt.value = authgroup;
				return true;
			}
		}
		Log.w(TAG, "saved authgroup '" + authgroup + "' not present in " + opt.name + " dropdown");
		return false;
	}

	public boolean SkipDialog(Credentials credentials) {
		if (credentials == null) {
			return false;
		}
		this.mUserCredentials = credentials;
		saveAndStore();
		finish(Integer.valueOf(0));
		return true;
	}



	public Object earlyReturn() {
        SkipDialog(mUserCredentials);
/*
        if (setAuthgroup()) {
			return LibOpenConnect.OC_FORM_RESULT_NEWGROUP;
		}
		if (batchMode != BATCH_MODE_EMPTY_ONLY && batchMode != BATCH_MODE_ENABLED) {
			return null;
		}
*/
		// do a quick pass through all prompts to see if we can fill in the
		// answers without bugging the user
        /*
		for (LibOpenConnect.FormOpt opt : mForm.opts) {
			if ((opt.flags & LibOpenConnect.OC_FORM_OPT_IGNORE) != 0) {
				continue;
			}
			switch (opt.type) {
			case LibOpenConnect.OC_FORM_OPT_PASSWORD:
			case LibOpenConnect.OC_FORM_OPT_TEXT:
				String defval = noSave ? "" : getStringPref(formPfx + getOptDigest(opt));
				if (defval.equals("")) {
					return null;
				}
				opt.value = defval;
				break;
			case LibOpenConnect.OC_FORM_OPT_SELECT:
				if (opt.value == null) {
					return null;
				}
				break;
			}
		}
		*/

		return LibOpenConnect.OC_FORM_RESULT_OK;
	}



























    public void onStart(Context context) {
		String str;
		int i;
		String str2;
		super.onStart(context);
		this.mContext = context;
		this.isOK = false;
		float f = this.mContext.getResources().getDisplayMetrics().density;
		LinearLayout linearLayout = new LinearLayout(this.mContext);
		linearLayout.setOrientation(LinearLayout.VERTICAL);
		int i2 = (int) (2.0f * f);
		linearLayout.setPadding((int) (14.0f * f), i2, (int) (f * 10.0f), i2);
		this.mFirstEmptyText = null;
		this.mFirstText = null;
		Iterator it = this.mForm.opts.iterator();
		boolean z = false;
		boolean z2 = false;
		while (it.hasNext()) {
			LibOpenConnect.FormOpt formOpt = (LibOpenConnect.FormOpt) it.next();
			if ((formOpt.flags & 1) == 0) {
				switch (formOpt.type) {
					case 1:
						break;
					case 2:
						z = true;
						break;
					case 3:
						if (formOpt.choices.size() != 0) {
							if (formOpt == this.mForm.authgroupOpt) {
								i = this.mForm.authgroupSelection;
							} else {
								if (this.noSave) {
									str2 = "";
								} else {
									StringBuilder sb = new StringBuilder();
									sb.append(this.formPfx);
									sb.append(getOptDigest(formOpt));
									str2 = getStringPref(sb.toString());
								}
								int i3 = 0;
								for (int i4 = 0; i4 < formOpt.choices.size(); i4++) {
									if (((LibOpenConnect.FormChoice) formOpt.choices.get(i4)).name.equals(str2)) {
										i3 = i4;
									}
								}
								i = i3;
							}
							linearLayout.addView(newDropdown(formOpt, i));
							z2 = true;
							break;
						} else {
							continue;
						}
				}
				if (this.noSave) {
					str = "";
				} else {
					StringBuilder sb2 = new StringBuilder();
					sb2.append(this.formPfx);
					sb2.append(getOptDigest(formOpt));
					str = getStringPref(sb2.toString());
				}
				if (str.equals("")) {
					if (formOpt.value == null || formOpt.value.equals("")) {
						this.mAllFilled = false;
					} else {
						str = formOpt.value;
					}
				}
				linearLayout.addView(newTextBlank(formOpt, str));
				z2 = true;
			}
		}
		if (z && !this.noSave) {
			StringBuilder sb3 = new StringBuilder();
			sb3.append(this.formPfx);
			sb3.append("savePass");
			this.savePassword = newSavePasswordView(!getStringPref(sb3.toString()).equals("false"));
			linearLayout.addView(this.savePassword);
		}
		int i5 = this.batchMode;
		if (i5 == 3) {
			finish(Integer.valueOf(1));
		} else if ((i5 != 1 || !this.mAllFilled) && this.batchMode != 2 && z2) {
			this.mAlert = new AlertDialog.Builder(this.mContext).setView(linearLayout).setTitle(this.mContext.getString(R.string.login_title, new Object[]{getStringPref("profile_name")})).setPositiveButton(R.string.ok, this).setNegativeButton(R.string.cancel, this).create();
			this.mAlert.setOnDismissListener(this);
			if (this.mForm.message != null) {
				String trim = this.mForm.message.trim();
				if (trim.length() > 128) {
					trim = trim.substring(0, 128);
				}
				if (trim.length() > 0) {
					this.mAlert.setMessage(trim);
				}
			}
			if (SkipDialog(this.mUserCredentials)) {
				this.mAlert = null;
				return;
			}
			this.mAlert.show();
			TextView textView = this.mFirstEmptyText;
			if (textView == null) {
				textView = this.mFirstText;
			}
			if (textView != null) {
				textView.append("");
				textView.requestFocus();
			}
		} else {
			saveAndStore();
			finish(Integer.valueOf(0));
		}
	}










	public void onStop(Context context) {
		super.onStop(context);
		if (mAlert != null) {
			saveAndStore();
			mAlert.dismiss();
			mAlert = null;
		}
	}
}
