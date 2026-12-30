#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
space=io.unom.punktfunk.test.radio.$$
helper= app= other= keep=
trap 'kill $helper $app $other $keep 2>/dev/null || true; chmod 700 "$work/run"; rm -r "$work"' EXIT
mkdir "$work/run"
clang -Wall -Wextra -Werror -DFAKE="\"$work\"" -DRETRY_MS=50 "-DSPACE=\"$space\"" \
    "-DMARKER=\"$work/run/marker\"" "-DOLD_PLIST=\"$work/old.plist\"" "-DOLD_PROGRAM=\"$work/old\"" \
    "-DOLD_SERVICE=\"$space.old\"" "-DOLD_MARKER=\"$work/old.marker\"" "-DLAUNCHCTL=\"$work/launchctl\"" "$here/radio.c" -o "$work/radio-helper"
cat > "$work/hold.c" <<'C'
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
int main(int c, char **v) {
    int t; uint64_t s = 0;
    if (c == 2 && v[1][0] == 'r') {
        notify_register_check(SPACE ".ready", &t);
        notify_get_state(t, &s);
        printf("%llu.%llu", s >> 8, s & 0xff);
        return 0;
    }
    if (c == 2 && v[1][0] == 'h') return notify_post(SPACE ".hello") != 0;
    if (c == 2) {
        notify_register_check(SPACE ".status", &t);
        notify_get_state(t, &s);
        printf("%llu", s & 0xff);
        return 0;
    }
    notify_register_check(SPACE ".hold", &t);
    if (c == 3 && v[2][0] == 'k') pause();
    for (int i = 2; i < c; i++) {
        notify_set_state(t, strtoull(v[i], 0, 10));
        notify_post(SPACE ".hold");
    }
    usleep(350000);
    return 0;
}
C
clang "-DSPACE=\"$space\"" "$work/hold.c" -o "$work/hold"
hold() { "$work/hold" hold "$@"; }
radio() { cat "$work/radio" 2>/dev/null || echo none; }
begin() { : > "$work/log"; "$work/radio-helper" >> "$work/log" 2>/dev/null & helper=$!; ready; sleep 0.4; }
ready() { i=0; while [ "$("$work/hold" status)" = 0 ] && [ $i -lt 100 ]; do i=$((i + 1)); sleep 0.05; done; }
finish() { hold 0; kill -9 $helper; wait $helper 2>/dev/null || true; rm -f "$work/run/marker" "$work"/fail-*; }
expect() {
    owes=no; [ -e "$work/run/marker" ] && owes=yes
    got="$(radio) status=$("$work/hold" status) owes=$owes"
    [ "$got" = "$2" ] || { echo "FAIL $1: '$got', wanted '$2'"; exit 1; }
    echo "ok $1"
}
"$work/hold" hold keep & keep=$!
IDLE=1 PAUSED=2 OFF=3 MISSING=4 PAUSE_FAILED=6 RESTORE_FAILED=7
sleep 600 & app=$!
sleep 600 & other=$!

printf up > "$work/radio"; begin
expect "idle leaves the radio on" "up status=$IDLE owes=no"
hold $app; expect "a stream turns it off" "down status=$PAUSED owes=yes"
hold $app; expect "holding twice changes nothing" "down status=$PAUSED owes=yes"
hold 0; expect "the end turns it on" "up status=$IDLE owes=no"
hold 999999; expect "a dead process holds nothing" "up status=$IDLE owes=no"
hold $app 0 $app; expect "stop then start ends paused" "down status=$PAUSED owes=yes"
hold $other; kill -9 $app; wait $app 2>/dev/null || true; sleep 0.3; expect "the old app's exit keeps the new hold" "down status=$PAUSED owes=yes"
kill -9 $other; wait $other 2>/dev/null || true; sleep 0.3; expect "a crash turns it on" "up status=$IDLE owes=no"
sleep 600 & app=$!
hold $app; printf up > "$work/radio"; kill -USR1 $helper; sleep 0.3
expect "waking pauses it again" "down status=$PAUSED owes=yes"
finish

printf down > "$work/radio"; begin
hold $app; expect "a radio already off stays the user's" "down status=$OFF owes=no"
hold 0; expect "the end leaves it off" "down status=$IDLE owes=no"
[ ! -s "$work/log" ] || { echo "FAIL an off radio was written"; exit 1; }
hold $app; printf up > "$work/radio"; kill -USR1 $helper; sleep 0.3
expect "turned on during a stream pauses" "down status=$PAUSED owes=yes"
hold 0; expect "and comes back on" "up status=$IDLE owes=no"
finish

rm "$work/radio"; begin
hold $app; expect "no radio is reported" "none status=$MISSING owes=no"
hold 0; expect "and nothing is owed" "none status=$IDLE owes=no"
finish

