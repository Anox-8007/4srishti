"""Customises the Android and web folders that `flutter create` generates in CI.

Run from the project root after `flutter create`. Fails loudly if the Flutter
template changed, so a build never silently loses a setting.
"""
import json
import pathlib
import re
import sys

APP_NAME = "Srishti Papers"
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
manifest.write_text(m, encoding="utf-8")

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
index.write_text(h, encoding="utf-8")

webmanifest = root / "web/manifest.json"
w = json.loads(webmanifest.read_text(encoding="utf-8"))
w["name"] = APP_NAME
w["short_name"] = "Papers"
w["description"] = "Question papers and answer keys from your child's textbooks."
w["background_color"] = "#FFFFFF"
w["theme_color"] = "#3F51B5"
webmanifest.write_text(json.dumps(w, indent=2), encoding="utf-8")

print("Platform folders customised.")
