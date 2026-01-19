buildscript {
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        // MODIFICA QUESTA RIGA: da 8.3.2 a 8.9.1
        classpath("com.android.tools.build:gradle:8.9.1")
        // Aggiorna anche Kotlin
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:2.1.0")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}