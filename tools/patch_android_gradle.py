#!/usr/bin/env python3
"""Adds the Google Services Gradle plugin to Godot's Android build template (game/android/build).

Firebase needs it to turn google-services.json into app resources. Safe to run twice.
Usage: patch_android_gradle.py [path/to/build.gradle]
"""
import re, sys

GMS = "com.google.gms:google-services:4.4.4"
path = sys.argv[1] if len(sys.argv) > 1 else "game/android/build/build.gradle"
src = open(path).read()
if GMS in src:
    print("already patched:", path)
    sys.exit(0)

m = re.search(r"buildscript\s*\{", src)
if m:
    # Put the classpath inside the existing buildscript's dependencies block.
    d = re.compile(r"dependencies\s*\{").search(src, m.end())
    if not d:
        sys.exit("buildscript has no dependencies block in " + path)
    src = src[:d.end()] + f"\n        classpath '{GMS}'" + src[d.end():]
else:
    src = ("buildscript {\n    repositories { google(); mavenCentral() }\n"
           f"    dependencies {{ classpath '{GMS}' }}\n}}\n\n") + src
src = src.rstrip() + "\n\napply plugin: 'com.google.gms.google-services'\n"
open(path, "w").write(src)
print("patched:", path)
