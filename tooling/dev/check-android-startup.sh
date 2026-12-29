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
