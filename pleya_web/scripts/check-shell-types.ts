/**
 * Loopt de gebouwde bundel na: elk bestand dat de service worker in de schil
 * zet moet van een soort zijn dat `shellWorker.ts` kent. Anders mislukt de
 * installatie van de worker bij elke bezoeker, zonder dat een test het ziet.
 *
 * De worker bouwt zijn lijst uit wat de build oplevert, dus een nieuw soort
 * bestand uit de bundelaar valt alleen hier op. Draait na `bun run build`.
 */
import { readdirSync } from 'node:fs';
import { join } from 'node:path';

import { shellAssets } from '../src/lib/pwa/shellPolicy.js';
import { shellPathProblem } from '../src/lib/pwa/shellWorker.js';

const root = join(import.meta.dirname, '..', process.argv[2] ?? 'build');
const files = readdirSync(root, { recursive: true, withFileTypes: true })
  .filter((entry) => entry.isFile())
  .map((entry) => `${entry.parentPath.slice(root.length)}/${entry.name}`.replaceAll('\\', '/'));
const shell = shellAssets(files);

if (shell.filter((path) => path.startsWith('/_app/immutable/')).length < 10) {
  console.error(`${root}: geen gebouwde bundel gevonden (te weinig bestanden in _app/immutable)`);
  process.exit(1);
}

const problems = shell.flatMap((path) => {
  const problem = shellPathProblem(path);
  return problem ? [`${path}: ${problem}`] : [];
});
if (problems.length > 0) {
  console.error('De service worker kent het soort van deze bestanden niet (src/lib/pwa/shellWorker.ts):');
  for (const line of problems) console.error(`  ${line}`);
  process.exit(1);
}
console.log(`schil: ${shell.length} bestanden, elk van een bekend soort`);
