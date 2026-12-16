plugins { id("com.android.application") }
android {
    namespace = "com.wwt2.printreceiver"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.wwt2.printreceiver"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1-receiver"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
