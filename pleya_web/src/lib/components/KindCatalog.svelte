<!--
  De soortbrede catalogusingang (deel D, beeld 05: /films/all en /series/all).

  Het contract kent de catalogus per bibliotheek (`/libraries/{id}/items` en
  `/facets`), niet per soort. Met één bibliotheek van de soort is die
  bibliotheek de hele soort, en staat de complete catalogus hier. Met meer dan
  één is er geen gezamenlijke sortering, cursor of telling: dan staan de
  bibliotheken hier naast elkaar, elk met dezelfde filterselectie, en doet deze
  pagina zelf geen catalogusaanvraag. Een samengevoegd raster zou een volgorde
  beloven die de server niet levert.
-->
<script lang="ts">
  import { page } from '$app/state';
  import LibraryCatalog from './LibraryCatalog.svelte';
  import LibraryChooser from './LibraryChooser.svelte';
  import PageHeader from './PageHeader.svelte';
  import StateView from './StateView.svelte';
  import { t } from '../i18n';
  import { session } from '../stores/session.svelte.js';

  let { kind }: { kind: 'movies' | 'shows' } = $props();
  const libraries = $derived(session.libraries.filter(library => library.kind === kind));
  const title = $derived(kind === 'movies' ? t('catalog.allFilms') : t('catalog.allSeries'));
</script>

<svelte:head><title>{title} · {t('app.name')}</title></svelte:head>

{#if libraries.length === 1}
  <LibraryCatalog libraryId={libraries[0]!.id} heading={title} />
{:else}
  <div class="page">
    <PageHeader {title} />
    {#if libraries.length === 0}
      <StateView title={t('home.emptyTitle')} message={t('home.emptyBody')}>
        {#snippet actions()}<a class="btn btn--sm" href="/server">{t('home.emptyAction')}</a>{/snippet}
      </StateView>
    {:else}
      <p class="note">{t('catalog.chooseLibrary')}</p>
      <LibraryChooser {libraries} query={page.url.search} />
    {/if}
  </div>
{/if}

<style>
  .page { padding: var(--page-top) var(--inset) var(--space-2); }
  .note { color: var(--ink-2); margin-bottom: var(--space); }
</style>
