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
adb shell dumpsys input | grep -iE "orientation|SurfaceOrientation|Viewport" | head -8 > $out/input.txt || true
# « Toucher pour jouer » : vrais touchers seulement (plus de touche Entrée, qui masquait le bug du tactile).
adb shell input tap $((w/2)) $((h/2))
sleep 1
adb shell input tap $((w/2)) $((h*370/540))
sleep 1
adb shell input tap $((h*370/540)) $((w/2))
for t in 3 10 20 35 50; do
  sleep $([ $t = 3 ] && echo 3 || echo 10)
  adb exec-out screencap -p > $out/shot_jeu_${t}s.png
  adb shell pidof fr.julienots.woods > $out/pid_jeu_${t}s.txt || echo "NO PROCESS" > $out/pid_jeu_${t}s.txt
done
cp $out/shot_jeu_10s.png $out/shot_play.png
# « Muer » (bas droite) : touche M aussi si l'action clavier existe.
adb shell input tap $((w - w*79/960)) $((h - h*117/540))
sleep 3
adb exec-out screencap -p > $out/shot_mue.png
sleep 10
adb exec-out screencap -p > $out/shot_after.png
adb shell pidof fr.julienots.woods > $out/pid_end.txt || echo "NO PROCESS" > $out/pid_end.txt
adb logcat -d > $out/logcat.txt
grep -iE "godot|fatal|crash|SIGSEGV|SIGABRT|AndroidRuntime|libc|DEBUG|ERROR" $out/logcat.txt | grep -v "chatty" | head -300 > $out/logcat_filtre.txt
echo "=== PIDS ==="; cat $out/pid_*.txt
echo "=== LOGCAT FILTRE ==="; cat $out/logcat_filtre.txt | head -200
adb shell dumpsys meminfo fr.julienots.woods | head -40 > $out/meminfo.txt || true
# CRASH-001 : arrêt brutal juste après « Toucher pour jouer », puis relance → le rapport doit s'afficher.
adb shell am force-stop fr.julienots.woods
adb shell monkey -p fr.julienots.woods -c android.intent.category.LAUNCHER 1 > /dev/null
sleep 45
adb shell input tap $((w/2)) $((h/2))
sleep 2
adb shell am force-stop fr.julienots.woods
adb shell monkey -p fr.julienots.woods -c android.intent.category.LAUNCHER 1 > /dev/null
sleep 25
adb exec-out screencap -p > $out/shot_rapport.png
exit 0
