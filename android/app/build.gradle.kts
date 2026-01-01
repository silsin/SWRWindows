import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Load keystore properties
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Apply custom DEX merging script
apply(from = "dex-merge.gradle")
apply(from = "duplicate-classes-fix.gradle")
apply(from = "dependency-resolution.gradle")
apply(from = "advanced-conflict-resolution.gradle")

android {
    namespace = "com.myvpn.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "29.0.13599879"
    
    buildFeatures {
        buildConfig = true
        aidl = true
    }
    
    // Completely disable lint to avoid network dependency issues
    lint {
        checkReleaseBuilds = false
        abortOnError = false
        checkDependencies = false
        disable.addAll(listOf("all"))
    }

    // Bundle configuration
    bundle {
        language {
            enableSplit = false
        }
        density {
            enableSplit = false
        }
        abi {
            enableSplit = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
        freeCompilerArgs += listOf(
            "-Xno-incremental-compilation",
            "-Xno-daemon"
        )
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.myvpn.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        
        // Enable multiDex to handle large number of methods
        multiDexEnabled = true
    }

    flavorDimensions += "environment"
    
    // V2Ray ABI splits configuration for optimized APK sizes
    splits {
        abi {
            isEnable = true
            reset()
            include("x86_64", "armeabi-v7a", "arm64-v8a")
            isUniversalApk = true
        }
    }
    
    productFlavors {
        create("cloudios") {
            dimension = "environment"
            applicationIdSuffix = ""
            versionNameSuffix = ""
            manifestPlaceholders["appName"] = "My VPN"
            buildConfigField("String", "ENVIRONMENT", "\"cloudios\"")
        }
        
        create("ibsng") {
            dimension = "environment"
            applicationIdSuffix = ".ibsng"
            versionNameSuffix = "-ibsng"
            manifestPlaceholders["appName"] = "My VPN IBSng"
            buildConfigField("String", "ENVIRONMENT", "\"ibsng\"")
        }
        
        create("swr") {
            dimension = "environment"
            applicationIdSuffix = ".swr"
            versionNameSuffix = "-swr"
            manifestPlaceholders["appName"] = "My VPN SWR"
            buildConfigField("String", "ENVIRONMENT", "\"swr\"")
        }
        
        create("custom") {
            dimension = "environment"
            applicationIdSuffix = ".custom"
            versionNameSuffix = "-custom"
            manifestPlaceholders["appName"] = "My VPN Custom"
            buildConfigField("String", "ENVIRONMENT", "\"custom\"")
        }
    }
    
    signingConfigs {
        create("release") {
            if (keystoreProperties.containsKey("keyAlias")) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
    
    buildTypes {
        release {
            // Use release signing configuration
            signingConfig = signingConfigs.getByName("release")
            
            // Enable minification with custom rules for handling duplicate classes
            isMinifyEnabled = true
            isShrinkResources = true
            
            // ProGuard rules for code optimization
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
                "r8-config.pro"
            )
            
            // ABI filters for flutter_vpn strongSwan and V2Ray native libraries
            ndk {
                if (!project.hasProperty("target-platform")) {
                    abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
                    debugSymbolLevel = "FULL" // Required for V2Ray
                } else {
                    val platforms = project.property("target-platform").toString().split(",")
                    val platformMap = mapOf(
                        "android-arm" to "armeabi-v7a",
                        "android-arm64" to "arm64-v8a",
                        "android-x86" to "x86",
                        "android-x64" to "x86_64"
                    )
                    abiFilters += platforms.mapNotNull { platform ->
                        platformMap[platform] ?: platform
                    }
                    debugSymbolLevel = "FULL" // Required for V2Ray
                }
            }
        }
        
        debug {
            // ABI filters for flutter_vpn strongSwan native libraries (debug)
            ndk {
                if (!project.hasProperty("target-platform")) {
                    abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
                } else {
                    val platforms = project.property("target-platform").toString().split(",")
                    val platformMap = mapOf(
                        "android-arm" to "armeabi-v7a",
                        "android-arm64" to "arm64-v8a",
                        "android-x86" to "x86",
                        "android-x64" to "x86_64"
                    )
                    abiFilters += platforms.mapNotNull { platform ->
                        platformMap[platform] ?: platform
                    }
                }
            }
        }
    }
    
    // Packaging options
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // Keep V2Ray's libgojni.so, exclude others
            // V2Ray needs its specific version with Go runtime
            pickFirsts += "lib/x86_64/libgojni.so"
            pickFirsts += "lib/x86/libgojni.so"
            pickFirsts += "lib/armeabi-v7a/libgojni.so"
            pickFirsts += "lib/arm64-v8a/libgojni.so"
            // Wildcard for any other .so files
            pickFirsts += "**/*.so"
        }
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
            excludes += "META-INF/DEPENDENCIES"
            excludes += "META-INF/LICENSE"
            excludes += "META-INF/LICENSE.txt"
            excludes += "META-INF/license.txt"
            excludes += "META-INF/NOTICE"
            excludes += "META-INF/NOTICE.txt"
            excludes += "META-INF/notice.txt"
            excludes += "META-INF/ASL2.0"
            excludes += "META-INF/*.kotlin_module"
            
            // Handle duplicate SpongyCastle classes (Android-compatible BouncyCastle)
            pickFirsts += "**/org/spongycastle/**"
        }
    }
    
    // Handle native library conflicts and duplicate classes
    configurations.all {
        resolutionStrategy {
            // Using SpongyCastle (Android-compatible) instead of BouncyCastle
        }
        
        // Exclude specific native libraries to prevent conflicts
        // This ensures V2Ray can use its own libgojni.so
        exclude(mapOf("group" to "io.github.segas", "module" to "libgojni"))
    }
}

dependencies {
    // Core Android dependencies
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("androidx.localbroadcastmanager:localbroadcastmanager:1.1.0")
    
    // MultiDex support for handling large number of methods
    implementation("androidx.multidex:multidex:2.0.1")
    
    // Logging dependencies
    implementation("org.slf4j:slf4j-api:1.7.36")
    implementation("org.slf4j:slf4j-android:1.7.36")
    
    // Dependency injection
    implementation("javax.inject:javax.inject:1")
    
    // Network utilities
    implementation("org.apache.commons:commons-lang3:3.12.0")
    
    // Security for encrypted preferences
    implementation("androidx.security:security-crypto:1.1.0-alpha06")
    
 
}

flutter {
    source = "../.."
}
