# R8 Configuration for openvpn_flutter package
# The openvpn_flutter plugin handles its own ProGuard/R8 rules

# Basic optimization settings
-ignorewarnings
-dontwarn org.bouncycastle.**
-dontwarn org.spongycastle.**

# Keep openvpn_flutter classes
# OpenVPN Flutter plugin removed - now using native VpnConnector
# -keep class id.laskarmedia.openvpn_flutter.** { *; }

# Keep all VPN related classes
-keep class org.bouncycastle.** { *; }
-keep class org.spongycastle.** { *; }
