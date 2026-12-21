<!--
  De complete catalogus van één bibliotheek (beeld 05): raster, filters, facetten
  en sortering uit het bestaande contract. De URL bezit de selectie, dus dezelfde
  catalogus werkt onder /libraries/{id} en onder de soortbrede ingang.
-->
<script lang="ts">
  import { untrack } from 'svelte';
  import { page } from '$app/state';
  import { goto } from '$app/navigation';

  import CatalogFilterBar from './CatalogFilterBar.svelte';
  import { parseCatalogFilters, writeCatalogFilters, catalogFilterCount, type CatalogFilters } from '../util/catalogFilters.js';
  import MediaGrid from './MediaGrid.svelte';
  import PageHeader from './PageHeader.svelte';
  import Select from './Select.svelte';
  import StateView from './StateView.svelte';
  import SkeletonPage from './SkeletonPage.svelte';
  import { session } from '../stores/session.svelte.js';
  import { describeError } from '../api/errors.js';
  import { SORT_OPTIONS, LEGACY_SORT_OPTIONS, isSortOption, type SortOption, type Facets } from '../api/types.js';
  import { emptyPager, loadNext, type PagerState } from '../util/paging.js';
  import { formatCount, formatDuration, itemProgress } from '../util/format.js';
  import type { Item } from '../api/types.js';
  import { plural, t } from '../i18n/index.js';

  interface Props {
    libraryId: string;
    /**
     * Kop in plaats van de bibliotheeknaam. De soortbrede ingang (/films/all,
     * /series/all) zet hier "Alle films" boven de ene bibliotheek van die soort.
     */
    heading?: string | undefined;
  }

  let { libraryId, heading }: Props = $props();
  const library = $derived(session.library(libraryId));
  const title = $derived(heading ?? library?.title ?? t('libraries.title'));

  const filterSupport = $derived(session.capabilities?.filters === true);
  const query = $derived.by(() => {
    const requestedSort = page.url.searchParams.get('sort') ?? 'title';
    try {
      const filters = parseCatalogFilters(page.url.searchParams);
      if (!isSortOption(requestedSort)) return { filters, sort: 'title' as SortOption, error: t('catalog.invalid') };
      const unsupported = (!filterSupport && (catalogFilterCount(filters) > 0 || !LEGACY_SORT_OPTIONS.includes(requestedSort)))
        || (filters.watch && session.capabilities?.watch_state !== true);
      return { filters, sort: requestedSort, error: unsupported ? t('catalog.unsupported') : null };
    } catch {
      return { filters: {} as CatalogFilters, sort: 'title' as SortOption, error: t('catalog.invalid') };
    }
  });
  const sort = $derived(query.sort);
  const queryKey = $derived(JSON.stringify([libraryId, query]));
  let facets = $state<Facets | null>(null);
  let facetsLoading = $state(false);
  let facetsError = $state<unknown>(null);
  let facetsRetry = $state(0);
  $effect(() => {
    const id = libraryId;
    const enabled = filterSupport;
    void facetsRetry;
    const controller = new AbortController();
    facets = null;
    facetsError = null;
    facetsLoading = enabled;
    if (enabled) void session.client.libraryFacets(id, controller.signal)
      .then(value => { if (!controller.signal.aborted) facets = value; })
      .catch(error => { if (!controller.signal.aborted) facetsError = error; })
      .finally(() => { if (!controller.signal.aborted) facetsLoading = false; });
    return () => controller.abort();
  });
  let pager = $state<PagerState>(emptyPager());
  let sentinel = $state<HTMLDivElement | null>(null);
  const sortLabels: Record<SortOption, string> = {
    title: t('libraries.sort.title'),
    '-title': t('libraries.sort.-title'),
    added_at: t('libraries.sort.added_at'),
    '-added_at': t('libraries.sort.-added_at'),
    year: t('libraries.sort.year'),
    '-year': t('libraries.sort.-year'),
    last_played_at: t('libraries.sort.last_played_at'),
    '-last_played_at': t('libraries.sort.-last_played_at'),
    duration: t('libraries.sort.duration'),
    '-duration': t('libraries.sort.-duration')
  };

  // Onder 900 staat `sub` op een eigen regel. Verschijnt het aantal pas als de
  // eerste pagina binnen is, dan springt het raster een regel omlaag; een
  // niet-afbrekende spatie houdt die regel vast zolang het aantal onbekend is.
  const RESERVED_LINE = '\u00A0';

  const sortOptions = $derived((filterSupport ? SORT_OPTIONS : LEGACY_SORT_OPTIONS).map((value) => ({ value, label: sortLabels[value] })));

  // Een schatting die groter is dan wat er staat is "ongeveer"; is de lijst
  // even groot of kleiner, dan telt het werkelijke aantal. Zo staat er nooit
  // "ongeveer 1 titel" boven een lijst met die ene titel.
  const countLabel = $derived.by(() => {
    const loaded = pager.items.length;
    const estimate = pager.totalEstimate;
    if (estimate === null && !pager.done) return undefined;
    if (loaded === 0) return undefined;
    // Met een filter erop: hoeveel er overblijven van de hele bibliotheek.
    const all = library?.item_count;
    const shown = Math.max(estimate ?? 0, loaded);
    if (catalogFilterCount(query.filters) > 0 && typeof all === 'number' && all >= shown) {
      return t('libraries.countOf', { count: formatCount(shown), total: formatCount(all) });
    }
    if (estimate !== null && estimate > loaded) {
      return plural('libraries.approximate', estimate, { count: formatCount(estimate) });
    }
    return plural('libraries.itemCount', loaded, { count: formatCount(loaded) });
  });

  // "21 van 128 getoond": alleen zolang er nog meer te laden valt en het totaal bekend is.
  const shownLabel = $derived(
    !pager.done && pager.totalEstimate !== null && pager.totalEstimate > pager.items.length
      ? t('libraries.shownOf', { shown: formatCount(pager.items.length), total: formatCount(pager.totalEstimate) })
      : null
  );

  // Een film zegt jaar en duur; wie halverwege is en al het andere houdt de gewone onderregel.
  function movieSubtitle(item: Item): string | undefined {
    if (item.kind !== 'movie' || itemProgress(item)) return undefined;
    return [item.year, formatDuration(item.duration_ms)].filter(Boolean).join(' · ') || undefined;
  }

  /**
   * Haalt de volgende pagina op.
   *
   * `untrack` staat er niet voor de netheid. Deze functie leest `pager` en
   * schrijft hem daarna, en ze wordt vanuit een `$effect` aangeroepen. Zonder
   * die grens wordt het lezen een afhankelijkheid van dat effect, waarna het
   * schrijven het effect opnieuw laat lopen, dat de lijst weer leegmaakt en
   * opnieuw begint. Wat je daarvan ziet is een raster dat leeg blijft terwijl
   * de server gewoon antwoordt.
   */
  async function fetchMore(signal: AbortSignal): Promise<void> {
    if (query.error) return;
    const currentKey = queryKey;
    const currentLibrary = libraryId;
    const currentQuery = query;
    const current = untrack(() => pager);

    if (current.loading || current.done) return;
    pager = { ...current, loading: true, error: null };
    const { next, restarted } = await loadNext(
      current,
      (cursor, sig) =>
        session.client.libraryItems(currentLibrary, { ...currentQuery.filters, cursor, sort: currentQuery.sort, limit: 100 }, sig),
      signal
    );
    if (signal.aborted || currentKey !== queryKey) return;
    pager = next;
    // Een cursor die bij een andere sortering hoorde is ongeldig geworden; de
    // lijst begint dan opnieuw en haalt meteen de eerste pagina op.
    if (restarted) await fetchMore(signal);
  }

  // Sorteren of van bibliotheek wisselen begint de lijst opnieuw: de cursor
  // hoort bij precies één sortering.
  $effect(() => {
    void queryKey;
    const controller = new AbortController();
    untrack(() => {
      pager = emptyPager();
      void fetchMore(controller.signal);
    });
    return () => controller.abort();
  });

  // Oneindig doorbladeren met een waarnemer onder de lijst; de knop eronder
  // blijft bestaan zodat het ook zonder waarnemer en met toetsenbord werkt.
  $effect(() => {
    if (!sentinel || typeof IntersectionObserver !== 'function') return;
    const controller = new AbortController();
    const observer = new IntersectionObserver(
      (entries) => {
        const state = untrack(() => pager);
        for (const entry of entries) {
          if (entry.isIntersecting && !state.loading && !state.done) {
            void fetchMore(controller.signal);
          }
        }
      },
      { rootMargin: '600px' }
    );
    observer.observe(sentinel);
    return () => {
      observer.disconnect();
      controller.abort();
    };
  });

  function changeSort(value: string): void {
    if (!isSortOption(value)) return;
    const url = new URL(page.url.href);
    url.searchParams.set('sort', value);
    url.searchParams.delete('cursor');
    void goto(url, { reset: false, state: page.state });
  }
  function applyFilters(filters: CatalogFilters): void {
    const url = writeCatalogFilters(page.url, filters);
    url.searchParams.delete('cursor');
    if (query.error) url.searchParams.delete('sort');
    void goto(url, { reset: false, state: page.state });
  }
