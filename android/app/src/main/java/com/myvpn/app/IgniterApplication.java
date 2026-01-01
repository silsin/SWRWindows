package com.myvpn.app;

import android.app.Application;

public class IgniterApplication extends Application {
    public static IgniterApplication inc;
    
    @Override
    public void onCreate() {
        super.onCreate();
        inc = this;
    }
}

