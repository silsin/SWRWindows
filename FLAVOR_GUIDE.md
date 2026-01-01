# 🚀 FoxVPN Multi-Environment Flavor Guide

## 📱 Overview

This project now supports 4 different environments through Android flavors:

- **CloudIOS** - Blue theme, CloudIOS API
- **IBSng** - Green theme, IBSng API
- **SWR** - Orange theme, SWR API
- **Custom** - Purple theme, Custom API

## 🏗️ Architecture

### **Flavor Structure**

```
lib/
├── main.dart              # Default (CloudIOS)
├── main_cloudios.dart     # CloudIOS flavor
├── main_ibsng.dart        # IBSng flavor
├── main_swr.dart          # SWR flavor
├── main_custom.dart       # Custom flavor
├── config/
│   └── environment_config.dart  # Environment configuration
└── services/
    └── api_service.dart   # API service using environment config
```

### **Android Configuration**

```kotlin
// android/app/build.gradle.kts
productFlavors {
    cloudios { /* CloudIOS config */ }
    ibsng { /* IBSng config */ }
    swr { /* SWR config */ }
    custom { /* Custom config */ }
}
```

## 🎯 Environment Differences

### **1. CloudIOS Environment**

- **App Name**: FoxVPN CloudIOS
- **Package ID**: com.example.fox_vpn.cloudios
- **API Base**: https://api.cloudios.com/v1
- **Theme**: Blue
- **Auth**: Bearer token
- **Timeout**: 30 seconds

### **2. IBSng Environment**

- **App Name**: FoxVPN IBSng
- **Package ID**: com.example.fox_vpn.ibsng
- **API Base**: https://api.ibsng.com/v2
- **Theme**: Green
- **Auth**: X-API-Key header
- **Timeout**: 45 seconds

### **3. SWR Environment**

- **App Name**: FoxVPN SWR
- **Package ID**: com.example.fox_vpn.swr
- **API Base**: https://api.swr.com/v1
- **Theme**: Orange
- **Auth**: Basic auth
- **Timeout**: 25 seconds

### **4. Custom Environment**

- **App Name**: FoxVPN Custom
- **Package ID**: com.example.fox_vpn.custom
- **API Base**: https://your-custom-api.com/v1
- **Theme**: Purple
- **Auth**: Custom header
- **Timeout**: 60 seconds

## 🛠️ Building Different Flavors

### **Method 1: Using Build Scripts (Recommended)**

#### **CloudIOS Build**

```bash
build_cloudios.bat
```

#### **IBSng Build**

```bash
build_ibsng.bat
```

#### **SWR Build**

```bash
build_swr.bat
```

#### **Custom Build**

```bash
build_custom.bat
```

### **Method 2: Manual Commands**

#### **Build Single APK**

```bash
# CloudIOS
flutter build apk --flavor cloudios --release

# IBSng
flutter build apk --flavor ibsng --release

# SWR
flutter build apk --flavor swr --release

# Custom
flutter build apk --flavor custom --release
```

#### **Build Split APKs (Recommended for Play Store)**

```bash
# CloudIOS
flutter build apk --flavor cloudios --release --split-per-abi

# IBSng
flutter build apk --flavor ibsng --release --split-per-abi

# SWR
flutter build apk --flavor swr --release --split-per-abi

# Custom
flutter build apk --flavor custom --release --split-per-abi
```

#### **Build App Bundle (Best for Play Store)**

```bash
# CloudIOS
flutter build appbundle --flavor cloudios --release

# IBSng
flutter build appbundle --flavor ibsng --release

# SWR
flutter build appbundle --flavor swr --release

# Custom
flutter build appbundle --flavor custom --release
```

## 🚀 Running Different Flavors

### **Debug Mode**

```bash
# CloudIOS
flutter run --flavor cloudios

# IBSng
flutter run --flavor ibsng

# SWR
flutter run --flavor swr

# Custom
flutter run --flavor custom
```

### **Release Mode**

```bash
# CloudIOS
flutter run --flavor cloudios --release

# IBSng
flutter run --flavor ibsng --release

# SWR
flutter run --flavor swr --release

# Custom
flutter run --flavor custom --release
```

## 📱 Output Files

### **CloudIOS**

- `app-cloudios-release.apk` (Single APK)
- `app-cloudios-armeabi-v7a-release.apk` (32-bit ARM)
- `app-cloudios-arm64-v8a-release.apk` (64-bit ARM)
- `app-cloudios-x86_64-release.apk` (64-bit x86)

### **IBSng**

