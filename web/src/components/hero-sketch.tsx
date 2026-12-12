"use client";

import { useId, type ReactNode } from "react";
import { between, penEase, sketchBox, useCelClock, wobble } from "@/components/phone-sketch";

// The hero's one drawing: a phone is sketched, pictures get stuffed into it
// until they spill over the edges, then every picture shrinks and fits with
// room to spare. It plays once, on the same 12fps cel clock as the step demos.

const LAST_CEL = 108;
const seconds = (cel: number) => cel / 12;

// Picture artwork is drawn on a 100 x 76 tile using absolute coordinates only,
// so `wobble` can nudge every point for the line boil.
type Shape = { d: string; fill?: string; width?: number };
type Picture = { bg: string; shapes: Shape[]; video?: boolean; big: Placement; small: Placement };
type Placement = { x: number; y: number; scale: number; turn: number };

const INK = "var(--ink)";
const MINT = "var(--mint)";
const SOFT = "var(--mint-soft)";
const PAPER = "var(--surface)";

const pictures: Picture[] = [
  {
    // Mountains
    bg: PAPER,
    big: { x: 152, y: 126, scale: 1.5, turn: -8 },
    small: { x: 173, y: 137, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 70 18 C 70 12 80 11 81 18 C 82 25 70 26 70 18 Z", fill: MINT },
      { d: "M 46 78 L 70 36 L 104 78 Z", fill: SOFT },
      { d: "M -4 78 L 36 22 L 70 78 Z", fill: MINT },
      { d: "M 25 37 L 32 43 L 37 37 L 42 43 L 46 38" },
      { d: "M 16 66 L 24 54 M 24 68 L 33 55", width: 1.2 },
    ],
  },
  {
    // Dog
    bg: SOFT,
    big: { x: 290, y: 146, scale: 1.45, turn: 7 },
    small: { x: 267, y: 137, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 30 78 C 32 62 68 62 70 78 Z", fill: PAPER },
      { d: "M 32 30 C 33 10 67 10 68 30 C 72 48 64 62 50 62 C 36 62 28 48 32 30 Z", fill: PAPER },
      { d: "M 35 20 C 22 16 15 34 21 49 C 29 52 33 42 35 20 Z", fill: INK },
      { d: "M 65 20 C 78 16 85 34 79 49 C 71 52 67 42 65 20 Z", fill: INK },
      { d: "M 46 53 C 45 63 55 63 54 53 Z", fill: "var(--tomato)" },
      { d: "M 42 33 L 42 36 M 58 33 L 58 36", width: 3.6 },
      { d: "M 45 43 C 47 41 53 41 55 43 C 54 48 46 48 45 43 Z", fill: INK },
      { d: "M 50 47 L 50 51 C 48 55 43 54 42 51 M 50 51 C 52 55 57 54 58 51" },
    ],
  },
  {
    // Sailboat, a video
    bg: PAPER,
    video: true,
    big: { x: 140, y: 244, scale: 1.45, turn: 5 },
    small: { x: 173, y: 209, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 52 10 C 66 20 74 34 76 46 L 52 47 Z", fill: MINT },
      { d: "M 47 16 C 40 28 34 38 28 46 L 47 47 Z", fill: SOFT },
      { d: "M 50 7 L 50 54" },
      { d: "M 24 53 L 80 53 C 76 64 70 67 64 67 L 38 67 C 31 66 27 61 24 53 Z", fill: INK },
      { d: "M 4 67 C 10 61 16 61 21 67 C 27 72 33 72 38 67 C 44 62 50 62 55 67 C 61 72 67 72 72 67 C 78 62 86 62 96 68" },
    ],
  },
  {
    // Two friends
    bg: MINT,
    big: { x: 302, y: 258, scale: 1.5, turn: -6 },
    small: { x: 267, y: 209, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 6 80 C 8 56 56 56 58 80 Z", fill: INK },
      { d: "M 44 80 C 46 60 92 60 95 80 Z", fill: PAPER },
      { d: "M 19 34 C 18 17 46 15 47 34 C 48 52 40 58 33 58 C 25 58 19 50 19 34 Z", fill: PAPER },
      { d: "M 17 36 C 12 10 52 6 49 34 C 43 32 38 28 35 23 C 31 30 24 33 17 36 Z", fill: INK },
      { d: "M 54 40 C 53 24 81 22 82 40 C 83 56 75 62 68 62 C 60 62 54 55 54 40 Z", fill: PAPER },
      { d: "M 53 38 C 50 18 85 16 83 38 C 76 33 62 32 53 38 Z", fill: SOFT },
      { d: "M 27 41 L 27 43 M 39 41 L 39 43 M 62 46 L 62 48 M 74 46 L 74 48", width: 3 },
      { d: "M 28 48 C 31 52 36 52 39 48 M 63 53 C 66 57 71 57 74 53" },
    ],
  },
  {
    // Birthday cake
    bg: SOFT,
    big: { x: 158, y: 350, scale: 1.4, turn: -5 },
    small: { x: 173, y: 281, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 22 40 L 78 40 L 78 68 L 22 68 Z", fill: PAPER },
      { d: "M 22 40 L 78 40 L 78 48 C 74 55 68 55 64 49 C 60 56 54 56 50 49 C 46 56 40 56 36 49 C 32 55 26 55 22 48 Z", fill: MINT },
      { d: "M 35 39 L 35 26 M 50 39 L 50 26 M 65 39 L 65 26", width: 3 },
      { d: "M 35 22 C 31 18 34 14 35 11 C 37 14 39 18 35 22 Z M 50 22 C 46 18 49 14 50 11 C 52 14 54 18 50 22 Z M 65 22 C 61 18 64 14 65 11 C 67 14 69 18 65 22 Z", fill: "var(--tomato)", width: 1.4 },
      { d: "M 12 69 L 88 69", width: 2.8 },
    ],
  },
  {
    // Concert, a video: the same one the step demos shrink
    bg: PAPER,
    video: true,
    big: { x: 286, y: 360, scale: 1.45, turn: 6 },
    small: { x: 267, y: 281, scale: 0.84, turn: 0 },
    shapes: [
      { d: "M 22 -3 L 46 56 L 8 56 Z", fill: MINT },
      { d: "M 78 -3 L 92 56 L 54 56 Z", fill: MINT },
      { d: "M 4 56 L 96 56" },
      { d: "M 7 79 C 5 60 21 60 20 79 Z M 25 79 C 23 57 41 57 39 79 Z M 44 79 C 42 61 58 61 57 79 Z M 62 79 C 60 57 78 57 76 79 Z M 80 79 C 79 61 96 61 94 79 Z", fill: INK },
      { d: "M 24 70 L 19 51 M 78 70 L 83 50", width: 3 },
    ],
  },
];

