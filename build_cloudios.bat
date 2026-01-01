@echo off
echo ========================================
echo Building FoxVPN CloudIOS APK
echo ========================================

echo.
echo Step 1: Cleaning previous builds...
flutter clean

echo.
echo Step 2: Getting dependencies...
flutter pub get

echo.
echo Step 3: Building CloudIOS release APK...
flutter build apk --flavor cloudios --release --split-per-abi

echo.
echo Step 4: Building CloudIOS single APK...
flutter build apk --flavor cloudios --release

echo.
echo ========================================
echo CloudIOS Build Complete!
echo ========================================
echo.
echo APK files created in:
echo - Single APK: build\app\outputs\flutter-apk\app-cloudios-release.apk
echo - Split APKs: build\app\outputs\flutter-apk\
echo   - app-cloudios-armeabi-v7a-release.apk
echo   - app-cloudios-arm64-v8a-release.apk
echo   - app-cloudios-x86_64-release.apk
echo.
echo Environment: CloudIOS
echo API Base URL: https://api.cloudios.com/v1
echo.
pause 