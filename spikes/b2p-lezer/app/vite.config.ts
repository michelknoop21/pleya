import adapter from '@sveltejs/adapter-static';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';
import type { Config } from '@sveltejs/kit/vite';
import { csp as cspPleya } from './csp.ts';

// Variant A: de CSP van pleya_web letterlijk. Variant B: met de toevoegingen uit B2P_CSP_EXTRA,
// een JSON-object van directive naar extra bronnen.
const extra: Record<string, string[]> = JSON.parse(process.env.B2P_CSP_EXTRA ?? '{}');
const directives: Record<string, string[]> = { ...(cspPleya.directives as Record<string, string[]>) };
// Een sleutel die op '!' eindigt vervangt de directive; anders komen de bronnen erbij.
for (const [k, v] of Object.entries(extra)) {
  if (k.endsWith('!')) directives[k.slice(0, -1)] = v;
  else directives[k] = [...(directives[k] ?? []), ...v];
}

export const kitOptions: Config = {
  preprocess: vitePreprocess(),
  adapter: adapter({ pages: process.env.B2P_UIT ?? 'build', assets: process.env.B2P_UIT ?? 'build', fallback: 'index.html', precompress: false, strict: true }),
  csp: { mode: 'hash', directives: directives as NonNullable<Config['csp']>['directives'] }
};

export default defineConfig({ plugins: [sveltekit(kitOptions)], build: { sourcemap: false } });
