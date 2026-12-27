# Android Versioning & Release Procedures

Manual version bump procedures for tag-based release tracks (internal, alpha, beta, production).

## Manually Bumping the Version (Tag Releases)

Because tag-based builds represent fixed, pinned releases, CI does **not** auto-increment `versionCode` on tag pushes. You must increment the version before tagging.

### TWA / Native / React Native

Update your build file (e.g. `android/app/build.gradle` or `android-root-app/build.gradle`):

```groovy
android {
    defaultConfig {
        versionCode 8       // Increment by 1 from previous release
        versionName "1.2.0" // Target semver release version
    }
}
```

### Flutter

Update `pubspec.yaml`:

```yaml
version: 1.2.0+8 # Format: versionName + versionCode
```

---

## Tag and Push Sequence

Once the version file is updated and tested:

```sh
# 1. Commit the version bump
git add .
git commit -m "chore: bump version to 1.2.0"

# 2. Tag the commit
# Production release:
git tag v1.2.0

# Or test track releases:
# git tag v1.2.0-alpha
# git tag v1.2.0-beta

# 3. Push commit and tag to trigger the pipeline
git push origin main
git push origin v1.2.0
```
