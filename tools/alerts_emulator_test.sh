#!/usr/bin/env bash
# Checks the event notification on a running emulator with root (see alerts-emulator.yml).
# Usage: alerts_emulator_test.sh <apk> <folder for pictures and logs>
set -uo pipefail
APK=$1; OUT=$2; P=com.wesleyjso.orclane; FAILS=0
ok() { if [ "$1" = 0 ]; then echo "ok: $2"; else echo "FAIL: $2"; FAILS=$((FAILS+1)); fi; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
boot() { adb wait-for-device; until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 3; done; sleep 4; adb root > /dev/null; sleep 3; adb wait-for-device; }
alarms() { adb shell dumpsys alarm > "$OUT/alarm_$1.txt"; grep -c "tag=\*walarm\*:$P.EVENT_ALERT" "$OUT/alarm_$1.txt"; }
notes() { adb shell dumpsys notification --noredact > "$OUT/notification_$1.txt"; grep -c "NotificationRecord.*pkg=$P" "$OUT/notification_$1.txt"; }

boot
adb shell "setprop persist.sys.locale pt-BR; setprop persist.sys.timezone America/Sao_Paulo; settings put global auto_time 0; settings put global window_animation_scale 0"
adb shell "stop; start"; sleep 5; boot
adb install -r "$APK"; ok $? "install"
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 > /dev/null
for i in $(seq 40); do adb shell test -f /data/data/$P/shared_prefs/event_alerts.xml && break; sleep 2; done; sleep 5
shot 1-game
adb shell run-as $P true 2>/dev/null
adb shell cat /data/data/$P/shared_prefs/event_alerts.xml | tee "$OUT/plan.xml"
grep -q "Ca.*come" "$OUT/plan.xml"; ok $? "the game handed the phone a plan in Portuguese"
adb shell pm grant $P android.permission.POST_NOTIFICATIONS; ok $? "permission"
adb shell input keyevent HOME; sleep 5
N=$(alarms 1-planned); echo "alarm lines: $N"; [ "$N" -ge 4 ]; ok $? "two alarms for each of the next two events"

# the phone restarts: the alarms must come back without opening the game
adb reboot; sleep 10; boot
sleep 20
N=$(alarms 2-reboot); echo "alarm lines: $N"; [ "$N" -ge 4 ]; ok $? "alarms are back after a restart"

# the clock reaches the start of the next event, the game stays closed
AT=$(grep -o 'at&quot;:[0-9]*' "$OUT/plan.xml" | head -1 | grep -o '[0-9]*$')
AT=$((AT/1000)); echo "next alert: $(date -u -d @$AT)"
[ "$(notes 3-before)" = 0 ]; ok $? "nothing shows before the start"
adb shell date -u @$((AT-20)); sleep 5
[ "$(notes 4-just-before)" = 0 ]; ok $? "nothing shows 15 s before the start"
adb shell date -u @$((AT+3605)); sleep 15
N=$(notes 5-after); echo "notifications: $N"; [ "$N" -ge 1 ]; ok $? "the notification shows"
adb shell input keyevent WAKEUP; adb shell wm dismiss-keyguard; sleep 2; shot 2-home
adb shell cmd statusbar expand-notifications; sleep 3; shot 3-notification
adb shell cmd statusbar collapse
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 > /dev/null; sleep 20; shot 4-opened
[ "$(notes 6-opened)" = 0 ]; ok $? "opening the game clears it"
adb logcat -d > "$OUT/logcat.txt"
grep -iE "alerts|SCRIPT ERROR|FATAL" "$OUT/logcat.txt" | head -20
echo "$FAILS failed"; exit $((FAILS>0))
