/**
 * Tekst die van een agent of uit een bestandsnaam komt, zo opdelen dat niets
 * onzichtbaars zijn werk kan doen. Een bidi-teken draait "exe.gpj" om, een
 * zero-width teken maakt twee namen gelijk voor het oog, en een lange naam duwt
 * het echte einde uit beeld. Wie iets goedkeurt moet dat kunnen zien.
 *
 * Er wordt niets weggegooid: een verborgen teken wordt een zichtbaar stukje
 * `U+202E`, en wat is afgekapt is met het aantal tekens erbij uit te klappen.
 */

export interface Segment {
  hidden: boolean;
  text: string;
}

// Cc en Cf (besturing, bidi, zero-width, tags), regel- en alineascheiding, losse
// surrogaten en privégebruik, spaties anders dan de gewone en de harde, en de
// letters die leeg tekenen: Hangul-vullers, braille leeg, CGJ, variatieselectors.
const HIDDEN =
  /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}\p{Cs}\p{Co}\u034F\u115F\u1160\u17B4\u17B5\u180B-\u180F\u2800\u3164\uFFA0\uFE00-\uFE0F\u{E0100}-\u{E01EF}]|(?![ \u00A0\u202F])\p{Zs}/u;
const EMOJI = /\p{Extended_Pictographic}|\p{Emoji_Modifier}|\uFE0F/u;
/** Zoveel stapelaccenten op één letter is nog schrift; daarna is het verf. */
const MAX_MARKS = 4;
/** Zoveel verborgen tekens op rij krijgen een eigen naam; de rest wordt geteld. */
const MAX_NAMED = 3;

const codeName = (char: string) =>
  `U+${char.codePointAt(0)!.toString(16).toUpperCase().padStart(4, '0')}`;

/** Emoji-variant of samengestelde emoji: gewoon zichtbaar, dus geen melding. */
function partOfEmoji(chars: string[], index: number): boolean {
  const char = chars[index];
  const before = chars[index - 1] ?? '';
  if (char === '\uFE0F') return /\p{Emoji}/u.test(before);
  return char === '\u200D' && EMOJI.test(before) && /\p{Extended_Pictographic}/u.test(chars[index + 1] ?? '');
}

export function segments(value: string, multiline = false): Segment[] {
  const chars = [...value];
  const out: Segment[] = [];
  let run: string[] = [];
  let marks = 0;
  const flush = () => {
    if (run.length === 0) return;
    const named = run.slice(0, MAX_NAMED).map(codeName).join(' ');
    out.push({ hidden: true, text: run.length > MAX_NAMED ? `${named} +${run.length - MAX_NAMED}` : named });
    run = [];
  };
  chars.forEach((char, index) => {
    marks = /\p{M}/u.test(char) ? marks + 1 : 0;
    const hidden =
      marks > MAX_MARKS ||
      (HIDDEN.test(char) && !(multiline && char === '\n') && !partOfEmoji(chars, index));
    if (hidden) {
      run.push(char);
      return;
    }
    flush();
    const last = out[out.length - 1];
    if (last && !last.hidden) last.text += char;
    else out.push({ hidden: false, text: char });
  });
  flush();
  return out;
}

export interface Clipped {
  text: string;
  /** Hoeveel tekens er na het afkappen niet staan; 0 als alles er staat. */
  rest: number;
}

export function clip(value: string, limit: number): Clipped {
  const chars = [...value];
  return chars.length <= limit
    ? { text: value, rest: 0 }
    : { text: chars.slice(0, limit).join(''), rest: chars.length - limit };
}

/** Voor een aria-label of dialoogtitel, waar geen opmaak past. */
export function plainText(value: string, limit = 120): string {
  const { text, rest } = clip(value, limit);
  const shown = segments(text)
    .map((s) => (s.hidden ? `[${s.text}]` : s.text))
    .join('');
  return rest > 0 ? `${shown}…` : shown;
}
