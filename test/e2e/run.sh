#!/bin/bash
# The real app on an emulator: real core and TUN, a made-up subscription whose servers are plain "direct".
# usage: run.sh APK OUT_DIR
set -x
APK=$1; OUT=$2; mkdir -p "$OUT"
P=com.netkings.vpn; ACT=$P/com.netkings.netkings.MainActivity; TILE=$P/com.netkings.netkings.NkTileService
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
vpn() { adb shell ip addr 2>/dev/null | grep -c 'tun[0-9].*UP'; }
check() { [ "$2" = "$3" ] && echo "PASS $1" | tee -a "$OUT/result.txt" || echo "FAIL $1: got '$2', want '$3'" | tee -a "$OUT/result.txt"; }
wait_vpn() { for _ in $(seq 25); do [ "$(vpn)" = "$1" ] && break; sleep 1; done; }
adb root; sleep 3; adb wait-for-device
adb shell settings put global hide_error_dialogs 1   # a slow emulator: "Pixel Launcher isn't responding"
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null; adb shell input keyevent KEYCODE_HOME; sleep 5
read -r W H <<< "$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | tr x ' ')"
tap() { adb shell input tap $((W * $1 / 100)) $((H * $2 / 100)); }
adb install -r "$APK" || exit 1
adb shell appops set $P ACTIVATE_VPN allow
adb shell pm grant $P android.permission.POST_NOTIFICATIONS
adb logcat -c
adb shell am start -W -n $ACT; sleep 6; shot 01_welcome
adb shell am force-stop $P

D=/data/data/$P/files
python3 - > /tmp/sub.json <<'PY'
import json,time
cs=[("fi","🇫🇮","Финляндия"),("se","🇸🇪","Швеция"),("pl","🇵🇱","Польша")]
ls=[f"{c}-{e}-{p}" for e in ("av1","av2") for c,_,_ in cs for p in ("main","grpc","lte")]
U="https://www.gstatic.com/generate_204"
t=lambda tag,o:{"type":"urltest","tag":tag,"outbounds":o,"url":U,"interval":"1m","tolerance":150,"idle_timeout":"30m"}
print(json.dumps({"v":1,"brand":"NetKings VPN","bot":"","notice":None,"active":True,"expires":int(time.time())+12*86400+7200,"test_url":U,
 "countries":[{"id":c,"tag":"auto-"+c,"flag":f,"name":n} for c,f,n in cs],
 "outbounds":[{"type":"direct","tag":l} for l in ls]+[t("auto-"+c,[l for l in ls if l.startswith(c)]) for c,_,_ in cs]+[t("auto",ls)]}))
PY
printf 'https://127.0.0.1:1/sub/x' > /tmp/sub_url
adb push /tmp/sub.json $D/sub.json; adb push /tmp/sub_url $D/sub_url
adb shell "rm -f $D/seen_news; chown \$(stat -c %u:%g $D) $D/sub.json $D/sub_url; restorecon -R $D"
adb shell am start -W -n $ACT; sleep 7; shot 02_news
adb shell input keyevent KEYCODE_BACK; sleep 2; shot 03_off
tap 50 24; sleep 1; shot 04_connecting; wait_vpn 1; check "connects with the button" "$(vpn)" 1
sleep 4; shot 05_testing; sleep 14; shot 06_on
adb shell cmd statusbar expand-notifications; sleep 2; shot 07_notification
check "notification is shown" "$(adb shell dumpsys notification --noredact | grep -c 'android.text=.*Подключено' | sed 's/^[1-9].*/yes/')" yes
adb shell cmd statusbar collapse; sleep 1

# the bug of 0.3.x: swiped away and opened again, the app could not talk to the running core
for _ in 1 2 3; do
  [ "$(adb shell dumpsys activity activities | grep -c "Hist.*$P")" = 0 ] && break
  adb shell input keyevent KEYCODE_HOME; sleep 2; adb shell input keyevent KEYCODE_APP_SWITCH; sleep 4
  adb shell input swipe $((W/2)) $((H/2)) $((W/2)) 50 150; sleep 3
done
shot 08_swiped
check "no app window after the swipe" "$(adb shell dumpsys activity activities | grep -c "Hist.*$P")" 0
check "VPN lives on" "$(vpn)" 1
adb shell am start -W -n $ACT; sleep 18; shot 09_reopened
adb shell "cat $D/core_secret" > /tmp/secret; adb shell "cat $D/active-config.json" > /tmp/cfg.json
check "the app and the core share the password" "$(python3 -c "import json;print(json.load(open('/tmp/cfg.json'))['experimental']['clash_api']['secret'])")" "$(cat /tmp/secret)"

tap 50 91; sleep 2; shot 10_servers
tap 50 45; sleep 1; shot 11_switching; sleep 7; shot 12_switched; check "VPN is on after switching" "$(vpn)" 1
tap 83 91; sleep 2; shot 13_settings
tap 17 91; sleep 2
tap 50 24; sleep 1; shot 14_disconnecting; wait_vpn 0; check "disconnects with the button" "$(vpn)" 0
sleep 2; shot 15_off

adb shell am force-stop $P; sleep 1
adb shell cmd statusbar add-tile $TILE; sleep 2
adb shell cmd statusbar expand-settings; sleep 3; shot 16_tile_off
adb shell cmd statusbar click-tile $TILE; wait_vpn 1; check "tile connects without the app" "$(vpn)" 1
sleep 2; shot 17_tile_on
adb shell cmd statusbar click-tile $TILE; wait_vpn 0; check "tile disconnects" "$(vpn)" 0
adb shell cmd statusbar click-tile $TILE; wait_vpn 1; adb shell cmd statusbar collapse
adb shell am start -W -n $ACT; sleep 18; shot 18_opened_after_tile
adb logcat -d -b crash > "$OUT/crash.txt"; adb logcat -d | grep -iE 'NkVpn|flutter|AndroidRuntime' | tail -150 > "$OUT/log.txt"
check "no crashes" "$(grep -c "$P" "$OUT/crash.txt")" 0
cat "$OUT/result.txt"
! grep -q FAIL "$OUT/result.txt"
