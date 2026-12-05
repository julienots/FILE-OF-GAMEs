#!/bin/bash
# Essai de fumée sur émulateur Android (Claude) : installe l'APK x86_64, lance, touche « Jouer » puis « Muer »,
# garde captures d'écran et logcat. N'échoue jamais : c'est un outil de diagnostic.
set -x
out=build/emulator
mkdir -p $out
adb wait-for-device
adb shell getprop ro.build.version.release
adb logcat -c
adb install -r build/Woods-x86_64.apk 2>&1 | tee $out/install.txt
adb shell monkey -p fr.julienots.woods -c android.intent.category.LAUNCHER 1
for t in 5 12 25 40; do
  sleep $([ $t = 5 ] && echo 5 || echo 8)
  adb exec-out screencap -p > $out/shot_${t}s.png
  adb shell pidof fr.julienots.woods > $out/pid_${t}s.txt || echo "NO PROCESS" > $out/pid_${t}s.txt
done
size=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); echo "size $size"
adb shell dumpsys SurfaceFlinger | grep -i "GLES" > $out/gles.txt || true
w=${size%x*}; h=${size#*x}; if [ $w -lt $h ]; then t=$w; w=$h; h=$t; fi
# « Toucher pour jouer » (centre, 370/540 de la hauteur), puis « Muer » (bas droite).
adb shell input tap $((w/2)) $((h*370/540))
sleep 8
adb exec-out screencap -p > $out/shot_play.png
adb shell input tap $((w - w*79/960)) $((h - h*117/540))
sleep 2
adb exec-out screencap -p > $out/shot_mue.png
sleep 6
adb exec-out screencap -p > $out/shot_after.png
adb shell pidof fr.julienots.woods > $out/pid_end.txt || echo "NO PROCESS" > $out/pid_end.txt
adb logcat -d > $out/logcat.txt
grep -iE "godot|fatal|crash|SIGSEGV|SIGABRT|AndroidRuntime|libc|DEBUG|ERROR" $out/logcat.txt | grep -v "chatty" | head -300 > $out/logcat_filtre.txt
echo "=== PIDS ==="; cat $out/pid_*.txt
echo "=== LOGCAT FILTRE ==="; cat $out/logcat_filtre.txt | head -200
exit 0