- `app-ibsng-release.apk` (Single APK)
- `app-ibsng-armeabi-v7a-release.apk` (32-bit ARM)
- `app-ibsng-arm64-v8a-release.apk` (64-bit ARM)
- `app-ibsng-x86_64-release.apk` (64-bit x86)

### **SWR**

- `app-swr-release.apk` (Single APK)
- `app-swr-armeabi-v7a-release.apk` (32-bit ARM)
- `app-swr-arm64-v8a-release.apk` (64-bit ARM)
- `app-swr-x86_64-release.apk` (64-bit x86)

### **Custom**

- `app-custom-release.apk` (Single APK)
- `app-custom-armeabi-v7a-release.apk` (32-bit ARM)
- `app-custom-arm64-v8a-release.apk` (64-bit ARM)
- `app-custom-x86_64-release.apk` (64-bit x86)

## 🔧 Configuration

### **Environment Configuration**

```dart
// lib/config/environment_config.dart
class EnvironmentConfig {
  static Environment _currentEnvironment = Environment.cloudios;

  static String get baseUrl {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return 'https://api.cloudios.com/v1';
      case Environment.ibsng:
        return 'https://api.ibsng.com/v2';
      // ... etc
    }
  }
}
```

### **API Service Usage**

```dart
// lib/services/api_service.dart
final apiService = ApiService();

// Login (automatically uses correct environment)
await apiService.login(
  username: 'user',
  password: 'pass',
);

// Get VPN servers (automatically uses correct endpoint)
final servers = await apiService.getVpnServers();
```

## 🎨 Visual Differences

### **App Icons & Names**

Each flavor has different:

- App name in launcher
- Package identifier
- Version name suffix
- Theme colors

### **Theme Colors**

- **CloudIOS**: Blue (#2196F3)
- **IBSng**: Green (#4CAF50)
- **SWR**: Orange (#FF9800)
- **Custom**: Purple (#9C27B0)

## 🔐 Security

### **API Keys**

Each environment has its own API key configuration:

```dart
static String get apiKey {
  switch (_currentEnvironment) {
    case Environment.cloudios:
      return 'cloudios_api_key_here';
    case Environment.ibsng:
      return 'ibsng_api_key_here';
    // ... etc
  }
}
```

### **Authentication Methods**

- **CloudIOS**: Bearer token
- **IBSng**: X-API-Key header
- **SWR**: Basic auth
- **Custom**: Custom header

## 📊 API Endpoints

### **Authentication**

- **CloudIOS**: `/auth/login`
- **IBSng**: `/user/login`
- **SWR**: `/authentication`
- **Custom**: `/login`

### **VPN Servers**

- **CloudIOS**: `/servers/vpn`
- **IBSng**: `/servers`
- **SWR**: `/vpn/servers`
- **Custom**: `/servers`

### **User Profile**

- **CloudIOS**: `/user/profile`
- **IBSng**: `/profile`
- **SWR**: `/user`
- **Custom**: `/profile`

### **Subscriptions**

- **CloudIOS**: `/subscriptions`
- **IBSng**: `/plans`
- **SWR**: `/subscription`
- **Custom**: `/plans`

### **QR Codes**

- **CloudIOS**: `/qr/generate`
- **IBSng**: `/qr/create`
- **SWR**: `/qr`
- **Custom**: `/qr`

## 🚀 Deployment

### **Play Store**

Use App Bundle for best results:

```bash
flutter build appbundle --flavor cloudios --release
flutter build appbundle --flavor ibsng --release
flutter build appbundle --flavor swr --release
flutter build appbundle --flavor custom --release
```

### **Direct Distribution**

Use single APK:

```bash
flutter build apk --flavor cloudios --release
flutter build apk --flavor ibsng --release
flutter build apk --flavor swr --release
flutter build apk --flavor custom --release
```

### **Enterprise**

Use split APKs for better user experience:

```bash
flutter build apk --flavor cloudios --release --split-per-abi
flutter build apk --flavor ibsng --release --split-per-abi
flutter build apk --flavor swr --release --split-per-abi
flutter build apk --flavor custom --release --split-per-abi
```

## 🔍 Troubleshooting

### **Common Issues**

1. **Flavor not found**

   - Make sure you're using the correct flavor name
   - Check that build.gradle.kts has the flavor defined

2. **API calls failing**

   - Verify the environment is set correctly
   - Check API keys and endpoints in environment_config.dart

3. **Build errors**

   - Run `flutter clean` before building
   - Check for missing dependencies

4. **App not installing**
   - Uninstall previous version first
   - Different flavors have different package IDs

## 📞 Support

For issues with specific environments:

1. Check the environment configuration
2. Verify API endpoints are correct
3. Test with debug builds first
4. Check network connectivity

---

**Happy Building! 🚀**
