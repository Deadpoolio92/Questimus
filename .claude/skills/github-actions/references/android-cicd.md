# Android CI/CD Pipeline (Google Play)

Set up a complete, multi-stage Android CI/CD pipeline that automatically builds and publishes to Google Play via GitHub Actions. Supports TWA (Trusted Web Activity / Bubblewrap), React Native, Flutter, and native Android (Gradle) projects.

## When to Use

- The project has an Android app tracked in a GitHub repository.
- No CI/CD pipeline exists yet for the Android build or Google Play publishing.
- Goal: automate publishing to Google Play on every push to `main` and on version tags.
- User wants automated `versionCode` incrementing and track promotion (internal, alpha, beta, production).

---

## Quick Start

Run the interactive setup wizard from the root of the target project:

```sh
npx android-cicd
```

The wizard handles: framework detection → keystore generation → GitHub Secrets → workflow scaffold.

> ⚠️ **Warning on unpinned package**: `npx android-cicd` pulls an unpinned package from npm at run time — confirm the version/publisher before running against a real project, and prefer pinning (`npx android-cicd@<version>`) once a known-good version is identified.

---

## Prerequisites

Before running the wizard or deploying the workflow, ensure:

- Node.js ≥ 18
- JDK 17 installed with `keytool` accessible (`JAVA_HOME` set, or installed via Eclipse Adoptium / Android Studio)
- [`gh` CLI](https://cli.github.com) installed and authenticated (`gh auth login`)
- App already created in [Google Play Console](https://play.google.com/console) — at least **one manual AAB/APK upload** done (required by Google before API-driven publishing can function)
- App enrolled in **Play App Signing** (Google manages the app signing key; you manage the upload key)
- Google Play Android Developer API enabled in Google Cloud Console
- Service account JSON key downloaded (see Manual Steps below)

---

## Framework Detection

The setup wizard auto-detects the framework from the project directory structure:

| Condition | Detected framework |
|---|---|
| `pubspec.yaml` contains `flutter:` | `flutter` |
| `android/app/build.gradle` exists + `package.json` has `react-native` dep | `react-native` |
| `android-root-app/build.gradle` or `twa-manifest.json` or `.bubblewrap/config.json` exists | `twa` |
| `app/build.gradle` exists | `native` |
| `android/app/build.gradle` exists (fallback) | `native` |

The detected framework can be overridden during the interactive wizard prompt.

---

## Multi-Stage Pipeline

The scaffolded workflow publishes to different Google Play tracks based on the git ref:

| Git event | Google Play track | Purpose |
|---|---|---|
| Push to `main` | `internal` | Rapid testing by internal team |
| Tag matching `v*-alpha` (e.g. `v1.2-alpha`) | `alpha` | Closed testing group |
| Tag matching `v*-beta` (e.g. `v1.2-beta`) | `beta` | Open testing group |
| Tag matching `v*` (e.g. `v1.2.0`) | `production` | Public release on Google Play |
| Manual `workflow_dispatch` | User-selectable | On-demand target selection |

To release to production:
```sh
git tag v1.2.0
git push origin v1.2.0
```

> Increment the version manually before tagging — see [`references/android-versioning.md`](android-versioning.md).

---

## Auto-Bump versionCode

On every push to `main`, CI automatically:

1. Reads the current `versionCode` from the version file for the detected framework
2. Increments it by 1
3. Commits the change with `[skip ci]` (prevents re-triggering the workflow)
4. Pushes the commit back to `main`

Version file by framework:

| Framework | Version file | Field |
|---|---|---|
| TWA | `android-root-app/build.gradle` | `versionCode` |
| React Native | `android/app/build.gradle` | `versionCode` |
| Flutter | `pubspec.yaml` | `version: x.y.z+N` (the `+N` build number) |
| Native | `app/build.gradle` | `versionCode` |

For tag-based builds (`alpha` / `beta` / `production`), auto-bump does **not** run — the tag represents a pinned commit. Increment the version manually before tagging — see [`references/android-versioning.md`](android-versioning.md).

---

## Required GitHub Secrets

The wizard sets these automatically via `gh secret set`:

| Secret | Description |
|---|---|
| `KEYSTORE_FILE` | Base64-encoded upload keystore (`.jks`) |
| `KEYSTORE_PASSWORD` | Keystore password |
| `KEY_ALIAS` | Key alias (e.g. `upload`) |
| `KEY_PASSWORD` | Key password (usually same as `KEYSTORE_PASSWORD`) |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Full JSON content of the service account key |

For `build.gradle` and `key.properties` wiring details that consume these secrets, see [`references/android-signing.md`](android-signing.md).

---

## Manual Steps (Cannot Be Automated)

### 1. Create the service account

1. [Google Cloud Console](https://console.cloud.google.com) → select your project → **IAM & Admin** → **Service Accounts**
2. **Create service account** → name: `github-play-publisher` → **Done** (no GCP roles needed)
3. Click the created service account → **Keys** tab → **Add key** → **Create new key** → **JSON** → download file

### 2. Enable the Play Developer API

Google Cloud Console → **APIs & Services** → search **Google Play Android Developer API** → **Enable**

### 3. Invite the service account in Play Console

1. Play Console → **Users and permissions** → **Invite new user**
2. Email: `github-play-publisher@YOUR-PROJECT.iam.gserviceaccount.com`
3. Account-level permissions:
   - Release apps to testing tracks
   - Manage testing tracks and edit testers
4. **Apply** / send invite

### 4. First manual upload

Google Play requires at least one manually uploaded AAB before the API can publish. If this is a brand-new app, build and upload the first AAB from your local development environment before running the CI pipeline.

---

## Modular References

- [`references/android-signing.md`](android-signing.md) — TWA/native Gradle and Flutter `key.properties` signing configuration.
- [`references/android-troubleshooting.md`](android-troubleshooting.md) — Common CI build/upload errors and lost upload keystore recovery procedure.
- [`references/android-versioning.md`](android-versioning.md) — Manually bumping `versionCode`/`versionName` before tag releases.
