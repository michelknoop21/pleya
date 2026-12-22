import { describe, expect, it } from 'vitest';
import { clip, plainText, segments } from './visibleText';

const hidden = (value: string) => segments(value).filter((s) => s.hidden).map((s) => s.text);

describe('verborgen tekens', () => {
  it.each([
    ['bidi-omkering', 'film\u202Egpj.exe', 'U+202E'],
    ['bidi-isolatie', 'a\u2066b', 'U+2066'],
    ['zero-width spatie', 'Zo\u200Bmer', 'U+200B'],
    ['zero-width joiner in gewone tekst', 'Zo\u200Dmer', 'U+200D'],
    ['BOM', '\uFEFFZomer', 'U+FEFF'],
    ['zacht afbreekstreepje', 'Zo\u00ADmer', 'U+00AD'],
    ['nieuwe regel', 'a\nb', 'U+000A'],
    ['nulbyte', 'a\u0000b', 'U+0000'],
    ['regelscheiding', 'a\u2028b', 'U+2028'],
    ['brede spatie', 'a\u2003b', 'U+2003'],
    ['Hangul-vuller', 'a\u3164b', 'U+3164'],
    ['leeg braille', 'a\u2800b', 'U+2800'],
    ['tagteken', 'a\u{E0041}b', 'U+E0041'],
    ['los surrogaat', 'a\uD800b', 'U+D800'],
    ['variatieselector zonder emoji', 'a\uFE01b', 'U+FE01']
  ])('maakt %s zichtbaar', (_name, value, code) => {
    expect(hidden(value)).toEqual([code]);
  });

  it.each([
    ['gewone tekst', 'Amélie & de "Zomer" (2024)'],
    ['een harde spatie', 'deel\u00A02'],
    ['Arabisch', 'فيلم'],
    ['Japans', '千と千尋の神隠し'],
    ['samengestelde emoji', '👨\u200D👩\u200D👧 en ❤\uFE0F'],
    ['Vietnamees met losse accenten', 'Vie\u0323\u0302t']
  ])('laat %s met rust', (_name, value) => {
    expect(segments(value)).toEqual([{ hidden: false, text: value }]);
  });

  it.each([
    ['een dubbele spatie', 'Zomer  2024', ['␣␣']],
    ['een spatie aan het eind', 'Films ', ['␣']],
    ['een spatie aan het begin', ' Films', ['␣']],
    ['een harde naast een gewone spatie', 'a \u00A0b', ['␣␣']]
  ])('maakt %s zichtbaar', (_name, value, codes) => {
    expect(hidden(value)).toEqual(codes);
  });
  it('meldt geen spatie aan het eind als er nog tekst volgt', () => {
    expect(segments('Films ', false, true)).toEqual([{ hidden: false, text: 'Films ' }]);
  });

  it.each([
    ['Cyrillisch in een Latijns woord', 'F\u0456lms', '\u0456'],
    ['Latijn in een Cyrillisch woord', 'Б\u0072ат\u044C\u044F', 'r'],
    ['Griekse omikron', 'Z\u03BFmer', '\u03BF'],
    ['met een zero-width teken ertussen', 'F\u200B\u0456lms', '\u0456']
  ])('meldt gemengd schrift in één woord: %s', (_name, value, letters) => {
    expect(segments(value).filter((s) => s.mixed).map((s) => s.text)).toEqual([letters]);
  });
  it.each(['Брат 2 (Brother 2)', 'Сталкер/Stalker', 'Αντίο Zomer', 'AKIRA アキラ', 'シン・ゴジラ Shin', 'Đường về Łódź', '5 µm', 'Čaroděj'])(
    'geeft geen melding op %s',
    (value) => expect(segments(value)).toEqual([{ hidden: false, text: value }])
  );

  it('houdt gestapelde accenten tegen en vat een lange reeks samen', () => {
    expect(hidden(`a${'\u0300'.repeat(40)}`)).toEqual(['U+0300 U+0300 U+0300 +33']);
  });

  it('laat regeleinden staan als de weergave ze toont', () => {
    expect(segments('{\n  a\n}', true)).toEqual([{ hidden: false, text: '{\n  a\n}' }]);
  });
});

describe('afkappen', () => {
  it('telt in tekens en breekt een emoji niet doormidden', () => {
    expect(clip('ab👍cd', 3)).toEqual({ text: 'ab👍', rest: 2 });
    expect(clip('abc', 3)).toEqual({ text: 'abc', rest: 0 });
  });
  it('geeft voor een label platte tekst met codes', () => {
    expect(plainText('a\u202Eb')).toBe('a[U+202E]b');
    expect(plainText('x'.repeat(200), 5)).toBe('xxxxx…');
    expect(plainText('F\u0456lms ')).toBe('Fіlms[U+0456][␣]');
  });
});
