pluginManagement {
    val flutterSdkPath: String by settings  // Corretto: sintassi Kotlin DSL

    plugins {
        id("dev.flutter.flutter-plugin-loader") version "1.0.0"
        id("com.android.application") version "8.9.1" apply false
        id("org.jetbrains.kotlin.android") version "2.1.0" apply false
    }
}

include(":app")