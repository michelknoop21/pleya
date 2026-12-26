// Fails when a font file differs from SOURCES.json, or when the guide uses a
// Material Symbols icon that is not in the site's subset: the page would then
// show the icon's name as text.
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const src = join(root, 'src');
const fontDir = join(src, 'lib/assets/fonts');
const manualDir = join(src, 'lib/content/manual');
const errors = [];

const { fonts } = JSON.parse(readFileSync(join(fontDir, 'SOURCES.json'), 'utf8'));
const recorded = new Map(fonts.flatMap((font) => font.files).map((entry) => [entry.file, entry.sha256]));
const present = readdirSync(fontDir).filter((name) => name.endsWith('.woff2'));

for (const name of present) {
  const hash = createHash('sha256').update(readFileSync(join(fontDir, name))).digest('hex');
  if (!recorded.has(name)) errors.push(`${name} is not in SOURCES.json`);
  else if (recorded.get(name) !== hash) errors.push(`${name} has another hash than SOURCES.json: ${hash}`);
}
for (const name of recorded.keys()) {
  if (!present.includes(name)) errors.push(`${name} is in SOURCES.json but not in ${relative(root, fontDir)}`);
}

const symbols = fonts.find((font) => font.family === 'Material Symbols Rounded');
const subset = new Set((new URL(symbols.stylesheet).searchParams.get('icon_names') ?? '').split(','));

function useIcon(name, file) {
  if (!subset.has(name)) {
    errors.push(`${relative(root, file)} uses the icon "${name}", which is not in the Material Symbols subset`);
  }
}

// One icon per chapter, in its frontmatter. Without one, manual.ts falls back
// to an icon of its own, so a missing line counts as an error here.
const chapters = readdirSync(manualDir).filter((name) => name.endsWith('.md'));
for (const name of chapters) {
  const file = join(manualDir, name);
  const frontmatter = /^---\r?\n([\s\S]*?)\r?\n---/.exec(readFileSync(file, 'utf8'))?.[1] ?? '';
  const icon = /^\s*icon\s*:\s*(.*?)\s*$/m.exec(frontmatter)?.[1].replace(/^(['"])(.*)\1$/, '$2');
  if (icon) useIcon(icon, file);
  else errors.push(`${relative(root, file)} has no icon`);
}

// Icons written out in a component.
for (const name of readdirSync(src, { recursive: true, encoding: 'utf8' })) {
  if (!name.endsWith('.svelte')) continue;
  const file = join(src, name);
  for (const match of readFileSync(file, 'utf8').matchAll(/material-symbols-rounded[^>]*>\s*([a-z0-9_]+)\s*</g)) {
    useIcon(match[1], file);
  }
}

if (chapters.length === 0) errors.push('no chapters found; did the guide move?');
if (errors.length > 0) {
  console.error(`check-fonts:\n${errors.map((error) => `  ${error}`).join('\n')}`);
  console.error('README.md, "Fonts", says how to add an icon or replace a file.');
  process.exit(1);
}
console.log(`check-fonts: ${present.length} files and ${subset.size} icons match`);
