# The Photo NASA Wouldn't Send to Aliens (Voyager Golden Record): build notes

## Where things are
- **Remotion project** (outside this repo, on purpose): `C:\Users\shrik\shorts-studio`
  - Scenes: `src/videos/voyager/` (`story.ts` shots, cameras, lens; `world.ts` sets and moving props; `cast.ts`
    characters and effect cards; `paint.ts` textures; `lights.ts` light presets). Built from the Svalbard folder; the
    post chain, captions and phone are the same. Characters use `geniza/toon.ts` (its "icecream" prop and "lick"
    face do the staged eating photo).
  - Voice and sound: `voyager/` (`script.txt`, `timing.py`, `align.py`, `tighten.py`, `audio.py`, `scratch_voice.ps1`,
    `scratch_fit.py`).
  - Renders: `out/voyager/` (`video.mp4` picture, `final.mp4` with sound, stills and contact sheets).
  - One command for render, mux, 1080p preview, motion stats and QA: `bash scripts/final_voyager.sh <preview name>`.
- Composition: `VoyagerShort`, 1080x1920 at 30 fps, rendered at 1440x2560.

## Shots (22)
The studio: a camera on its tripod, a glowing sheet, the flash on "picture", the NASA man strides in on "almost" →
the rocket on the pad, lifting off on "throw" → whip to the probe sailing away into the stars → orbit to the gold
record on its side → whip to Sagan at his desk lifting the gold record → the turntable: speech bubbles on "hello", a
whale, notes → photos fly onto the cork wall (the middle slot stays empty) → truck along the wall as DNA, the planets
and a supermarket pin up → Sagan tossing photos over his shoulder → whip to the staged photo: she licks an ice cream,
he pours a jug at his face, the flash → the turntable: a guitar and jumping notes on "Chuck Berry" → the TV, then the
family laughing on "send more" → whip back to the sheet, the camera creeping in → clothes fly over the top on "naked"
→ the NASA man shakes his head, letters rain down → the light flips on: two silhouettes on the sheet, the flash →
the probe far out → it turns back, a glint on "photographed" → a sunbeam in the black with one blue speck → pull back
from the black print now in the wall's middle slot → truck along the full wall → a phone rises over the desk: one
brunch over and over, the blinkers light up on "blinking", then the picker and results screens for the plug.

The hook's question ("a picture of humans with no clothes on... almost?") stays open until shot 16 (~54 s): the sheet
is shown in the hook, revisited at 46 s, and only then explained.

## Sets (one world, side by side, every floor clear of the next)
- **STU** (x 0): the photo studio: concrete floor, a blue-grey paper backdrop, two softboxes, the tripod camera, the
  curtain (pipe frame, sheet, a lamp behind it, the silhouette layer), shown only in shots 1 and 13-16.
