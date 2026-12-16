#!/usr/bin/env bash
# Sings a 15 s song with -song under Xvfb and checks that UltraStar quits by itself.
set -u
app=$(realpath "$1"); out=$(realpath "$2"); mkdir -p "$out"
work=$(mktemp -d); song="$work/songs/CI - Direct"; mkdir -p "$song" "$work/home"
ffmpeg -loglevel error -f lavfi -i sine=frequency=440:duration=15 "$song/audio.mp3"
printf '%s\n' '#TITLE:Direct' '#ARTIST:CI' '#MP3:audio.mp3' '#BPM:120' '#GAP:4000' \
  ': 0 8 5 La' ': 10 8 7 la' '- 20' ': 24 8 9 la' ': 34 8 5 la' 'E' > "$song/CI - Direct.txt"
export HOME="$work/home" SDL_AUDIODRIVER=dummy LIBGL_ALWAYS_SOFTWARE=1 APPIMAGE_EXTRACT_AND_RUN=1
"$app" -song "$song/CI - Direct.txt" > "$out/stdout.log" 2>&1 &
pid=$!
for t in $(seq 1 150); do
  if ! kill -0 $pid 2>/dev/null; then break; fi
  (( t % 4 == 0 )) && import -window root "$out/$(printf %03d $t).png" 2>/dev/null
  # after the song: confirm the score and highscore screens
  (( t > 50 && t % 6 == 0 )) && xdotool key Return
  sleep 1
done
ok=1
if kill -0 $pid 2>/dev/null; then echo "FAIL: still running after ${t}s"; kill -9 $pid; ok=0
else wait $pid; code=$?; echo "exited after ~${t}s with code $code"; [ $code = 0 ] || ok=0
fi
find "$HOME" -name '*.log' -exec cp {} "$out/" \;
tail -n 60 "$out/stdout.log"; grep -h -iE 'Finish|OnShow|error' "$out"/*.log | tail -n 60
grep -q -h 'TScreenSingController.Finish' "$out"/*.log || { echo "FAIL: the sing screen never finished"; ok=0; }
[ $ok = 1 ] && echo PASS
[ $ok = 1 ]
