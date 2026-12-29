#!/usr/bin/env bash
# Copies the mod into the game, or takes it out again.
# usage: tools/deploy.sh "path/to/FINAL FANTASY XII THE ZODIAC AGE" [--remove]
set -euo pipefail
game=${1:?path to the game folder}
scripts="$game/x64/scripts"
[ -f "$game/x64/FFXII_TZA.exe" ] || { echo "No FFXII_TZA.exe in $game/x64" >&2; exit 1; }
src="$(cd "$(dirname "$0")/.." && pwd)/x64/scripts"
rm -f "$scripts/BattleMusic.lua"; rm -rf "$scripts/battle_music"
if [ "${2:-}" = --remove ]; then echo "Removed."; exit; fi
cp -r "$src/BattleMusic.lua" "$src/battle_music" "$scripts/"
echo "Deployed to $scripts"
