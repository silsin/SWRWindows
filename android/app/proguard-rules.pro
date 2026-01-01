# Flutter specific rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Keep VPN related classes
-keep class com.example.mega_vpn.** { *; }

# openvpn_flutter package - let the plugin handle its own ProGuard rules
# OpenVPN Flutter plugin removed - now using native VpnConnector
# -keep class id.laskarmedia.openvpn_flutter.** { *; }

# Handle BouncyCastle/SpongyCastle conflicts with aggressive rules
-keep class org.bouncycastle.** { *; }
-keep class org.spongycastle.** { *; }
-dontwarn org.bouncycastle.**
-dontwarn org.spongycastle.**

# Force R8 to use only one version of BouncyCastle classes
-keep,allowshrinking,allowoptimization class org.bouncycastle.util.encoders.Base64
-keep,allowshrinking,allowoptimization class org.spongycastle.util.encoders.Base64

# Exclude duplicate BouncyCastle classes from R8 processing
-keep class org.bouncycastle.util.encoders.Base64 { *; }
-keep class org.spongycastle.util.encoders.Base64 { *; }

# Additional rules to handle duplicate class conflicts
-dontwarn org.bouncycastle.util.encoders.Base64
-dontwarn org.spongycastle.util.encoders.Base64

# Force keep all BouncyCastle classes to prevent conflicts
-keep class org.bouncycastle.** { *; }
-keepclassmembers class org.bouncycastle.** { *; }
-keep class org.spongycastle.** { *; }
-keepclassmembers class org.spongycastle.** { *; }

# QR Code scanner rules
-keep class net.sourceforge.zbar.** { *; }
-keep class com.journeyapps.barcodescanner.** { *; }

# Maps and location
-keep class org.osmdroid.** { *; }
-keep class com.mapbox.** { *; }

# Provider state management
-keep class * extends androidx.lifecycle.ViewModel { *; }
-keep class * extends androidx.lifecycle.ViewModelProvider { *; }

# Shared preferences
-keep class androidx.preference.** { *; }

# Remove debug logs in release
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
}

# Optimize string operations
-optimizations !code/simplification/arithmetic,!code/simplification/cast,!field/*,!class/merging/*
-optimizationpasses 5
-allowaccessmodification

# Remove unused code
-dontwarn android.support.**
-dontwarn androidx.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep enum values
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep Parcelable implementations
-keepclassmembers class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# Keep Serializable classes
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Remove unused attributes
-keepattributes SourceFile,LineNumberTable,*Annotation*

# Optimize reflection
-keepattributes Signature
-keepattributes *Annotation*

# CRITICAL: Keep OpenConnect/Cisco VPN JNI fields - Required by native library
-keep class org.infradead.libopenconnect.** { *; }
-keepclassmembers class org.infradead.libopenconnect.** { *; }

# MUST keep these JNI fields or native library will crash
-keepclassmembers class org.infradead.libopenconnect.LibOpenConnect {
    long libctx;
    boolean canceled;
    java.lang.Object asyncLock;
}

# Keep OpenConnectManagementThread and its inner AndroidOC class for JNI
-keep class com.reactopenconnect.core.OpenConnectManagementThread { *; }
-keep class com.reactopenconnect.core.OpenConnectManagementThread$** { *; }
-keepclassmembers class com.reactopenconnect.core.OpenConnectManagementThread$** {
    *;
}

# CRITICAL: Keep OpenVPN native methods and JNI classes
-keep class net.openvpn.ovpn3.** { *; }
-keepclassmembers class net.openvpn.ovpn3.** { *; }
-keep class net.openvpn.ovpn3opencliJNI { *; }
-keepclassmembers class net.openvpn.ovpn3opencliJNI { *; }

# Keep all OpenVPN JNI native methods
-keepclassmembers class net.openvpn.ovpn3opencliJNI {
    public static *** *(...);
}

# Keep OpenVPN ClientAPI classes
-keep class net.openvpn.ovpn3.ClientAPI.** { *; }
-keepclassmembers class net.openvpn.ovpn3.ClientAPI.** { *; }

# Keep OpenVPN OpenVPNClient classes
-keep class net.openvpn.ovpn3.OpenVPNClient.** { *; }
-keepclassmembers class net.openvpn.ovpn3.OpenVPNClient.** { *; }

# Keep all native methods in OpenVPN classes
-keepclassmembers class net.openvpn.ovpn3.** {
    native <methods>;
}

# Keep OpenVPN SwingDirector classes
-keep class net.openvpn.ovpn3.SwingDirector.** { *; }
-keepclassmembers class net.openvpn.ovpn3.SwingDirector.** { *; }

# Keep all OpenVPN JNI method names to prevent obfuscation
-keepnames class net.openvpn.ovpn3opencliJNI {
    public static *** *(...);
}

# Keep OpenVPN native library methods
-keepclassmembers class net.openvpn.ovpn3opencliJNI {
    public static boolean SwingDirector_clientAPI_OpenVPNClient_tun_builder_new(...);
    public static *** *(...);
}

# Additional OpenVPN protection rules
-keep class de.blinkt.openvpn.** { *; }
-keepclassmembers class de.blinkt.openvpn.** { *; }

# Keep OpenVPN core classes
-keep class de.blinkt.openvpn.core.** { *; }
-keepclassmembers class de.blinkt.openvpn.core.** { *; }

# Keep OpenVPN API classes
-keep class de.blinkt.openvpn.api.** { *; }
-keepclassmembers class de.blinkt.openvpn.api.** { *; }

# Keep all OpenVPN native methods
-keepclassmembers class de.blinkt.openvpn.** {
    native <methods>;
}

# Keep OpenVPN service classes
-keep class de.blinkt.openvpn.core.OpenVPNService { *; }
-keep class de.blinkt.openvpn.core.OpenVPNStatusService { *; }

# Keep OpenVPN connection classes
-keep class de.blinkt.openvpn.core.VpnStatus { *; }
-keepclassmembers class de.blinkt.openvpn.core.VpnStatus { *; }

# Keep OpenVPN profile classes
-keep class de.blinkt.openvpn.core.ProfileManager { *; }
-keepclassmembers class de.blinkt.openvpn.core.ProfileManager { *; } 