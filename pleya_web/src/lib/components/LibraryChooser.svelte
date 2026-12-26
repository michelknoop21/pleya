<!--
  De bibliotheken als tegels: het bibliotheekoverzicht, en de soortbrede
  catalogusingang zodra een soort meer dan één bibliotheek heeft. `query` gaat
  mee naar elke bibliotheek, zodat een filterlink zijn selectie houdt.
-->
<script lang="ts">
  import NavIcon from './NavIcon.svelte';
  import type { Library } from '../api/types';
  import { plural } from '../i18n';
  import { formatCount } from '../util/format';

  let { libraries, query = '' }: { libraries: Library[]; query?: string } = $props();
</script>

<ul class="list">
  {#each libraries as library (library.id)}
    <li>
      <a class="tile" href="/libraries/{encodeURIComponent(library.id)}{query}">
        <span class="tile__icon">
          <NavIcon name={library.kind === 'shows' ? 'show' : 'movie'} size={24} />
        </span>
        <span class="tile__text">
          <span class="t-title">{library.title}</span>
          <span class="tile__count">
            {plural('libraries.itemCount', library.item_count, {
              count: formatCount(library.item_count)
            })}
          </span>
        </span>
      </a>
    </li>
  {/each}
</ul>

<style>
  .list {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
    gap: var(--space);
  }

  /* Een tegel is een paneel dat je aanklikt: --panel met een haarlijn, de
     radius van een kaart. De hover hoort achter hover: hover, anders blijft hij
     op een telefoon na een tik hangen. */
  .tile {
    display: flex;
    align-items: center;
    gap: var(--space);
    min-height: 72px;
    padding: var(--space);
    background: var(--panel);
    border: 1px solid var(--hairline);
    border-radius: var(--radius-card);
    transition: background var(--dur-fast) var(--ease);
  }

  @media (hover: hover) {
    .tile:hover {
      background: var(--panel-2);
    }
  }

  .tile__icon {
    display: grid;
    place-items: center;
    width: 44px;
    height: 44px;
    border-radius: var(--radius-md);
    background: var(--fill);
    color: var(--ink);
    flex: 0 0 auto;
  }

  .tile__text {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }

  .tile__text > :first-child {
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .tile__count {
    font-size: 13px;
    color: var(--ink-3);
  }
</style>
