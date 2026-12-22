<!--
  Eén waarde uit de preview. Woorden van Pleya zelf ("geen waarde", "ja") staan
  schuin en gedimd, zodat tekst uit het voorstel zich daar niet voor kan uitgeven.
-->
<script lang="ts">
  import { t } from '../i18n';
  import { shownValue } from './operations';
  import SafeText from './SafeText.svelte';

  let { value }: { value: unknown } = $props();
  const shown = $derived(shownValue(value));
</script>

{#if shown.kind === 'word'}
  <em class="word">{shown.text}</em>
{:else}
  <span class:json={shown.kind === 'json'}
    ><SafeText value={shown.text} limit={400} multiline={shown.kind === 'json'} /></span
  >
{/if}
{#if shown.rounded}
  <span class="note">{t('ops.changes.rounded')}</span>
{/if}

<style>
  .word {
    color: var(--ink-3);
  }

  .json {
    font-family: var(--font-mono);
    font-size: 13px;
  }

  .note {
    display: block;
    font-size: 13px;
    color: var(--warn-ink);
  }
</style>
