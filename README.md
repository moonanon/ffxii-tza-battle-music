# FFXII: The Zodiac Age - Battle Music

This is a work-in-progress mod for FINAL FANTASY XII THE ZODIAC AGE (PC) that gives normal fights their own battle music.

- When a fight starts, the field song fades out and "Flash of Steel" fades in.
- 6 seconds after the last enemy is gone, the field song fades back in.
- The next fight picks the battle song up where it stopped.
- Boss themes, story scenes and towns are left alone.

The mod uses the song that's already in the game and contains no music itself.

## Companion mods

These are separate mods that go well with this one. None of them needs the others.

- [Immersive Camera](https://github.com/moonanon/ffxii-immersive-camera): changes the overworld and battle cameras to be more reminiscent of Final
  Fantasy XIII and later games.
- [Battle Queue](https://github.com/moonanon/ffxii-tza-battle-queue): lets you queue up commands for each party member in battle.
- [Battle Spacing](https://github.com/moonanon/ffxii-tza-battle-spacing): stops your party members and enemies from awkwardly clumping up.
- [Hybrid Job Titles](https://github.com/moonanon/ffxii-tza-job-combination-titles): shows one title for a character's two jobs.

## Installation

You need the Steam version of the game (1.0.4.0) and:
- [FF12 External File Loader](https://www.nexusmods.com/finalfantasy12/mods/170)
- [FF12 LUA Loader](https://www.nexusmods.com/finalfantasy12/mods/171) 1.9.8 or later

1. Click **Code** at the top of this page, then **Download ZIP**.
2. Copy the `x64` folder from it into the game folder (the one with `FFXII_TZA.vbf`), so the script lands at
   `x64/scripts/BattleMusic.lua`.
3. Restart the game. If your game build differs, the mod changes nothing and logs why in `x64/hook.log`.

Uninstall by deleting `x64/scripts/BattleMusic.lua` and `x64/scripts/battle_music`.

## Which songs make way

Only the field and dungeon songs listed in `x64/scripts/battle_music/songs.lua`. In areas with another song, the music stays
as it is. To leave out an area, delete its line.

## Development

- `tools/deploy.sh "<game folder>"` installs a working copy (`--remove` uninstalls).
- Tests: `lua tests/run.lua` (Lua 5.4). `tests/hook_test.sh` runs the hook against your own `FFXII_TZA.exe`; it needs builds
  of AsmJit and AsmTK.

## AI disclosure

This mod was made with an AI coding assistant, which wrote most of the code, tests and documentation. I decide what the
mod does and how it should feel, and play-test it in the game. The music is the game's own; none of it is AI-generated.

## Credits

- **ffgriever** for the FF12 External File Loader and FF12 LUA Loader.
- **Xeavin** for the LUA Loader documentation.

An unofficial fan project, not affiliated with or endorsed by Square Enix. FINAL FANTASY is a trademark of Square Enix.
You need your own copy of the game; no game files are included.