</script>

<svelte:head><title>{title} · {t('app.name')}</title></svelte:head>



<div class="page">
  <PageHeader {title} sub={countLabel ?? RESERVED_LINE}>
    {#snippet actions()}
      <div class="page__sort">
        <Select
          label={t('libraries.sort')}
          hideLabel
          value={sort}
          options={sortOptions}
          onchange={changeSort}
        />
      </div>
    {/snippet}
  </PageHeader>

  {#if filterSupport && !query.error}
    <CatalogFilterBar filters={query.filters} {facets} loading={facetsLoading} watchState={session.capabilities?.watch_state === true} onapply={applyFilters} />
    {#if facetsError}
      <StateView compact kind="error" message={describeError(facetsError)} onRetry={() => facetsRetry++} />
    {/if}
  {/if}
  {#if query.error}
    <StateView kind="error" message={query.error}>
      {#snippet actions()}<button type="button" class="btn btn--sm" onclick={() => applyFilters({})}>{t('catalog.clear')}</button>{/snippet}
    </StateView>
  {:else if pager.error && pager.items.length === 0}
    <StateView
      kind="error"
      message={describeError(pager.error)}
      onRetry={() => {
        pager = emptyPager();
        void fetchMore(new AbortController().signal);
      }}
    />
  {:else if pager.items.length === 0 && pager.cursor === null && !pager.done}
    <!--
      Niet op `pager.loading`: loadNext geeft de ladende toestand pas terug als
      het antwoord er al is, dus tijdens de eerste aanvraag stond hier "niets
      hier". Leeg zonder cursor en nog niet klaar is de eerste aanvraag; leeg en
      klaar is echt leeg. Een eerste pagina met nul items en een next_cursor
      valt door naar de lijst, want alleen daar staat de waarnemer die verder
      bladert; anders bleef het skelet staan.
    -->
    <SkeletonPage variant="grid" />
  {:else if pager.items.length === 0 && pager.done}
    <!-- Beeld 13 zonder de beheerknoppen: scannen is S10. De uitweg is de bibliotheeklijst. -->
    <StateView
      title={t('states.emptyTitle')}
      message={catalogFilterCount(query.filters) ? t('catalog.noMatches') : t('libraries.gridEmptyBody', { library: library?.title ?? t('libraries.title') })}
    >
      {#snippet actions()}
        {#if catalogFilterCount(query.filters)}
          <button type="button" class="btn btn--sm" onclick={() => applyFilters({})}>{t('catalog.clear')}</button>
        {:else}
          <a class="btn btn--sm" href="/libraries">{t('libraries.allLibraries')}</a>
        {/if}
      {/snippet}
    </StateView>
  {:else}
    {#if pager.items.length > 0}
      <div>
        <MediaGrid items={pager.items} label={title} subtitle={movieSubtitle} />
      </div>
    {/if}

    <div bind:this={sentinel} class="page__more">
      {#if pager.loading}
        <p class="page__note" aria-live="polite">{t('libraries.loading')}</p>
      {:else if pager.error}
        <p class="page__note" role="alert">{describeError(pager.error)}</p>
        <button
          type="button"
          class="btn btn--secondary"
          onclick={() => void fetchMore(new AbortController().signal)}
        >
          {t('common.retry')}
        </button>
      {:else if !pager.done}
        {#if shownLabel}<p class="page__note">{shownLabel}</p>{/if}
        <button
          type="button"
          class="btn btn--secondary"
          onclick={() => void fetchMore(new AbortController().signal)}
        >
          {t('libraries.loadMore')}
        </button>
      {:else}
        <p class="page__note">{t('libraries.endOfList')}</p>
      {/if}
    </div>
  {/if}
</div>

<style>
  /* web.css .page: de inzet van de pagina, 8 boven de kop. */
  .page {
    position: relative;
    isolation: isolate;
    padding: var(--page-top) var(--inset) var(--space-2);
  }

  /* Onder 900 vult de actie de regel (PageHeader); erboven houdt hij een
     vaste breedte naast de titel. */
  .page__sort {
    width: 100%;
  }

  /* De sortering is een pil, zoals de filters eronder. */
  .page__sort :global(select) {
    border-radius: var(--radius-pill);
  }

  @media (min-width: 900px) {
    .page__sort {
      width: 240px;
    }
  }

  .page__note {
    font-size: 13px;
    color: var(--ink-3);
  }

  .page__more {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: var(--space-half);
    padding: var(--space-2) 0;
    min-height: 64px;
  }
</style>
