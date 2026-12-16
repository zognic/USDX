#!/usr/bin/env bash
# Under Xvfb, with a 15 s song:
#   direct: -song sings it and UltraStar quits by itself
#   pick:   -song -askplayers waits on the player screen; down to the name, right picks Bob, Bob sings
#   back:   -song -askplayers, Escape on the player screen quits without singing
set -u
app=$(realpath "$1"); out=$(realpath "$2"); mkdir -p "$out"
work=$(mktemp -d); song="$work/songs/CI - Direct"; mkdir -p "$song"
ffmpeg -loglevel error -f lavfi -i sine=frequency=440:duration=15 "$song/audio.mp3"
printf '%s\n' '#TITLE:Direct' '#ARTIST:CI' '#MP3:audio.mp3' '#BPM:120' '#GAP:4000' \
  ': 0 8 5 La' ': 10 8 7 la' '- 20' ': 24 8 9 la' ': 34 8 5 la' 'E' > "$song/CI - Direct.txt"
export SDL_AUDIODRIVER=dummy LIBGL_ALWAYS_SOFTWARE=1 APPIMAGE_EXTRACT_AND_RUN=1
ok=1
fail() { echo "FAIL [$name]: $*"; ok=0; }

start() {
  name=$1; shift
  export HOME="$work/$name"; mkdir -p "$HOME/.ultrastardx"
  printf '%s\n' '[Name]' 'P1=Alice' '' '[NameTemplate]' 'Name1=Alice' 'Name2=Bob' > "$HOME/.ultrastardx/config.ini"
  "$app" -ConfigFile "$HOME/.ultrastardx/config.ini" -ScoreFile "$HOME/.ultrastardx/scores.db" -song "$song/CI - Direct.txt" "$@" > "$out/$name.stdout.log" 2>&1 &
  pid=$!
}
shot() { import -window root "$out/$name-$1.png" 2>/dev/null; }
# waits for UltraStar to quit, confirming the score screens every few seconds if asked to
finish() {
  local limit=$1 confirm=$2 t
  for t in $(seq 1 $limit); do
    kill -0 $pid 2>/dev/null || break
    (( t % 8 == 0 )) && shot "$(printf %03d $t)"
    [ $confirm = yes ] && (( t > 45 && t % 6 == 0 )) && xdotool key Return
    sleep 1
  done
  if kill -0 $pid 2>/dev/null; then fail "still running after ${limit}s"; kill -9 $pid; wait $pid
  else wait $pid; code=$?; echo "[$name] exited after ~${t}s with code $code"; [ $code = 0 ] || fail "exit code $code"
  fi
  find "$HOME" -name '*.log' -exec sh -c 'for f; do cp "$f" "$0/'$name'.$(basename "$f")"; done' "$out" {} +
}
p1() { sed -n '/^\[Name\]/,/^\[/s/^P1=//p' "$HOME/.ultrastardx/config.ini" | tr -d '\r'; }
press() { for k; do xdotool key "$k"; sleep 1.5; done; }

# 1. -song alone, as on master: quits by itself, no key pressed, no score screen
start direct
finish 90 no

# 2. -showscores: still there well after the 15 s song, waiting on the score screen; Return leads out
start scores -showscores
sleep 55; shot score
kill -0 $pid 2>/dev/null || fail "quit without waiting on the score screen"
finish 120 yes

# 3. -askplayers: waits on the player screen, a name is picked with the arrows, that player sings
start pick -askplayers
sleep 25; shot players
kill -0 $pid 2>/dev/null || fail "quit before the player screen was answered"
press Down Down Down Right; shot picked
press Return
finish 120 no
[ "$(p1)" = Bob ] || fail "expected Bob, got '$(p1)'"

# 4. -askplayers, Escape on the player screen: quits without singing
start back -askplayers
sleep 25; shot players
press Escape
finish 40 no

# 5. both options together
start both -askplayers -showscores
sleep 25; press Return
sleep 55; shot score
kill -0 $pid 2>/dev/null || fail "quit without waiting on the score screen"
finish 120 yes

[ $ok = 1 ] && echo PASS
[ $ok = 1 ]
