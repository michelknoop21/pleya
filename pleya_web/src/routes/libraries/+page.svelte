<script lang="ts">
  import { page } from '$app/state';
  import PageHeader from '#lib/components/PageHeader.svelte';
  import StateView from '#lib/components/StateView.svelte';
  import LibraryChooser from '#lib/components/LibraryChooser.svelte';
  import { session } from '#lib/stores/session.svelte.js';
  import { t } from '#lib/i18n/index.js';
  const kind = $derived(page.url.searchParams.get('kind'));
  const selectedKind = $derived(kind === 'movies' || kind === 'shows' ? kind : null);
  const libraries = $derived(selectedKind ? session.libraries.filter(library => library.kind === selectedKind) : session.libraries);
  const title = $derived(selectedKind === 'movies' ? t('nav.films') : selectedKind === 'shows' ? t('nav.series') : t('libraries.title'));
</script>

<svelte:head><title>{title} · {t('app.name')}</title></svelte:head>

<div class="page">
  <PageHeader {title} />
  {#if selectedKind && libraries.length > 0}<p class="selector-note">{t('catalog.chooseLibrary')}</p>{/if}

  {#if libraries.length === 0}
    <StateView title={t('libraries.emptyTitle')} message={t('libraries.emptyBody')} />
  {:else}
    <LibraryChooser {libraries} />
  {/if}
</div>

<style>
  /* web.css .page: de inzet van de pagina, 8 boven de kop. */
  .page {
    padding: 8px var(--inset) var(--space-2);
  }

  .selector-note { color: var(--ink-2); margin-bottom: var(--space); }
</style>
