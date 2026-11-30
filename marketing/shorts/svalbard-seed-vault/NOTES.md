# The Doomsday Vault That Sprang a Leak (Svalbard seed vault): build notes

## Where things are
- **Remotion project** (outside this repo, on purpose): `C:\Users\shrik\shorts-studio`
  - Scenes: `src/videos/svalbard/` (`story.ts` shots, cameras, lens; `world.ts` sets and moving props; `cast.ts`
    characters and effect cards; `paint.ts` textures; `lights.ts` light presets). Built from the Collyer folder; the
    post chain, captions and phone are the same. Characters use `geniza/toon.ts`, which gained a parka hood
    (`hat: "hood"`) and a hard hat (`hat: "hardhat"`).
  - Voice and sound: `svalbard/` (`script.txt`, `timing.py`, `align.py`, `tighten.py`, `audio.py`, `scratch_voice.ps1`,
    `scratch_fit.py`).
  - Renders: `out/svalbard/` (`video.mp4` picture, `final.mp4` with sound, stills and contact sheets).
  - One command for render, mux, 1080p preview, motion stats and QA: `bash scripts/final_svalbard.sh <preview name>`.
- Composition: `SvalbardShort`, 1080x1920 at 30 fps, rendered at 1440x2560.

## Shots (20)
The entrance in the snow, water seeping from under the door on "leak" → the polar bear sign in Longyearbyen, a bear
strolling past → crane down the slope to a worker, a blast puff on "blasted" → truck along the seed shelves, a crop
pops up on each of "rice, beans, wheat, barley" → the keeper walks the cold hall, frost breath → low across the shelves
as the lights cut out on "failed" (same camera move, the hall goes blue) → rise to the glowing roof art, an asteroid
bonks off the mountain on "asteroids" → rain on the grey half-melted slope → meltwater running down to the door → the
steel entrance tunnel: water slides in and freezes on "froze" → the keeper chips the ice, the seed-hall door dry behind
→ crane out from the keeper at the door, a kick on "broke" → workers and a new concrete wall going up → push to a shelf
with boxes missing → the empty seed bank in Aleppo, dust in the window light → keepers carry boxes to a small plane on
the snow → farmers sow, the shoots come up in a wave on "grew" → down the hall to one box on its own → a phone rises
over it: forty copies of the same sunset, then the picker and results screens for the plug.

## Sets (one world, side by side, every floor clear of the next)
- **MTN** (x 0): snow apron and the slope behind the entrance (snow or wet by light), the concrete entrance block with
  the glowing art, the steel door, rock outcrops, far peaks and the fjord; the seep, the rivulets, the ditch, the new
  wall and the plane, each shown only in its shots.
- **TWN** (x -400): ten coloured wooden houses on a snowy road, the bear sign (unlit painted face).
- **HAL** (x 400): the frosted seed hall: racks of seed boxes on both walls (the missing-box group hides from shot 15
  on), strip lights that switch off in the dark shot, the one box on its shelf at the end, the phone.
- **ETN** (x 800): the corrugated steel tube, work lamps, the seed-hall door, the water and ice sheets on the floor.
- **BNK** (x 1200): ochre plaster room, tiled floor, shelves of seed jars, a desk and two empty chairs, one window.
- **FLD** (x -800): ploughed rows, low hills, 286 shoots that grow in a wave.

## Status (2026-11-29, v3 final)
- **Final cut with the Charon narration: `svalbard-v3-final.mp4`** (75.4 s, not in git; full size at
  `C:/Users/shrik/shorts-studio/out/svalbard/final.mp4`).
- The take was 76.7 s; `svalbard/tighten.py` cut 14 gaps between lines to 0.35 s (75.3 s). Whisper aligned 257 of 262
  words; the two years ("two thousand eight", "twenty fifteen") came back as digits and were interpolated from their
  neighbours. Every line start sits within 0.11 s of the speech onset, so no hand fixes.
- Checks: motion median 2.2, still frames 4.7 %, -14.3 LUFS, peak -1.1 dBFS, no silences, no black, white or frozen
  frames. The five "hard cuts" are the four whips and the lights going out.
