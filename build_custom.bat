@echo off
echo ========================================
echo Building FoxVPN Custom APK
echo ========================================

echo.
echo Step 1: Cleaning previous builds...
flutter clean

echo.
echo Step 2: Getting dependencies...
flutter pub get

echo.
echo Step 3: Building Custom release APK...
flutter build apk --flavor custom --release --split-per-abi

echo.
echo Step 4: Building Custom single APK...
flutter build apk --flavor custom --release

echo.
echo ========================================
echo Custom Build Complete!
echo ========================================
echo.
echo APK files created in:
echo - Single APK: build\app\outputs\flutter-apk\app-custom-release.apk
echo - Split APKs: build\app\outputs\flutter-apk\
echo   - app-custom-armeabi-v7a-release.apk
echo   - app-custom-arm64-v8a-release.apk
echo   - app-custom-x86_64-release.apk
echo.
echo Environment: Custom
echo API Base URL: https://your-custom-api.com/v1
echo.
pause 