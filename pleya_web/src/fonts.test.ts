// @vitest-environment node
import { readdirSync, readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

const DIR = `${import.meta.dirname}/../static/fonts`;

describe('de lettertypen in static/fonts', () => {
  const licentie = readFileSync(`${DIR}/OFL.txt`, 'utf8');
  const fonts = readdirSync(DIR).filter((naam) => naam !== 'OFL.txt');

  it('staan elk bij naam in OFL.txt', () => {
    expect(fonts.length).toBeGreaterThan(0);
    for (const font of fonts) expect(licentie).toContain(font);
  });

  it('hebben hun copyright en de volledige OFL', () => {
    expect(licentie).toContain('Copyright 2016 The Inter Project Authors');
    expect(licentie).toContain('Copyright 2017 The Archivo Black Project Authors');
    expect(licentie).toContain('SIL OPEN FONT LICENSE Version 1.1');
    expect(licentie.trimEnd()).toMatch(/OTHER DEALINGS IN THE FONT SOFTWARE\.$/);
  });
});
