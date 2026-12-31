# itsMJQ's remaining SR2 work, for 00xJS to merge and debug

Your 1.0 already contains everything from itsMJQ's 0.4.16. This folder holds the 0.4.13 to 0.4.15 work that
never reached the repo, because 0.4.16 went back to the 0.4.12 base after a crash and a loading stall.

Nothing here is loaded, built or installed by 1.0. `mjq-0.4.15/source/` was written against 0.4.12, so
merge it by feature. Copying the files over 1.0 would undo your fixes.

## What is left, by feature

| Feature | Where 1.0 stands | What this folder adds | What needs debugging |
|---|---|---|---|
| SR1 movement (walk, run, sprint, armed movement) | Parked, older version | `source/SRTweakMenu/sr1_gait.lua`, `source/host/gait_host.h`, `gait_event_aliases.h`, `anim_lookup_host.h`, `source/assets/sr1-gait/` (48 converted clips, 4 changed tables), `animation-tools/` | See the crash below. Choosing it was unreliable in play |
| SR1 kick on LB, with a prone combo | Parked, 0.4.10 version | `source/SRTweakMenu/prone_kick.lua`, `combat/` | The last run logged `kick: Original SR1 kick data is missing; restart after installing it`. The combo counts kicks that started, not hits that landed |
| Voice pitch and deep voice, player only | Slider says "Not working yet" | `source/host/player_voice_pitch.h`, `source/SRTweakMenu/face_body.lua`, `voice-pitch/INTEGRATION.md` | Never listened to in game. It clones the sound bank data in memory, so pedestrian banks stay untouched |
| Gang dots: Saints purple, story co-op | 0.4.16 version | `source/host/gangdots_host.h`, `source/SRTweakMenu/gangdots.lua` | Never confirmed in game |
| Lua callback registration | You have your own fix since 0.6.1 | `source/host/host.c` | Probably not needed. Reference only |
| HUD styles and weapon wheels | In the repo, switched off (`HUD_STYLES = false`) | `saints-reborn-huds/`: the finished Saints Reborn versions to match | They hide the health ring on the plain Steam game until a restart |

`source/SRTweakMenu/CHANGELOG.md` describes each version.

## The crash to know about first

SR2 has two animation lookup arrays with room for 5,500 entries. The stock game uses 5,437. The SR1 import
adds 130, for 5,567, and the overflow overwrites the Default animation group. A crash dump from 0.4.13 shows
the fault at `0x006EA0D0`. It can crash in ordinary play with the menu closed.

`anim_lookup_host.h` moves both arrays to larger ones before the tables load. That fixes this overflow. It
doesn't prove the rest of the import is safe: 0.4.14 stalled while loading, and the cause wasn't proven.

## Charged punches with Juiced Patch

`SR1MovingAttacks=1` in `juiced.ini` replaces the game's charged attack checks with "always false". Set it to 0.
`combat/CHARGE-ROOT-CAUSE.txt` has the addresses.

## Suggested order

1. Voice pitch. It is separate from the animation tables.
2. Gang dots.
3. The kick, using SR2's own `kick1` and prone kick moves, before any imported clip.
4. SR1 movement, one state at a time, with the enlarged arrays in place.

## Before you run anything

- The tests and Python tools still have paths from itsMJQ's PC and need adjusting.
- Don't copy `source/assets/sr1-gait/` into `Mods/` by itself. Without the enlarged arrays from
  `anim_lookup_host.h`, those tables cause the crash above.
- `animation-tools/` made the clips and tables. Rerunning it needs both games' own files.
- "Passed" in these notes means offline tests. None of this was accepted in game.

## The Saints Reborn HUDs

`saints-reborn-huds/` has itsMJQ's four HUD styles as they work in Saints Reborn. They are the target for the
SR2 versions in `hud_skins.lua`, `sr22_skin.lua`, `map_skin.lua` and `e3_skin.lua`.

| HUD | Files in `runtime/` |
|---|---|
| Saints Row '22 (called `tribal_hud` in the code) | `tribal_*.lua`, `hud_*.lua`, `hud_polish.bin`, `HUD-ASSETS.md` |
| Default+ | `native_hud.lua`, `hud_layout.lua`, `hud_settings.lua` |
| GTA x Saints Row | `map_*.lua`, `map_hud.bin` |
| E3 2005 | `e3_*.lua`, `e3_hud.bin`, with the separate pictures in `e3-2005-art/` |
| Shared | `hud_images.bin` |

- `previews/` shows how each one should look.
- The Lua uses Saints Row 1 addresses, and the `.bin` art is in Xbox 360 texture format. Use it as reference
  and convert the art. It won't run in SR2 as it is.
- The 285 MB 4K map texture set is left out because of its size.