- **PAD** (x -400): sand, the sea, a concrete pad, the red service tower, the rocket (white core, banded boosters).
- **SPC** (x 400, y 40): no floor; stars on a sphere that travels with the camera, the Sun as a far glow; the probe
  (ten-sided bus, dish, booms, RTGs, scan platform, the record's cover on its side).
- **LAB** (x 800): wood-panelled office, carpet, the cork wall of 21 photo slots, the desk with a lamp, the turntable,
  a bookcase.
- **TVR** (x 1200): 1970s wallpaper, carpet, a couch, a wood TV with a glowing picture, a floor lamp.

## Status (2026-11-30, v2 final)
- **Final cut with the Charon narration: `voyager-v2-final.mp4`** (82.2 s, not in git; full size at
  `C:/Users/shrik/shorts-studio/out/voyager/final.mp4`).
- The take was 84.9 s; `voyager/tighten.py` cut 17 gaps between lines to 0.35 s (81.9 s). Whisper aligned all 289
  words after tightening (no interpolation), numbers included.
- User asks for this cut: the hook now shows the couple in front of the sheet under a heavy pixel mosaic (their two
  figures as coarse skin and hair blocks that reshuffle every 4 frames); the NASA man strides in front of them on
  "Almost." The TV shot holds on the picture and glides to the family just before "send more".
- Fixed after the first final render: the wider orbit in the staged eating photo put the tripod in front of the lens.
- Checks: motion median 2.2, still frames 14.3 %, -14.4 LUFS, peak -1.1 dBFS, no silences, no black, white or frozen
  frames. The four hard cuts are the whips. Still frames are high for the reason below (the dark space shots).
- Post caption (draft): The photo NASA wouldn't send to aliens 🛰️📀 #space #history #nasa #iphonestorage. On TikTok,
  switch on the "Your brand" content disclosure.

## Status (2026-11-30, v1)
- Script approved with hook C and the suspense pass. Built with placeholder timings (3.7 words/s, 83.4 s) and a
  Windows scratch voice. Waiting on the Charon take (VOICE_SCRIPT.md).
- Scratch cut: `voyager-v1-scratch-voice.mp4` in this folder (not in git); full size at
  `C:/Users/shrik/shorts-studio/out/voyager/final.mp4`.
- Checks: motion median 2.4, still frames 13.2 %, -15.2 LUFS, peak -1.0 dBFS, no silences, no black, white or frozen
  frames. The hard cuts are the four whips plus one dissolve the metric counts.
- Still frames are above target (Svalbard final: 4.7 %). By shot they sit almost entirely in space: the drift away
  (20 %), the probe far out (42 %), its turn (45 %) and the dot (79 %, a deliberate quiet beat). A dark frame with a
  small subject barely changes at 72x128 even while the camera moves. Fixed already: the hook, the eating photo, the
  turntable and the clothes went from 25-80 % to under 20 %, and the black frames at the space dissolves are gone.
  Next, if it still reads static on the real voice: bring the camera closer in shots 17-18, or brighten the dot shot.

## From voice to finished video
1. Save the narration as `C:\Users\shrik\shorts-studio\voyager\voice\voice_raw.wav`.
2. Copy voice_raw.wav to voice.wav, `python voyager/align.py`, then `python voyager/tighten.py` (shortens the gaps
   between lines to 0.35 s, writes voice.wav), then `python voyager/align.py` again on the tightened take.
3. `python voyager/timing.py voyager/voice/words.json` rewrites `timing.ts`; every shot, effect and caption follows it.
4. Check stills at the cue words (`BRIDGE_COMP=VoyagerShort node scripts/bridge-stills.mjs ...`).
5. `python voyager/audio.py` re-mixes the voice with the score and effects.
6. `bash scripts/final_voyager.sh voyager-v2-final` renders and runs the checks.

## Lessons from this build
- The space set sits at y 40, and `orbit()` takes absolute heights: pass `SPC[1] + y`, or the camera ends up 40 m
  under the probe looking up at the dish.
- A vertical frame is narrow: a 4 m probe at 5 m fills two thirds of the width. "Far out" needs 10-12 m.
- Photos flying from a desk near the camera pass right by the lens; start them low and far.
- A camera move that lerps its look point between two subjects (the TV, then the couch) passes through the empty
  wall between them; hold on the first and glide to the second with a second key instead.
- Widening an orbit for motion can pull a foreground prop (the tripod) into the lens path; check a still mid-orbit.
- Soft effect cards (dust, glows) close to the lens fill the frame with a faint square: skip any within ~3 m.
- `final_*.sh` made by sed from another short: replace the folder name before the short name, or the preview path
  breaks (svalbard-seed-vault became voyager-seed-vault).

## Plan usage (Pro)
- Build start: 5-hour window 12 %, weekly 39 % (2026-11-30).
- Scratch cut done (five new sets, a new score and effects, four still rounds, three full renders):
  5-hour window 12 % -> 34 %, weekly 39 % -> 42 %.
- Final with the real voice and the censored couple (two still rounds, two full renders): 5-hour window 34 % -> 47 %,
  weekly 42 % -> 44 %.
