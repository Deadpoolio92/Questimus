# Android CI/CD Troubleshooting & Keystore Recovery

Troubleshooting guide for Android GitHub Actions builds and Google Play publishing pipelines.

## Common Pipeline Errors

| Error | Root Cause | Resolution |
|---|---|---|
| `Java home supplied is invalid` | `org.gradle.java.home` hardcoded in `gradle.properties` | Remove that line from `gradle.properties`; let CI action configure JDK |
| `signed with the wrong key` | Keystore in secret doesn't match Play Console's registered upload key | Update `KEYSTORE_FILE` secret with correct upload keystore |
| `The caller does not have permission` | Service account missing permissions or Play Developer API not enabled | Verify Google Cloud API is enabled and user is invited with release permissions in Play Console |
| `Upload failed — wrong versionCode` | `versionCode` not incremented (tag-based build) | Increment `versionCode` manually before tagging (see [`references/android-versioning.md`](android-versioning.md)) |
| `shallow update not allowed` | Shallow git checkout when trying to push automatic version bump | Ensure `actions/checkout@v4` step sets `fetch-depth: 0` |
| Workflow not triggering on tag | Tag created locally but not pushed to remote | Run `git push origin <TAG_NAME>` or `git push origin --tags` |
| `gh: command not found` | `gh` CLI not installed in runner or local environment | Install from https://cli.github.com |
| `keytool not found` | JDK not installed or not present on system PATH | Set `JAVA_HOME` or install JDK 17 (e.g. Eclipse Adoptium / Temurin) |

---

## Recovering a Lost Upload Keystore

If your app is enrolled in **Play App Signing** (Google manages the ultimate release key; you manage the upload key):

1. **Generate a new keystore**:
   Run `npx android-cicd` and select "I already have a keystore: No", or use `keytool`:
   ```sh
   keytool -genkey -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
   ```
2. **Export the PEM certificate**:
   ```sh
   keytool -export -rfc -keystore upload.jks -alias upload -storepass PASSWORD -file cert.pem
   ```
3. **Request key reset in Google Play Console**:
   - Go to Google Play Console → select your app.
   - Navigate to **Release** → **Setup** → **App integrity** → **App signing** tab.
   - Click **Request upload key reset**.
   - Select "I forgot my password / lost key" and upload `cert.pem`.
4. **Wait for Google approval**:
   Approval typically takes 1–2 business days. Google will send an email confirmation once the new upload key is active.
5. **Update GitHub Secrets**:
   Encode the new keystore to base64 and update your repository secrets via `gh`:
   ```sh
   gh secret set KEYSTORE_FILE < <(base64 -w 0 upload.jks)
   gh secret set KEYSTORE_PASSWORD -b "PASSWORD"
   ```
