@echo off
echo ========================================
echo Building FoxVPN IBSng APK
echo ========================================

echo.
echo Step 1: Cleaning previous builds...
flutter clean

echo.
echo Step 2: Getting dependencies...
flutter pub get

echo.
echo Step 3: Building IBSng release APK...
flutter build apk --flavor ibsng --release --split-per-abi

echo.
echo Step 4: Building IBSng single APK...
flutter build apk --flavor ibsng --release

echo.
echo ========================================
echo IBSng Build Complete!
echo ========================================
echo.
echo APK files created in:
echo - Single APK: build\app\outputs\flutter-apk\app-ibsng-release.apk
echo - Split APKs: build\app\outputs\flutter-apk\
echo   - app-ibsng-armeabi-v7a-release.apk
echo   - app-ibsng-arm64-v8a-release.apk
echo   - app-ibsng-x86_64-release.apk
echo.
echo Environment: IBSng
echo API Base URL: https://api.ibsng.com/v2
echo.
pause 