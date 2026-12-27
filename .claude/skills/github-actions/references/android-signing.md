# Android Signing Configuration

Signing configuration setup for Android workflows deployed via GitHub Actions.

## TWA / Native Android

Add the following to your `app/build.gradle` (or `android-root-app/build.gradle` for TWA projects):

```groovy
android {
    signingConfigs {
        release {
            storeFile file("keystore.jks")
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias System.getenv("KEY_ALIAS")
            keyPassword System.getenv("KEY_PASSWORD")
        }
    }
    buildTypes {
        release {
            minifyEnabled true
            signingConfig signingConfigs.release
        }
    }
}
```

> ⚠️ **Critical Gradle Setting**: **Never** set `org.gradle.java.home` in `gradle.properties` — hardcoding a local JDK path breaks Linux CI runners.

---

## Flutter

The CI workflow creates `android/key.properties` at build time from GitHub Secrets and cleans it up after the build job finishes.

Configure `android/app/build.gradle` to read credentials from `key.properties`:

```groovy
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
        }
    }
}
```

---

## Secret Injection in GitHub Actions

The workflow decodes the keystore secret before running Gradle tasks:

```yaml
- name: Decode Keystore
  run: |
    echo "$KEYSTORE_FILE" | base64 --decode > android/app/keystore.jks
  env:
    KEYSTORE_FILE: ${{ secrets.KEYSTORE_FILE }}

- name: Build Android Release
  run: ./gradlew bundleRelease
  env:
    KEYSTORE_PASSWORD: ${{ secrets.KEYSTORE_PASSWORD }}
    KEY_ALIAS: ${{ secrets.KEY_ALIAS }}
    KEY_PASSWORD: ${{ secrets.KEY_PASSWORD }}
```