- Post caption (draft): The doomsday vault that sprang a leak 🌱🧊 #history #science #arctic #iphonestorage. On TikTok,
  switch on the "Your brand" content disclosure.

## Status (2026-11-29, v2)
- New callback joke (user's ask): "Your phone backs up everything too. Even that blurry photo of the inside of your
  pocket. Twice." The phone now shows a grid of blurry pocket shots, and the two identical ones light up on "Twice".
  Placeholder length 74.5 s.
- Opening rebuilt: the entrance is now a proper wedge (vertical front, the art leaning back, a roof running into the
  mountain, snow on the roof and drifted against the sides), with double steel doors, hinges, handles, a plate, a
  lamp, vehicle tracks and marker posts. The art is finer, mostly steel-white prisms. The camera comes in at three
  quarters, so the side shows. Snow drifts down, and the seep is a real sheet of water: it creeps from under the door
  on "sprang" and runs toward the lens, with drip ripples on it.
- Scratch cut: `svalbard-v2-scratch-voice.mp4` (Windows voice). Checks: motion median 2.1, still frames 3.1 %, -15.1 LUFS, peak -1.0 dBFS, no silences, no black, white or frozen frames. Waiting on the Charon take.

## Status (2026-11-29, v1)
- Script approved with hook A and the new standard plug. Built with placeholder timings (3.7 words/s, 72.9 s) and a
  Windows scratch voice.
- Scratch cut: `svalbard-v1-scratch-voice.mp4` in this folder (not in git); full size at
  `C:/Users/shrik/shorts-studio/out/svalbard/final.mp4`.
- Checks: motion median 2.3, still frames 3.8 %, -15.1 LUFS, peak -1.0 dBFS, no silences, no black, white or frozen
  frames. The five "hard cuts" are the four whips plus the lights going out (on purpose).
- Fixed after the first render: still frames were 16.6 %. The hall walk, the lights-out move, the rise to the roof art,
  the field and the last two shots moved too little for their long sets, so their camera moves were widened.
- Waiting on the real narration (VOICE_SCRIPT.md).

## From voice to finished video
1. Save the narration as `C:\Users\shrik\shorts-studio\svalbard\voice\voice_raw.wav`.
2. `python svalbard/align.py` with voice_raw copied to voice.wav, then `python svalbard/tighten.py` to shorten the
   gaps between lines to 0.35 s (writes voice.wav), then `python svalbard/align.py` again on the tightened take.
3. `python svalbard/timing.py svalbard/voice/words.json` rewrites `timing.ts`; every shot, effect and caption follows it.
4. Check stills at the cue words (`BRIDGE_COMP=SvalbardShort node scripts/bridge-stills.mjs ...`).
5. `python svalbard/audio.py` re-mixes the voice with the score and effects.
6. `bash scripts/final_svalbard.sh svalbard-v2-final` renders and runs the checks.

## Lessons from this build
- Looking straight down +z, screen right is world -x. Place characters with that in mind or they land on the wrong
  side of the frame.
- A low camera in front of a tall block can't see anything on the slope behind it: an effect meant to land "on the
  mountain" has to rise above the block's silhouette (the asteroid's snow puff sits high for that reason).
- An effect that lands on the hook's last word gets eaten by the whip out; start it a word earlier and crossfade
  instead of whipping.
- Pale water on pale snow disappears: give puddles a dark blue and real size.
- Whisper writes spoken years as digits; script.txt spells them out, so add them to SPOKEN in align.py next time
  (here they were interpolated, which was close enough).
- Long sets (a 27 m hall, open snow) need bigger camera moves than rooms: a 4 m dolly down a long hall measured as
  more than half still frames. Check still frames per shot, not just the total.

## Plan usage (Pro)
- Build start: 5-hour window 4 %, weekly 31 % (2026-11-29).
- Scratch cut done (six new sets, two new hats, a new score and effects, four still rounds, two full renders):
  5-hour window 4 % -> 24 %, weekly 31 % -> 34 %.
- v2 (rebuilt opening, pocket joke) and the final with the real voice: 5-hour window 24 % -> 52 %, weekly 34 % -> 37 %.
