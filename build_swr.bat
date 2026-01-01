@echo off
echo ========================================
echo Building FoxVPN SWR APK
echo ========================================

echo.
echo Step 1: Cleaning previous builds...
flutter clean

echo.
echo Step 2: Getting dependencies...
flutter pub get

echo.
echo Step 3: Building SWR release APK...
flutter build apk --flavor swr --release --split-per-abi

echo.
echo Step 4: Building SWR single APK...
flutter build apk --flavor swr --release

echo.
echo ========================================
echo SWR Build Complete!
echo ========================================
echo.
echo APK files created in:
echo - Single APK: build\app\outputs\flutter-apk\app-swr-release.apk
echo - Split APKs: build\app\outputs\flutter-apk\
echo   - app-swr-armeabi-v7a-release.apk
echo   - app-swr-arm64-v8a-release.apk
echo   - app-swr-x86_64-release.apk
echo.
echo Environment: SWR
echo API Base URL: https://api.swr.com/v1
echo.
pause 