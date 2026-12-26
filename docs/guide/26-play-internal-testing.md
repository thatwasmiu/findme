# 26. Updates through Google Play (internal testing)

Instead of downloading `app-dev-debug-apk` from CI and installing it by hand, GitHub can sign a release `.aab` of
the **dev** flavor ("Find Me Dev", `app.findme.mobile.dev`) and send it to Play's **internal testing** track. Your
phone then gets that build as a normal Play Store update.

The workflow is **Play release** (`.github/workflows/play.yml`). It runs only when you ask, so merges that only touch
docs or are half tested stay off your phone:

- **By hand:** Actions → **Play release** → **Run workflow** → pick the branch (usually `main`) → **Run workflow**.
  Pick a commit whose CI run passed: this workflow builds, it does not run the tests.
- **By tag:** push a tag like `v1.2.0` (`git tag v1.2.0` then `git push origin v1.2.0`). The version name becomes
  `1.2.0`.

| Secrets set | What a run does |
|---|---|
| upload key or `FINDME_DEV_CONFIG` missing | stops at once and names what is missing |
| upload key + `FINDME_DEV_CONFIG` | builds the signed `.aab` and keeps it as the artifact `app-dev-release-aab` |
| … + `PLAY_SERVICE_ACCOUNT_JSON` | also uploads it to internal testing |

## Step 1. Make the upload key (once)

On your PC, in PowerShell:

```powershell
keytool -genkeypair -v -keystore findme-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

It asks for a password (one password covers the store and the key) and your name. Keep `findme-upload.jks` and the
password in a password manager and a backup, outside the project folder. `*.jks` is in `.gitignore`; never commit it.
If you lose it, Google support can reset the upload key, but it takes days.

To build a signed `.aab` on your PC too, create `android/key.properties` (ignored by git):

```properties
storeFile=C:/Users/YOU/findme-upload.jks
storePassword=YOUR_PASSWORD
keyAlias=upload
```

`android/app/build.gradle.kts` reads that file, or the `ANDROID_UPLOAD_*` variables CI sets. With neither, release
builds are signed with the debug key as before (fine for a plain APK, rejected by Play).

## Step 2. Put the key in GitHub secrets

Turn the key file into one line of text:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("findme-upload.jks")) | Set-Clipboard
```

GitHub → findme → **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Value |
|---|---|
| `ANDROID_UPLOAD_KEYSTORE_BASE64` | the text you just copied |
| `ANDROID_UPLOAD_KEYSTORE_PASSWORD` | the key's password |
| `ANDROID_UPLOAD_KEY_ALIAS` | optional; only if you used another alias than `upload` |
| `ANDROID_UPLOAD_KEY_PASSWORD` | optional; only if the key has its own password |
| `FINDME_DEV_CONFIG` | already there (chapter 12). The Play build uses it, so keep it the same as `config/dev.json` |

## Step 3. First upload by hand

Play's API can only upload to an app that already has one build, so the first one goes in by hand:

1. Actions → **Play release** → **Run workflow** on `main`. When it ends, open the run → **Artifacts** → `app-dev-release-aab`
   (a zip; unzip it to get `app-dev-release.aab`).
2. Play Console → **Find Me Dev** → **Test and release → Testing → Internal testing** → **Create new release** →
   upload the `.aab`. Play App Signing is already on, so Play re-signs it with its own key.
3. Give the release a name (or keep the one Play suggests) → **Next** → **Save and publish**.

## Step 4. Testers and your phone

1. Internal testing → **Testers** tab → **Create email list** → add your Gmail (the one signed in to the Play Store on
   the phone) → **Save**, and tick the list.
2. Copy the **opt-in link** on the same tab and open it on the phone → **Become a tester** → **Download it on Google
   Play**.
3. **Uninstall the Find Me Dev you installed from the APK first.** Play's copy is signed with another key, so Android
   will not install it over the old one. Uninstalling clears the app's data: you sign in again and download the
   offline map again (👤 Bản đồ ngoại tuyến).

## Step 5. Let CI upload (service account)

1. <https://console.cloud.google.com> → create a project (e.g. `findme-play`) → **APIs & Services → Library** →
   enable **Google Play Android Developer API**.
