plugins { id("com.android.application") }

android {
    namespace = "com.amirdrive.game"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.amirdrive.game.install"
        minSdk = 23
        targetSdk = 35
        versionCode = 6
        versionName = "1.5"
    }
}

dependencies {
    implementation("androidx.webkit:webkit:1.12.1")
}
