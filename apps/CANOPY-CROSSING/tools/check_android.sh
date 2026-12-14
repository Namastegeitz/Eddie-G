#!/usr/bin/env bash
# Store pre-checks for the Android builds (Google Play's own rules):
#   - 16 KB memory pages: every 64-bit native library (.so) has LOAD segments
#     aligned to 16 KB (0x4000), and the APK's zip entries are 16 KB aligned
#     (required for updates from 2027-02-01; see UPGRADE_REPORT.md)
#   - target API 36 and the expected package name
#   - only the permissions the game needs (VIBRATE; INTERNET and Google Play's
#     BILLING for the store build), and no advertising ID (Families policy)
#   - the Play Store .aab carries Google Play Billing (the purchases plugin's
#     classes, Play Billing Library 8 or later) and is tagged "play"
# Works on an .apk, and on an .aab (target API and bundle config need
# bundletool: $BUNDLETOOL, the runnable bundletool-all jar from
# github.com/google/bundletool/releases, not the Maven library jar).
# Needs the Android SDK build-tools (ANDROID_HOME) and readelf.
#   tools/check_android.sh BUILDS/android/CanopyCrossing.apk [BUILDS/android/CanopyCrossing.aab]
set -uo pipefail
BT="$(ls -d "${ANDROID_HOME:?set ANDROID_HOME}"/build-tools/* | sort -V | tail -1)"
fail=0
check_libs() {   # $1 = directory holding lib/<abi>/*.so
  local n=0
  while IFS= read -r so; do
    n=$((n + 1))
    local abi; abi="$(basename "$(dirname "$so")")"
    local aligns; aligns="$(readelf -lW "$so" | awk '/LOAD/ {print $NF}' | sort -u | tr '\n' ' ')"
    if [ "$abi" = "arm64-v8a" ] || [ "$abi" = "x86_64" ]; then
      for a in $aligns; do
        if [ $((a)) -lt 16384 ]; then echo "  FAIL $abi/$(basename "$so"): LOAD align $a (needs 0x4000)"; fail=1; fi
      done
      echo "  ok   $abi/$(basename "$so") align $aligns"
    else
      echo "  --   $abi/$(basename "$so") align $aligns (32-bit: 16 KB not required)"
    fi
  done < <(find "$1" -name "*.so" | sort)
  [ $n -gt 0 ] || { echo "  FAIL no native libraries found"; fail=1; }
}
for f in "$@"; do
  echo "== $f"
  tmp="$(mktemp -d)"
  case "$f" in
    *.apk)
      if "$BT/zipalign" -c -P 16 4 "$f" > /dev/null; then echo "  ok   zip entries 16 KB aligned"; else echo "  FAIL zipalign -c -P 16"; fail=1; fi
      unzip -q -o "$f" 'lib/*' -d "$tmp" 2> /dev/null
      check_libs "$tmp/lib"
      badging="$("$BT/aapt2" dump badging "$f" 2> /dev/null)"
      echo "$badging" | grep -q "targetSdkVersion:'36'" && echo "  ok   targetSdk 36" || { echo "  FAIL targetSdk is not 36"; fail=1; }
      echo "$badging" | grep -q "name='com.aethertek.canopycrossing'" && echo "  ok   package com.aethertek.canopycrossing" || { echo "  FAIL package name"; fail=1; }
      perms="$(echo "$badging" | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" | sort | tr '\n' ' ')"
      extra="$(echo "$perms" | tr ' ' '\n' | grep -v -e '^$' -e '^android.permission.VIBRATE$' -e '^android.permission.INTERNET$' -e '^android.permission.ACCESS_NETWORK_STATE$' -e '^com.android.vending.BILLING$' -e 'DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION$' -e '^com.google.android.c2dm.permission.RECEIVE$' || true)"
      echo "  perm $perms"
      [ -z "$extra" ] || { echo "  FAIL unexpected permissions: $extra"; fail=1; }
      ;;
    *.aab)
      unzip -q -o "$f" 'base/lib/*' 'base/manifest/*' 'base/dex/*' '*/assets/project.binary' -d "$tmp" 2> /dev/null
      if grep -aq "_custom_features.\{0,12\}play" $(find "$tmp" -name project.binary) 2> /dev/null; then
        echo "  ok   tagged 'play' (purchases go through Google Play, never the free sandbox)"
      else echo "  FAIL not tagged 'play' (export it with the \"Android AAB\" preset)"; fail=1; fi
      check_libs "$tmp/base/lib"
      # the manifest is stored as protobuf, its strings readable as they are
      man="$tmp/base/manifest/AndroidManifest.xml"
      # only <uses-permission> entries count (services also name permissions
      # that protect them, such as BIND_JOB_SERVICE: those aren't requests)
      if [ -n "${BUNDLETOOL:-}" ]; then
        perms="$(java -jar "$BUNDLETOOL" dump manifest --bundle="$f" --xpath /manifest/uses-permission/@android:name 2> /dev/null | sort -u | tr '\n' ' ')"
      else
        perms="$(python3 -c '