2. **IAM & Admin → Service Accounts → Create service account** (e.g. `github-play`), no roles needed → open it →
   **Keys → Add key → Create new key → JSON**. A `.json` file downloads; treat it like a password.
3. Play Console (the account level, not the app) → **Users and permissions → Invite new users** → paste the service
   account's email (`…@findme-play.iam.gserviceaccount.com`) → **App permissions** → add **Find Me Dev** → tick
   **Release to testing tracks** (and **View app information**) → **Invite user**.
4. GitHub secret `PLAY_SERVICE_ACCOUNT_JSON` = the whole content of that `.json` file. Then delete the file from
   Downloads.

From then on, each **Play release** run reaches your phone as a Play Store update.

## Step 6. Let the Google button work (signing key)

Play signs the app with its own key, and Google's sign-in answers only apps whose key Firebase knows. Actions → **Play
signing key** → **Run workflow** reads that key from Play and adds it to Firebase. Once per app is enough: the key stays
the same. The steps are in `thatwasmiu/ci-cd-template` (`play-signing.yml`). First, once:

1. `ci-cd-template` must be **public**: a public repository cannot call a private one's workflow.
2. Let the service account of step 5 add keys in the Firebase project: the Cloud Shell block in that repository's README,
   "Google sign-in on Android". The first line takes the Firebase project's id, the second the account's email.
3. findme → Settings → Secrets and variables → Actions → **Variables** → `FIREBASE_PROJECT_ID` = the same id as in
   `config/dev.json`.
4. travel-heatmap's Terraform must leave the keys alone (`ignore_changes` in `firebase/main.tf`), or the next **Firebase**
   run there takes the key out again.

Tick **Only show what is missing** to look first.

**The run can fail with "no Android OAuth client".** Then the key is in Firebase, but Google did not make the sign-in entry
that belongs to it, and the Google button does nothing after you pick an account. The run's **Summary** has the steps to make
the entry by hand (Google Cloud → Credentials). Run it again after that: it passes once Google has everything.

No new build is needed: try the Google button again a few minutes later. `app.findme.mobile` works too, once it has a build on
internal testing.

## Version codes

Play refuses an upload whose version code is not higher than every earlier one. Play release sets it to
`10000 + run number × 10 + attempt` (its own run number), so it rises by itself. The 10000 keeps it above the builds
the CI workflow made before Play release existed (the first upload was 2081). `version:` in `pubspec.yaml` gives the
name (`1.0.0`) unless a `v…` tag names it. If you ever upload a build with a higher code by hand, set the repository
**variable** (Settings → Secrets and variables → Actions → **Variables**) `PLAY_VERSION_CODE_OFFSET` to a number big
enough (it replaces the 10000).

## While Play calls the app a draft

Until you finish Play Console's "Finish setting up your app" list and Play reviews the app, Play lists it as a
**Draft app**, and its API only takes **draft** releases. Play release handles this by itself: it first sends the
build straight to testers, and if Play refuses, it uploads it again as a draft. The run's summary then says
"Uploaded as a draft": open Play Console → Internal testing → **Review release** → **Roll out**.

To skip the first try, set the repository variable `PLAY_RELEASE_STATUS` to `draft`. Delete it once Play no longer
calls the app a draft.

## When the upload fails

| Error in the upload step | Fix |
|---|---|
| `Only releases with status draft may be created on draft app` | Expected while the app is a draft: the next step uploads it as a draft (see above). Only a failure in that second step needs fixing. |
| `The caller does not have permission` / 403 | Step 5.3: the service account needs **Release to testing tracks** on Find Me Dev. A new invite can take a while before it works. |
| `Package not found` | The first upload (step 3) has not been done, or it went to another app. |
| `Version code N has already been used` | Re-run the workflow (a new attempt gives a new code) or raise `PLAY_VERSION_CODE_OFFSET`. |

## Release build, not debug

The Play build is a **release** build: faster than the debug APK, no debug banner, and code shrinking on. If something
works in the debug APK but not from Play, compare with `flutter run --flavor dev --release
--dart-define-from-file=config/dev.json` on the phone (chapter 21).

Next: [README](README.md).
