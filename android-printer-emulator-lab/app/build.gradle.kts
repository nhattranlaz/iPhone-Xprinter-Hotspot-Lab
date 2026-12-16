plugins { id("com.android.application") }
android {
    namespace = "com.wwt2.printreceiver"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.wwt2.printreceiver"
        minSdk = 26
        targetSdk = 35
        versionCode = 2
        versionName = "0.2-emulator"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