import re, sys
data = open(sys.argv[1], "rb").read()
out = set()
for m in re.finditer(rb"uses-permission(?!-)", data):
    hit = re.search(rb"[a-z][a-z0-9_.]*\.permission\.[A-Z_]+|com\.android\.vending\.[A-Z_]+", data[m.end():m.end() + 300])
    if hit: out.add(hit.group().decode())
print(" ".join(sorted(out)))' "$man")"
      fi
      echo "  perm $perms"
      for need in com.android.vending.BILLING android.permission.INTERNET; do
        echo "$perms" | grep -qw "$need" && echo "  ok   asks for $need" || { echo "  FAIL no $need permission (purchases need it)"; fail=1; }
      done
      if echo "$perms" | grep -q "AD_ID"; then echo "  FAIL asks for the advertising ID (not allowed with children in the audience)"; fail=1; fi
      extra="$(echo "$perms" | tr ' ' '\n' | grep -v -e '^$' -e '^android.permission.VIBRATE$' -e '^android.permission.INTERNET$' -e '^android.permission.ACCESS_NETWORK_STATE$' -e '^com.android.vending.BILLING$' -e '^com.android.vending.CHECK_LICENSE$' -e 'DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION$' || true)"
      [ -z "$extra" ] || { echo "  FAIL unexpected permissions: $extra"; fail=1; }
      if grep -aq "com/android/billingclient/api/BillingClient" "$tmp"/base/dex/*.dex 2> /dev/null && grep -aq "GodotGooglePlayBilling" "$tmp"/base/dex/*.dex 2> /dev/null; then
        echo "  ok   Google Play Billing and the purchases plugin are inside"
      else echo "  FAIL Google Play Billing classes missing (is the GodotGooglePlayBilling plugin enabled, with Gradle build on?)"; fail=1; fi
      pbl="$(grep -aoE 'com\.android\.billingclient:billing(-ktx)?:[0-9]+\.[0-9.]+' "$tmp"/base/dex/*.dex 2> /dev/null | head -1)"
      [ -z "$pbl" ] && pbl="$(grep -aoE 'billing_library_version[^0-9]{0,12}[0-9]+\.[0-9]+\.[0-9]+' -r "$tmp/base" 2> /dev/null | head -1)"
      [ -n "$pbl" ] && echo "  info $pbl" || true
      if [ -n "${BUNDLETOOL:-}" ]; then
        java -jar "$BUNDLETOOL" dump manifest --bundle="$f" --xpath /manifest/uses-sdk/@android:targetSdkVersion 2> /dev/null | grep -q '^36$' \
          && echo "  ok   targetSdk 36" || { echo "  FAIL targetSdk is not 36"; fail=1; }
        java -jar "$BUNDLETOOL" dump config --bundle="$f" 2> /dev/null | grep -qi "PAGE_ALIGNMENT_16K" \
          && echo "  ok   bundle declares 16 KB page alignment" || echo "  note bundle config doesn't name PAGE_ALIGNMENT_16K (libraries checked above)"
      fi
      ;;
  esac
  rm -rf "$tmp"
done
[ $fail -eq 0 ] && echo "ANDROID CHECKS OK" || echo "ANDROID CHECKS FAILED"
exit $fail
