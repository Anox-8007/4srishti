"""Customises the Android and web folders that `flutter create` generates in CI.

Run from the project root after `flutter create`. Fails loudly if the Flutter
template changed, so a build never silently loses a setting.
"""
import json
import pathlib
import re
import shutil
import sys

APP_NAME = "Srishti Papers"
SKY = "#99C3EB"  # OpeningScreen.sky, so the app opens straight into the animation
root = pathlib.Path(".")


def fail(msg):
    print(f"::error::patch_platforms: {msg}")
    sys.exit(1)


# ---- Android manifest: internet access and app name ----
manifest = root / "android/app/src/main/AndroidManifest.xml"
m = manifest.read_text(encoding="utf-8")
if "android.permission.INTERNET" not in m:
    m = m.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )
m, n = re.subn(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', m, count=1)
if n == 0:
    fail("android:label not found in AndroidManifest.xml")

# ---- Phone backups: everything except lib/private_files_io.dart's folder,
# which holds the Gemini key and this device's sync id ----
if "android:allowBackup" in m or "android:dataExtractionRules" in m:
    fail("the Flutter template now sets its own backup rules; merge them with ours")
m, n = re.subn(
    r"<application\b",
    '<application\n        android:allowBackup="true"'
    '\n        android:fullBackupContent="@xml/backup_rules"'
    '\n        android:dataExtractionRules="@xml/data_extraction_rules"',
    m,
    count=1,
)
if n == 0:
    fail("<application> not found in AndroidManifest.xml")
manifest.write_text(m, encoding="utf-8")
xml = root / "android/app/src/main/res/xml"
xml.mkdir(parents=True, exist_ok=True)
PRIVATE = '<exclude domain="file" path="private/"/>'
(xml / "backup_rules.xml").write_text(
    f'<?xml version="1.0" encoding="utf-8"?>\n<full-backup-content>\n    {PRIVATE}\n</full-backup-content>\n',
    encoding="utf-8",
)
(xml / "data_extraction_rules.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<data-extraction-rules>\n'
    f"    <cloud-backup>{PRIVATE}</cloud-backup>\n"
    f"    <device-transfer>{PRIVATE}</device-transfer>\n"
    "</data-extraction-rules>\n",
    encoding="utf-8",
)

# ---- Android launch screen: the same sky as the opening animation ----
for folder in ("drawable", "drawable-v21"):
    launch = root / f"android/app/src/main/res/{folder}/launch_background.xml"
    b, n = re.subn(
        r'<item android:drawable="[^"]*" />',
        f'<item><shape android:shape="rectangle"><solid android:color="{SKY}" /></shape></item>',
        launch.read_text(encoding="utf-8"),
        count=1,
    )
    if n == 0:
        fail(f"background item not found in {folder}/launch_background.xml")
    launch.write_text(b, encoding="utf-8")

# ---- Android signing: use the keystore from GitHub secrets when present ----
gradle = root / "android/app/build.gradle.kts"
if not gradle.exists():
    fail("android/app/build.gradle.kts not found (template changed?)")
g = gradle.read_text(encoding="utf-8")
if "ANDROID_KEYSTORE_PATH" not in g:
    signing = '''    signingConfigs {
        create("release") {
            val ks = System.getenv("ANDROID_KEYSTORE_PATH")
            if (ks != null) {
                storeFile = file(ks)
                storeType = "pkcs12"
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            }
        }
    }

'''
    if "    buildTypes {" not in g:
        fail("buildTypes block not found in build.gradle.kts")
    g = g.replace("    buildTypes {", signing + "    buildTypes {", 1)
    old = 'signingConfig = signingConfigs.getByName("debug")'
    if old not in g:
        fail("release signingConfig line not found in build.gradle.kts")
    g = g.replace(
        old,
        'signingConfig = if (System.getenv("ANDROID_KEYSTORE_PATH") != null) '
        'signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
        1,
    )
    gradle.write_text(g, encoding="utf-8")

# ---- Web: app name for the iPhone Home Screen ----
index = root / "web/index.html"
h = index.read_text(encoding="utf-8")
h = re.sub(r"<title>.*?</title>", f"<title>{APP_NAME}</title>", h, count=1, flags=re.S)
h = re.sub(
    r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")',
    rf"\g<1>{APP_NAME}\g<2>",
    h,
)
if "<body>" not in h:
    fail("<body> not found in web/index.html")
h = h.replace("<body>", f'<body style="background-color: {SKY}">', 1)
index.write_text(h, encoding="utf-8")

# ---- Web: the PDF maker, served with the app ----
for f in (root / "tool/web").iterdir():
    shutil.copy(f, root / "web" / f.name)

webmanifest = root / "web/manifest.json"
w = json.loads(webmanifest.read_text(encoding="utf-8"))
w["name"] = APP_NAME
w["short_name"] = "Papers"
w["description"] = "Question papers and answer keys from your child's textbooks."
w["background_color"] = SKY
w["theme_color"] = "#3F51B5"
webmanifest.write_text(json.dumps(w, indent=2), encoding="utf-8")

print("Platform folders customised.")
