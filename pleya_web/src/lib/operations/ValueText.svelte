<!--
  Eén waarde uit de preview. Woorden van Pleya zelf ("geen waarde", "ja") staan
  schuin en gedimd, en tekst uit het voorstel staat tussen aanhalingstekens,
  zodat het een zich niet voor het ander kan uitgeven. Een id krijgt de naam die
  de server erbij gaf, en rechten die meer geven dan kijken vallen op.
-->
<script lang="ts">
  import StatusPill from '../components/StatusPill.svelte';
  import { t } from '../i18n';
  import { formatCount } from '../util/format';
  import { coveredWatch } from './covered.svelte';
  import { shownValue, type Names } from './operations';
  import SafeText from './SafeText.svelte';

  const FIRST = 12;

  let { value, field, names }: { value: unknown; field: string; names: Names } = $props();
  const shown = $derived(shownValue(value, field, names));

  const watch = coveredWatch();
  let all = $state(false);
  const long = $derived(shown.kind === 'list' && shown.entries.length > FIRST);
  $effect(() => {
    if (long && !all) return watch?.cover();
  });
</script>

{#if shown.kind === 'word'}
  <em class="word">{shown.text}</em>
{:else if shown.kind === 'text'}
  “<SafeText value={shown.text} limit={400} />”
{:else if shown.kind === 'number'}
  <SafeText value={shown.text} limit={400} />
{:else if shown.kind === 'json'}
  <span class="json"><SafeText value={shown.text} limit={400} multiline /></span>
{:else if shown.kind === 'row'}
  {shown.at}
  {#if shown.device}<span class="note">{t('ops.value.device')} “<SafeText value={shown.device} limit={80} />”</span>{/if}
{:else}
  <ul class="list">
    {#each all ? shown.entries : shown.entries.slice(0, FIRST) as entry, index (index)}
      <li class="entry" class:entry--right={entry.right !== undefined}>
        {#if entry.right}
          {#if entry.high}<span><StatusPill size="sm" tone="warn" label={entry.right} /></span>{:else}<span class="entry__right">{entry.right}</span>{/if}
        {/if}
        <span class="entry__name">
          {#if entry.name !== null}<span>“<SafeText value={entry.name} />”</span>{:else}<em class="word"
              >{t('ops.value.noName')}</em
            >{/if}
          {#if entry.id}<span class="entry__id"><SafeText value={entry.id} limit={60} /></span>{/if}
        </span>
      </li>
    {/each}
  </ul>
  {#if long}
    <button type="button" class="more" aria-expanded={all} onclick={() => (all = !all)}
      >{all ? t('ops.text.less') : t('ops.list.all', { count: formatCount(shown.entries.length) })}</button
    >
  {/if}
{/if}
{#if (shown.kind === 'number' || shown.kind === 'json') && shown.rounded}
  <span class="note note--warn">{t('ops.changes.rounded')}</span>
{/if}

<style>
  .word {
    color: var(--ink-3);
  }

  .json {
    font-family: var(--font-mono);
    font-size: 13px;
  }

  .list {
    display: grid;
    gap: 8px;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  /* Het recht staat voor de naam: achteraan zou het tegen de volgende kolom lopen. */
  .entry--right {
    display: grid;
    grid-template-columns: 92px minmax(0, 1fr);
  }

  .entry__right {
    color: var(--ink-2);
  }

  .entry__name {
    display: grid;
    min-width: 0;
  }

  .entry__id {
    font-family: var(--font-mono);
    font-size: 12px;
    color: var(--ink-3);
  }

  .more {
    min-height: 24px;
    margin-top: 8px;
    font-size: 13px;
    font-weight: 600;
    color: var(--ink);
    text-decoration: underline;
    text-underline-offset: 3px;
  }

  .note {
    display: block;
    font-size: 13px;
    color: var(--ink-3);
  }

  .note--warn {
    color: var(--warn-ink);
  }
</style>