/** Overshoots a little past the target, then settles. */
const settle = (t: number) => 1 + 2.4 * (t - 1) ** 3 + 1.4 * (t - 1) ** 2;
const mix = (a: number, b: number, t: number) => a + (b - a) * t;

/** A pen stroke drawn up to `amount`. A finished line drops its dash entirely. */
function Stroke({ d, amount, width }: { d: string; amount: number; width: number }) {
  if (amount <= 0) return null;
  return (
    <path
      d={d}
      fill="none"
      stroke={INK}
      strokeWidth={width}
      strokeLinecap="round"
      strokeLinejoin="round"
      {...(amount < 1 ? { pathLength: 1, strokeDasharray: 1, strokeDashoffset: 1 - amount } : {})}
    />
  );
}

function PictureTile({ picture, index, time, pose }: { picture: Picture; index: number; time: number; pose: number }) {
  const id = useId();
  const start = 0.7 + index * 0.3;
  const trace = penEase(between(time, start, start + 0.35));
  const wash = between(time, start + 0.2, start + 0.5);
  const art = between(time, start + 0.25, start + 0.75);
  // A quick swell, then each picture shrinks into its slot, one after another.
  const swell = Math.sin(Math.PI * between(time, 3.2, 3.7)) * 0.06;
  const shrink = settle(between(time, 3.6 + index * 0.1, 4.2 + index * 0.1));
  if (trace <= 0) return null;

  const x = mix(picture.big.x, picture.small.x, shrink);
  const y = mix(picture.big.y, picture.small.y, shrink);
  const scale = mix(picture.big.scale, picture.small.scale, shrink) + swell;
  const turn = mix(picture.big.turn, picture.small.turn, shrink);
  const pen = 2.3 / scale; // The pen keeps its thickness while the picture shrinks.
  const frame = sketchBox(100, 76, 9, 5 + index * 31, pose);

  return (
    <g transform={`translate(${x} ${y}) rotate(${turn}) scale(${scale}) translate(-50 -38)`}>
      <defs>
        <clipPath id={`${id}-wash`}><rect x="-4" y="-4" width={108 * wash} height="84" /></clipPath>
        <clipPath id={`${id}-frame`}><path d={frame} /></clipPath>
      </defs>
      <g clipPath={`url(#${id}-wash)`}>
        <path d={frame} fill={picture.bg} />
        <g clipPath={`url(#${id}-frame)`}>
          {picture.shapes.map((shape, i) => {
            const d = wobble(shape.d, pose);
            return (
              <g key={i}>
                {shape.fill && <path d={d} fill={shape.fill} />}
                <Stroke d={d} amount={penEase(art)} width={((shape.width ?? 1.9) / 1.9) * pen * 0.85} />
              </g>
            );
          })}
        </g>
        {picture.video && (
          <g opacity={art < 1 ? 0 : 1}>
            <path d={wobble("M 8 16 C 8 5 26 5 26 16 C 26 27 8 27 8 16 Z", pose)} fill={PAPER} stroke={INK} strokeWidth={pen * 0.85} />
            <path d="M 14.5 11 L 21.5 16 L 14.5 21 Z" fill={INK} />
          </g>
        )}
      </g>
      <Stroke d={frame} amount={trace} width={pen} />
    </g>
  );
}

