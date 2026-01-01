@echo off
echo ========================================
echo Building Optimized FoxVPN APK
echo ========================================

echo.
echo Step 1: Cleaning previous builds...
flutter clean

echo.
echo Step 2: Getting dependencies...
flutter pub get

echo.
echo Step 3: Building release APK with optimizations...
flutter build apk --release --split-per-abi

echo.
echo Step 4: Building single optimized APK...
flutter build apk --release

echo.
echo ========================================
echo Build Complete!
echo ========================================
echo.
echo APK files created in:
echo - Single APK: build\app\outputs\flutter-apk\app-release.apk
echo - Split APKs: build\app\outputs\flutter-apk\
echo   - app-armeabi-v7a-release.apk (32-bit ARM)
echo   - app-arm64-v8a-release.apk (64-bit ARM)
echo   - app-x86_64-release.apk (64-bit x86)
echo.
echo Size optimization tips:
echo - Use split APKs for Play Store (smaller downloads)
echo - Use single APK for direct distribution
echo - Consider removing unused dependencies
echo - Use WebP images instead of PNG/JPG
echo.
pause 