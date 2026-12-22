#!/usr/bin/env python3
"""Adds the Google Services and Crashlytics Gradle plugins to Godot's Android build template
(game/android/build), plus Crashlytics NDK so native (engine) crashes are reported too.

Firebase needs google-services to turn google-services.json into app resources. Safe to run twice.
Usage: patch_android_gradle.py [path/to/build.gradle]
"""
import re, sys

CLASSPATHS = ["com.google.gms:google-services:4.4.4", "com.google.firebase:firebase-crashlytics-gradle:3.0.6"]
PLUGINS = ["com.google.gms.google-services", "com.google.firebase.crashlytics"]
DEPS = ["com.google.firebase:firebase-crashlytics-ndk:20.1.0"]
MARK = "// patched by tools/patch_android_gradle.py"

path = sys.argv[1] if len(sys.argv) > 1 else "game/android/build/build.gradle"
src = open(path).read()
if MARK in src:
    print("already patched:", path)
    sys.exit(0)

cp = "".join(f"\n        classpath '{c}'" for c in CLASSPATHS)
m = re.search(r"buildscript\s*\{", src)
if m:
    # Put the classpaths inside the existing buildscript's dependencies block.
    d = re.compile(r"dependencies\s*\{").search(src, m.end())
    if not d:
        sys.exit("buildscript has no dependencies block in " + path)
    src = src[:d.end()] + cp + src[d.end():]
else:
    src = ("buildscript {\n    repositories { google(); mavenCentral() }\n"
           f"    dependencies {{{cp}\n    }}\n}}\n\n") + src
src = src.rstrip() + f"\n\n{MARK}\n"
src += "dependencies {\n" + "".join(f"    implementation '{d}'\n" for d in DEPS) + "}\n"
src += "".join(f"apply plugin: '{p}'\n" for p in PLUGINS)
open(path, "w").write(src)
print("patched:", path)
