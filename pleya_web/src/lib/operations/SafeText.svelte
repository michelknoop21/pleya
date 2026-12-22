<!--
  Tekst uit een voorstel, altijd als tekst en nooit als HTML: Svelte ontsnapt
  elke `{...}`, en hier staat geen enkele `@html`. Verborgen tekens staan er als
  code tussen, lange tekst is afgekapt met het aantal weggelaten tekens. `<bdi>`
  houdt de schrijfrichting van een naam binnen die naam.

  Wat hier nog is afgekapt meldt zich bij `watchCovered`, zodat goedkeuren pas
  kan als alles in beeld staat.
-->
<script lang="ts">
  import { t } from '../i18n';
  import { formatCount } from '../util/format';
  import { coveredWatch } from './covered.svelte';
  import { clip, segments } from './visibleText';

  interface Props {
    value: string;
    limit?: number;
    /** Uit binnen een link of knop: daar mag geen tweede knop in. */
    expandable?: boolean;
    multiline?: boolean;
  }

  let { value, limit = 160, expandable = true, multiline = false }: Props = $props();

  const watch = coveredWatch();
  let expanded = $state(false);
  const clipped = $derived(expanded ? { text: value, rest: 0 } : clip(value, limit));
  const parts = $derived(segments(clipped.text, multiline, clipped.rest > 0));
  const long = $derived(clip(value, limit).rest > 0);

  $effect(() => {
    if (clipped.rest > 0) return watch?.cover();
  });
</script>

<bdi class="safe" class:safe--multi={multiline}
  >{#each parts as part, index (index)}{#if part.mixed}<code class="safe__code"
        >{t('ops.text.mixed', { letters: part.text })}</code
      >{:else if part.hidden}<code class="safe__code"
        ><span class="visually-hidden">{t('ops.text.hidden')} </span>{part.text}</code
      >{:else}{part.text}{/if}{/each}</bdi
>{#if clipped.rest > 0}<span class="safe__rest"
    >… {t('ops.text.rest', { count: formatCount(clipped.rest) })}</span
  >{/if}{#if expandable && long}{' '}<button
    type="button"
    class="safe__more"
    aria-expanded={expanded}
    onclick={() => (expanded = !expanded)}>{expanded ? t('ops.text.less') : t('ops.text.more')}</button
  >{/if}

<style>
  .safe {
    overflow-wrap: anywhere;
  }

  .safe--multi {
    white-space: pre-wrap;
  }

  .safe__code {
    margin: 0 2px;
    padding: 0 5px;
    border: 1px solid color-mix(in srgb, var(--amber) 45%, transparent);
    border-radius: 5px;
    font-family: var(--font-mono);
    font-size: 0.8em;
    font-weight: 500;
    color: var(--warn-ink);
    white-space: nowrap;
  }

  .safe__rest {
    color: var(--ink-3);
    font-weight: 400;
  }

  .safe__more {
    min-height: 24px;
    font-size: 13px;
    font-weight: 600;
    color: var(--ink);
    text-decoration: underline;
    text-underline-offset: 3px;
  }
</style>
