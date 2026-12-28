# Srishti Papers

An app for a parent. Upload photos or PDFs of your child's textbook chapters and sample
question papers once. Then generate, whenever you like, a printable **question paper**
and its matching **answer key**, with workings and marking notes. Every paper follows
the format of one of your sample papers exactly.

- **Android:** download `srishti-papers.apk` from the [latest release](../../releases/latest) and open it on the phone.
- **iPhone:** open the web app at `https://anox-8007.github.io/4srishti/` in Safari, then Share → Add to Home Screen.

The version is at the bottom of **Settings**. Its build number matches the release name, so
*build 9* is the release `build-9`.

## First-time setup in the app

The app first asks for the child's name and avatar, grade and board, and subjects. The name, class and
school are printed at the top of each question paper. Change any of it later in **Settings**.

1. Get a free Gemini API key at <https://aistudio.google.com/apikey>.
2. Open Settings (tap the round picture on Home), paste the key, and tap **Test connection**.
3. **Subjects:** tap **Add a sample paper**, check its format, and save it.
4. **Subjects:** tap **Add a chapter** for each textbook chapter and confirm the suggested tags.
5. **Make:** pick the subject, chapters, format and difficulty, then tap **Make my paper**.
6. **My papers:** reopen, print or share any paper, and tag it *Easy* or *Needs review*.
7. **Play:** pick a chapter and play Quick quiz, Flashcards, Match the pairs or True or false. The games are made from the chapter once and saved, so replaying is free. Stars, a daily streak and stickers keep it fun, and a quiz with many wrong answers tags its chapter *Needs review*.

Everything is saved on the device first. Sign in with Google and it is also kept in your own
Google Drive and on your other devices. Without signing in, use **Settings → Save backup** now and then.

## How it's built

- Flutter, one codebase for Android and the web.
- AI: the Google Gemini API (free tier), called directly from the app with the parent's own
  key. All AI calls go through `lib/gemini.dart`, so another service (such as Ollama) can be added later.
- PDFs: each paper is built as an HTML page (`lib/pdf/paper_html.dart`) and printed to PDF
  by the system print engine. This draws Hindi and Malayalam correctly.
- Storage: on the device (`lib/storage.dart`). The Gemini key never leaves it: on Android it sits
  in its own file, outside phone backups (`lib/private_files.dart`).
- Google sign-in and Drive (`lib/sync/`): one compressed file in the app's hidden folder in the
  family's own Drive, using only the `drive.appdata` permission. The newer version of each chapter,
  paper, format and set of games wins; stars from each device are added up.

`android/` and `web/` aren't in the repository. GitHub Actions makes them with
`flutter create`, then `tool/patch_platforms.py` adjusts them.

## Builds

Every push to `main` runs `.github/workflows/build.yml`. It:

1. Checks the code and runs the tests.
2. Builds the APK and publishes it as a GitHub release.
3. Builds the web app and publishes it to GitHub Pages.

To try a branch on a phone first, open **Actions → Build app → Run workflow** and pick the branch.
It publishes a *TEST* pre-release and leaves the latest release and the web app alone.

One-time repository settings:

- **Settings → Pages → Source:** set it to *GitHub Actions*.
- **Settings → Secrets and variables → Actions:** add `ANDROID_KEYSTORE_BASE64` and
  `ANDROID_KEYSTORE_PASSWORD`. These sign every APK with the same key, so a new APK
  updates the installed app instead of needing a reinstall.

## Google sign-in setup

The Google Cloud project needs the Drive API turned on, the `drive.appdata` scope, and two OAuth clients:

- **Web**, with the JavaScript origin `https://anox-8007.github.io`. Its client ID goes in
  `lib/sync/google_config.dart`. Client IDs are public; the client *secret* isn't used and must
  never be added here.
- **Android**, with the package name `com.srishti.papers.srishti_papers` and the SHA-1 of the
  release signing key. Google matches it by itself, so its ID isn't in the code.
