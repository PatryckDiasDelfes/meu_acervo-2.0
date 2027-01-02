#!/usr/bin/env bash
set -euo pipefail

package=app.meuacervo.meu_acervo
apk=apps/client/build/app/outputs/flutter-apk/app-debug.apk
if [[ "${SPLIT_ABI:-false}" == true ]]; then
  apk=apps/client/build/app/outputs/flutter-apk/app-x86_64-debug.apk
fi
test -s "$apk"

diagnostics() {
  adb logcat -d -b crash -v brief || true
  adb logcat -d -v brief -s flutter AndroidRuntime || true
}
trap diagnostics ERR

adb logcat -b crash -c
adb install -r "$apk"
launch_output=$(adb shell am start -W -S -n "$package/.MainActivity" 2>&1)
printf '%s\n' "$launch_output"
grep -q 'Status: ok' <<< "$launch_output"
pid=$(adb shell pidof "$package")

home_seen=false
for attempt in {1..12}; do
  if timeout 8s adb shell uiautomator dump /sdcard/acervo-startup.xml >/dev/null &&
      adb shell cat /sdcard/acervo-startup.xml | grep -E '(content-desc|text)="Meu Acervo"' >/dev/null; then
    home_seen=true
    break
  fi
  sleep 2
done
if [[ "$home_seen" != true ]]; then
  diagnostics
  echo 'O APK não exibiu a Home do Meu Acervo.' >&2
  exit 1
fi

sleep 20
test "$(adb shell pidof "$package")" = "$pid"
crashes=$(adb logcat -d -b crash -v brief)
if grep -Fq "$package" <<< "$crashes"; then
  printf '%s\n' "$crashes" >&2
  exit 1
fi
echo 'APK instalado: Home aberta e processo estável.'

# Measure warm activity return independently from cold startup.
for attempt in {1..5}; do
  adb shell input keyevent KEYCODE_HOME
  sleep 1
  resumed=$(adb shell am start -W -n "$package/.MainActivity" 2>&1)
  printf 'Retomada %s\n%s\n' "$attempt" "$resumed"
  grep -q 'Status: ok' <<< "$resumed"
  test "$(adb shell pidof "$package")" = "$pid"
done

# Disable the emulator's charging override so only the app can keep it awake.
adb shell svc power stayon false
adb shell settings put system screen_off_timeout 15000
adb shell wm dismiss-keyguard
adb shell input tap 8 120

wakefulness() {
  adb shell dumpsys power | tr -d '\r' | awk '/^[[:space:]]*mWakefulness=/{if (!found++) print}'
}

assert_awake() {
  local state
  state=$(wakefulness)
  if [[ "$state" != *mWakefulness=Awake ]]; then
    echo "Esperava Android ativo. Estado: ${state:-indisponível}" >&2
    adb shell dumpsys power
    return 1
  fi
}
assert_awake
sleep 20
assert_awake
sleep 565
assert_awake
for attempt in {1..22}; do
  state=$(wakefulness)
  if [[ "$state" == *mWakefulness=Asleep || "$state" == *mWakefulness=Dozing ]]; then
    printf 'Tela liberada após a janela de 10 minutos de inatividade. %s\n' "$state"
    exit 0
  fi
  sleep 2
done
echo 'A tela continuou ligada após a janela de inatividade.' >&2
adb shell dumpsys power
exit 1
