@echo off
echo Cleaning Flutter project...

REM Stop any running Java processes
taskkill /f /im java.exe 2>nul

REM Clean Flutter
flutter clean

REM Clean Gradle
cd android
gradlew clean
cd ..

REM Remove build directories manually
if exist "build" rmdir /s /q "build"
if exist ".dart_tool" rmdir /s /q ".dart_tool"
if exist "android\.gradle" rmdir /s /q "android\.gradle"
if exist "android\build" rmdir /s /q "android\build"

REM Get dependencies
flutter pub get

REM Build debug APK
flutter build apk --debug

echo Build completed!
pause 