function Written({ from, time, children }: { from: number; time: number; children: ReactNode }) {
  const id = useId();
  const written = between(time, from, from + 0.4);
  return (
    <>
      <defs><clipPath id={id}><rect x="130" y="384" width={180 * written} height="34" /></clipPath></defs>
      <g clipPath={`url(#${id})`}>{children}</g>
    </>
  );
}

export function HeroSketch({ className = "" }: { className?: string }) {
  const { ref, cel } = useCelClock<HTMLDivElement>({ lastCel: LAST_CEL });
  // Before the clock starts (SSR, no JS, reduced motion) the drawing is complete.
  const time = seconds(cel < 0 ? LAST_CEL : cel);
  const pose = Math.floor(Math.max(cel, 0) / 2) % 3;
  const id = useId();

  const phone = penEase(between(time, 0, 0.75));
  const phoneWash = between(time, 0.4, 0.8);
  const body = sketchBox(212, 410, 38, 5, pose);
  const screen = sketchBox(194, 392, 30, 11, pose);

  const shrunk = between(time, 3.7, 4.6);
  const stored = shrunk > 0 ? mix(1, 0.34, penEase(shrunk)) : between(time, 0.9, 2.9);
  const track = sketchBox(160, 17, 6, 9, pose);
  const squeeze = between(time, 3.6, 4.3);

  return (
    <div ref={ref} className={`hero-sketch ${className}`} data-waiting={cel < 0 ? "" : undefined}>
      <svg
        viewBox="64 46 312 440"
        className="block h-auto w-full overflow-visible"
        role="img"
        aria-label="Drawing of an iPhone overflowing with photos and videos. Each one shrinks until they all fit, and the storage bar drops from full to mostly free."
      >
        <defs>
          <clipPath id={`${id}-phone`}><rect x="90" y="40" width="250" height={440 * phoneWash} /></clipPath>
          <clipPath id={`${id}-track`}><path d={track} /></clipPath>
        </defs>

        <g clipPath={`url(#${id}-phone)`}>
          <path d={body} transform="translate(123 69)" fill={MINT} />
          <path d={body} transform="translate(114 60)" fill={INK} />
          <path d={screen} transform="translate(123 69)" fill="var(--paper)" />
          <path d={wobble("M 200 86 C 200 78 240 78 240 86 C 240 94 200 94 200 86 Z", pose)} fill={INK} />
        </g>
        <g transform="translate(114 60)"><Stroke d={body} amount={phone} width={3} /></g>

        {pictures.map((picture, i) => (
          <PictureTile key={i} picture={picture} index={i} time={time} pose={pose} />
        ))}

        {/* Short pen ticks push in from both sides while the pictures shrink. */}
        {squeeze > 0 && squeeze < 1 && (
          <path
            d={wobble("M 22 180 L 48 190 M 12 256 L 42 256 M 22 332 L 48 322 M 418 180 L 392 190 M 428 256 L 398 256 M 418 332 L 392 322", pose)}
            transform={`translate(220 256) scale(${mix(1, 0.82, squeeze)}) translate(-220 -256)`}
            stroke="var(--mint-deep)"
            strokeWidth="5"
            strokeLinecap="round"
          />
        )}

        {/* Storage bar, hatched like the ones in the step demos. */}
        {phoneWash === 1 && (
          <g>
            {shrunk > 0 && (
              <Written from={4.4} time={time}>
                <text x="140" y="406" className="font-hand" fontSize="23" fill={INK}>Room to spare</text>
              </Written>
            )}
            <g transform="translate(140 419)">
              <path d={track} fill={INK} transform="translate(-1 3)" />
              <path d={track} fill={PAPER} />
              <g clipPath={`url(#${id}-track)`}>
                <rect width={160 * stored} height="18" fill={MINT} />
                {Array.from({ length: 20 }, (_, i) => i * 9 - 4).filter((x) => x + 10 < 160 * stored).map((x) => (
                  <path key={x} d={`M ${x} 18 l 12 -18`} stroke={INK} strokeWidth="1.3" opacity="0.28" />
                ))}
              </g>
              <path d={track} fill="none" stroke={INK} strokeWidth="2" />
            </g>
          </g>
        )}
      </svg>
    </div>
  );
}