printf up > "$work/radio"; begin
touch "$work/fail-read"; hold $app; expect "an unreadable radio is not paused" "up status=$PAUSE_FAILED owes=no"
rm "$work/fail-read"; touch "$work/fail-write"; hold 0; hold $app
expect "a refused change is not paused" "up status=$PAUSE_FAILED owes=no"
[ "$(grep -c down "$work/log")" -eq 5 ] || { echo "FAIL retries: $(grep -c down "$work/log")"; exit 1; }
rm "$work/fail-write"; hold 0; chmod 500 "$work/run"; hold $app
expect "no saved state means no change" "up status=$PAUSE_FAILED owes=no"
chmod 700 "$work/run"; hold 0; hold $app; expect "the next stream pauses again" "down status=$PAUSED owes=yes"
touch "$work/fail-write"; hold 0; expect "a failed restore stays owed" "down status=$RESTORE_FAILED owes=yes"
rm "$work/fail-write"; kill -9 $helper; wait $helper 2>/dev/null || true; begin
expect "a restarted helper restores it" "up status=$IDLE owes=no"
hold $app; kill -9 $helper; wait $helper 2>/dev/null || true; begin
expect "a restarted helper keeps the pause" "down status=$PAUSED owes=yes"
kill -9 $helper; wait $helper 2>/dev/null || true; hold 0; begin
expect "a helper killed mid-stream restores on return" "up status=$IDLE owes=no"
hold $app; kill -TERM $helper; sleep 0.3
[ "$(radio)" = up ] && [ ! -e "$work/run/marker" ] || { echo "FAIL a stopped helper"; exit 1; }
echo "ok a stopped helper turns it on"
wait $helper 2>/dev/null || true; hold 0; rm -f "$work/run/marker"

# Build 253's helper: launchctl is a script here, "loaded" is a file.
cat > "$work/launchctl" <<C
#!/bin/sh
echo "\$1 \$2" >> "$work/calls"
[ ! -e "$work/refuse" ] || exit 5
case \$1 in bootout) rm -f "$work/loaded" ;; print) [ -e "$work/loaded" ] || exit 113 ;; esac
C
chmod +x "$work/launchctl"
old() { got=; for f in old.plist old old.marker loaded; do [ ! -e "$work/$f" ] || got="$got $f"; done; [ "$got" = "$2" ] || { echo "FAIL $1:$got"; exit 1; }; echo "ok $1"; }
stop() { kill -TERM $helper; wait $helper 2>/dev/null || true; }
printf down > "$work/radio"; begin; stop
[ ! -e "$work/calls" ] || { echo "FAIL a clean install called launchctl"; exit 1; }
echo "ok a clean install removes nothing"
touch "$work/old.plist" "$work/old" "$work/old.marker" "$work/loaded" "$work/refuse"
begin; old "a refused removal keeps every file" " old.plist old old.marker loaded"; stop
rm "$work/refuse"; begin; old "the next launch finishes it" ""
expect "and an off radio stays off" "down status=$IDLE owes=no"; stop
touch "$work/old.plist"; begin; old "a removal cut short starts over" ""

[ "$("$work/hold" ready)" = "$helper.2" ] || { echo "FAIL ready names its process"; exit 1; }
"$work/hold" hello; sleep 0.2; kill -0 $helper; echo "ok a current helper stays"
printf up > "$work/radio"; hold $app
mv "$work/radio-helper" "$work/previous"; cp "$work/previous" "$work/radio-helper"
"$work/hold" hello; sleep 0.4
! kill -0 $helper 2>/dev/null || { echo "FAIL a replaced helper stays"; exit 1; }
[ "$(radio)" = up ] && [ "$("$work/hold" ready)" = 0.0 ] || { echo "FAIL a replaced helper leaves the radio off"; exit 1; }
begin; expect "the updated helper takes the pause over" "down status=$PAUSED owes=yes"
hold 0; expect "and gives it back" "up status=$IDLE owes=no"

apps="$(cd "$work" && pwd -P)"
for a in A B; do mkdir -p "$apps/$a.app/Contents/MacOS"; cc -x c - -o "$apps/$a.app/Contents/MacOS/Punktfunk" <<'C'
#include <unistd.h>
int main(void) { alarm(30); pause(); }
C
done
cat > "$work/own.c" <<C
#define main helper_main
#include "$here/radio.c"
#undef main
#include <stdlib.h>
int main(int c, char **v) { strlcpy(program, v[1], sizeof program); return c == 3 && is_fluxarc(atoi(v[2])) ? 0 : 1; }
C
cc "$work/own.c" -o "$work/own"
"$apps/A.app/Contents/MacOS/Punktfunk" & mine=$!
"$apps/B.app/Contents/MacOS/Punktfunk" & theirs=$!
sleep 0.3; inside="$apps/A.app/Contents/Resources/Radio/helper"
ours=no others=no
"$work/own" "$inside" $mine && ours=yes
"$work/own" "$inside" $theirs && others=yes
kill $mine $theirs
[ "$ours $others" = "yes no" ] || { echo "FAIL own app=$ours another copy=$others"; exit 1; }
echo "ok only the app around the helper is heard"
