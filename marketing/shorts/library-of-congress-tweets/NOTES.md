# The Library That Saved Every Tweet (Library of Congress): build notes

## Where things are
- **Remotion project** (outside this repo, on purpose): `C:\Users\shrik\shorts-studio`
  - Scenes: `src/videos/loc/`. Built from the Vatican folder; the post chain, captions and phone are unchanged.
    - `story.ts`: sets, shots, cameras, whips/crossfades, kicks and per-shot state (`doorAt` slams the archive door on
      "locked", `flowAt` and `moundAt` grow the card flood under the chute).
    - `world.ts`: the archive aisle (drawer walls, Jefferson's glass case, the card cabinet, the brass chute and card
      mounds), the living room at night, the server room, the domed building outside with the delivery truck, and the
      phone (a "2019 Screenshots" grid).
    - `cast.ts`: characters (the guy on the couch, the librarian, two drivers, the researcher, a crowd of eight) and
      effect cards (tweets, the SAVED stamp, the search screen, clock, padlock, the "SORRY. TOO MANY." note).
      `paint.ts`: textures (drawers, server racks, card piles, wallpaper, tweets, the tweet grid). `lights.ts`: presets.
  - Voice and sound live in `loc/`: `script.txt`, `timing.py`, `align.py`, `tighten.py`, `audio.py`,
    `scratch_voice.ps1`, `scratch_fit.py`, `shotframes.py` and `wf.py` (`python loc/wf.py 9 locked 4`).
  - Renders go to `out/loc/`: `video.mp4` (picture only), `final.mp4` (with sound), stills and contact sheets.
  - One command renders, muxes, makes the 1080p preview and runs motion stats and QA:
    `bash scripts/final_loc.sh <preview name>`.
- Composition: `LocShort`, 1080x1920 at 30 fps, rendered at 1440x2560.

## Shots (16)
1. **Hook:** a guy on a mustard couch at night posts "burrito!!"; a SAVED stamp slams on it on "on purpose".
2. The archive aisle, the librarian with the stamp.
3. Jefferson's draft in its glass case; the case light comes up on "Declaration".
4. The building in 2010: the delivery truck unloads crates of tweets.
5. The promise: the librarian signs; puzzled over the burrito tweet, "Hold that thought".
6. The chute: a trickle of tweet cards, then a flood ("half a billion a day"); the mound grows.
7. A hundred and seventy billion: the aisle buried in cards.
8. The server room: a researcher searches, the clock spins, asleep by "hours".
9. Lines 9-10, the lockup: the door slams on "locked", a padlock; longer tweets, photos and videos pile at the door.
10. The note on the door: "SORRY. TOO MANY.", the librarian gives up on "giving".
11. "And yes, it did want your burrito": the librarian holds it fondly.
12. Ordinary people: the crowd of eight, each with a tweet.
13. Too much: the card tower topples on "much".
14. Only what matters: the cabinet with three glowing cards (ballot, star, scroll).
15. The building at dusk.
16. The phone: a grid of tweet screenshots, the "2019 Screenshots" header on "nineteen", then the plug.

## Sets (one world, side by side)
- **ARCH** (x 0): the archive aisle with drawer walls, the glass case, cabinet, chute and mounds.
- **HOME** (x 400): wallpapered living room, night window, couch, lamp, coffee table.
- **SERV** (x 800): concrete server room, rack rows, the researcher's desk.
- **DOME** (x 1200): the domed building, plaza, delivery truck and crates (from the Vatican set, recoloured).

## Status (2026-12-08, v1 scratch)
- Script approved with hook A (see `SCRIPT.md`). Built on the scratch voice: Windows TTS fitted to placeholder
  timings at 3.7 words/s (70.9 s; the real Charon read, tightened, should land around 64-68 s).
- Still reviews: three rounds. Fixes: the outdoor shots had lost the building (a block replace had deleted the dome
  set; restored); the stamp shot and Jefferson's case were too far away; the note and cabinet shots cropped the
  librarian at the right edge; the wide outside shot didn't show the truck.
- **v1 scratch cut:** `loc-v1-scratch-voice.mp4` (1080p preview, not in git; 2K at `shorts-studio/out/loc/final.mp4`).
  Checks: 1440x2560, 70.9 s, -15.2 LUFS, peak -1.1 dBFS, no silences, no black, white or frozen frames; motion
  median 3.4, still frames 4.2 %. The three "hard cuts" (922, 1517, 1708) are the whips into lines 9, 15 and 16
  (the lockup, the cabinet and the dusk shot). Self-review of 17 frames from inside the moves found no crops or
  broken sets.
- Known small things for v2: some shots hold still for a beat (still frames 4.2 % vs the 3 % target); the cabinet
  shelves are empty until each kept tweet lands on its word.

- **v2 final (Charon):** `loc-v2-final.mp4` (1080p preview, not in git; 2K at `shorts-studio/out/loc/final.mp4`).
  - Voice fitting: the raw take was 90.6 s (~2.7 words/s). Align on the raw take, `tighten.py` (cut 35 gaps, 11.2 s;
    beats kept before "On purpose." and "From twenty nineteen.") to 79.4 s. The user found the opening slow, so lines
    1-3 are sped up 1.38x and the rest 1.2x (pitch kept, `atempo`), to 64.5 s. Untouched take `voice/voice_raw.wav`,
    tightened before the speed-up `voice/voice_tight.wav`.
  - Polish pass: shot 3 opened on an empty desk with the lamp in the way (now it pushes in on the case from the
    start); the card mounds shimmered (bigger, softer cards, less tiling); the librarian in the cabinet shot was cut
    by the right edge (moved in front of the cabinet, camera widened); the aisle lamp pools were switched off in the
    topple shot. Flicker check on 4 consecutive frames per shot: what's left is moving outlines and the floor grid.
  - Checks: 1440x2560, 64.7 s, -14.1 LUFS, peak -1.1 dBFS, no silences, no black, white or frozen frames; motion median
    3.1, still frames 3.0 %. The three "hard cuts" (211, 857, 1394) are whips.

## From voice to finished video
1. Record Charon from `VOICE_SCRIPT.md` and save it as `C:\Users\shrik\shorts-studio\loc\voice\voice_raw.wav`.
2. Run `python loc/align.py` first (Whisper word times aligned to `script.txt`), then `python loc/tighten.py`
   to shorten the gaps between lines and write `voice.wav`. If the take is still long, speed it up with pitch kept
   (`atempo`). Always align before tightening.
3. Run `python loc/timing.py loc/voice/words.json` to rewrite `timing.ts`. Every shot, effect and caption follows it.
4. Check stills: `REMOTION_TMP=C:/remotion-tmp BRIDGE_COMP=LocShort node scripts/bridge-stills.mjs out/loc/v9_ $(python loc/shotframes.py 0.5) 0.5`.
5. Run `python loc/audio.py` to re-mix the voice with the score and effects.
6. Run `bash scripts/final_loc.sh loc-v2-final` to render and run the checks.

## Post caption
```
The Library of Congress saved your dumbest tweet 🐦📚 #history #twitter #didyouknow
```
83 characters with emoji counted as 2. On TikTok, switch on the "Your brand" content disclosure.

## Plan usage (Pro)
- Start: 5-hour window 15 %, weekly 2 % (2026-12-08).
- After the v1 scratch cut: 5-hour window 5 % (a new window), weekly 5 % (2026-12-08). Script, research and the
  v1 build cost about 3 % of the week.
