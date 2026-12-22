<!--
  De zin die zegt wat er gebeurt. Wat de server schreef is gewone tekst; een naam
  die erin is ingevuld staat tussen aanhalingstekens in een eigen vlak, want die
  kan van de agent komen en als een mededeling van Pleya klinken.
-->
<script lang="ts">
  import type { Operation } from '../api/operations';
  import { summaryParts } from './operations';
  import SafeText from './SafeText.svelte';

  interface Props {
    preview: Operation['preview'];
    expandable?: boolean;
  }

  let { preview, expandable = true }: Props = $props();
</script>

{#each summaryParts(preview) as part, index (index)}{#if part.name}<span class="name"
      >“<SafeText value={part.text} limit={120} {expandable} />”</span
    >{:else}<SafeText value={part.text} limit={600} multiline {expandable} />{/if}{/each}

<style>
  .name {
    padding: 1px 4px;
    border-radius: 5px;
    background: color-mix(in srgb, var(--ink) 10%, transparent);
    overflow-wrap: anywhere;
    -webkit-box-decoration-break: clone;
    box-decoration-break: clone;
  }
</style>
