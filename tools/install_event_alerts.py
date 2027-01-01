#!/usr/bin/env python3
"""Adds the event notifications (tools/android/) to Godot's Android build template: the receiver class,
its status bar icon, and the permissions and receiver in the app's manifest. Safe to run twice.
Usage: install_event_alerts.py [path/to/android/build]
"""
import pathlib, shutil, sys

SRC = pathlib.Path(__file__).resolve().parent / "android"
PERMISSIONS = ["POST_NOTIFICATIONS", "RECEIVE_BOOT_COMPLETED"]
RECEIVER = """        <receiver
            android:name="com.wesleyjso.orclane.EventAlerts"
            android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
            </intent-filter>
        </receiver>
"""

build = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "game/android/build")
main = build / "src/main"
java = main / "java/com/wesleyjso/orclane"
java.mkdir(parents=True, exist_ok=True)
shutil.copy(SRC / "EventAlerts.java", java)
(main / "res/drawable").mkdir(parents=True, exist_ok=True)
shutil.copy(SRC / "res/drawable/ic_event_alert.xml", main / "res/drawable")

manifest = main / "AndroidManifest.xml"
xml = manifest.read_text()
if "EventAlerts" not in xml:
    for tag in ("    <application", "    </application>"):
        if xml.count(tag) != 1:
            sys.exit(f"expected one '{tag.strip()}' in {manifest}")
    perms = "".join(f'    <uses-permission android:name="android.permission.{p}" />\n' for p in PERMISSIONS)
    xml = xml.replace("    <application", perms + "\n    <application")
    xml = xml.replace("    </application>", RECEIVER + "    </application>")
    manifest.write_text(xml)
print("event alerts installed in", build)
