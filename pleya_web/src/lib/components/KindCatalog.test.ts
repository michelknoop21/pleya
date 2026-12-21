import { render, screen, waitFor } from '@testing-library/svelte';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { Library } from '../api/types';
const h = vi.hoisted(() => ({ items: vi.fn(), facets: vi.fn(), filters: true, libraries: [] as Library[], url: new URL('http://client.test/films/all') }));
vi.mock('$app/state', () => ({ page: { params: {}, get url() { return h.url; }, state: {} } }));
vi.mock('$app/navigation', () => ({ goto: vi.fn() }));
vi.mock('../stores/session.svelte.js', () => ({ session: {
  get libraries() { return h.libraries; },
  library: (id: string) => h.libraries.find(library => library.id === id),
  get capabilities() { return { browse: true, filters: h.filters, watch_state: true }; },
  client: { libraryItems: h.items, libraryFacets: h.facets }
} }));
import KindCatalog from './KindCatalog.svelte';
const film: Library = { id: 'film', title: 'Movies', kind: 'movies', item_count: 461 };
const kids: Library = { id: 'kids', title: 'Kids', kind: 'movies', item_count: 5 };
const tv: Library = { id: 'tv', title: 'TV', kind: 'shows', item_count: 97 };
beforeEach(() => {
  vi.stubGlobal('matchMedia', () => ({ matches: true }));
  h.filters = true; h.libraries = [film, tv]; h.url = new URL('http://client.test/films/all');
  h.items.mockReset(); h.facets.mockReset();
  h.items.mockResolvedValue({ items: [{ id: 'm', kind: 'movie', title: 'Fixture film', year: 2024, added_at: '2026-10-29T12:00:00Z' }], next_cursor: null });
  h.facets.mockResolvedValue({ genres: [], years: [], resolutions: [], audio_languages: [], content_ratings: [], watch: { unwatched: 0, in_progress: 0, watched: 0 } });
});
describe('kind-wide catalog entry', () => {
  it('is the complete catalog of the kind when one library carries it, filters from the URL included', async () => {
    h.url = new URL('http://client.test/films/all?genre=Drama&sort=-added_at');
    render(KindCatalog, { props: { kind: 'movies' } });
    expect(await screen.findByRole('heading', { name: 'All films', level: 1 })).toBeInTheDocument();
    await waitFor(() => expect(h.items).toHaveBeenCalledWith('film', expect.objectContaining({ genre: ['Drama'], sort: '-added_at' }), expect.any(AbortSignal)));
    expect(h.facets).toHaveBeenCalledWith('film', expect.any(AbortSignal));
    expect(await screen.findByText('Fixture film')).toBeInTheDocument();
    expect(h.items.mock.calls.every(([id]) => id === 'film')).toBe(true);
  });
  it('serves series through the same entry', async () => {
    h.url = new URL('http://client.test/series/all');
    render(KindCatalog, { props: { kind: 'shows' } });
    expect(await screen.findByRole('heading', { name: 'All series', level: 1 })).toBeInTheDocument();
    await waitFor(() => expect(h.items).toHaveBeenCalledWith('tv', expect.anything(), expect.any(AbortSignal)));
  });
  it('keeps every library of the kind reachable with the same selection, and claims no merged list', async () => {
    h.libraries = [film, kids, tv];
    h.url = new URL('http://client.test/films/all?genre=Drama&sort=-added_at');
    render(KindCatalog, { props: { kind: 'movies' } });
    expect(screen.getByRole('heading', { name: 'All films', level: 1 })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Movies/ })).toHaveAttribute('href', '/libraries/film?genre=Drama&sort=-added_at');
    expect(screen.getByRole('link', { name: /Kids/ })).toHaveAttribute('href', '/libraries/kids?genre=Drama&sort=-added_at');
    expect(screen.queryByRole('link', { name: /TV/ })).toBeNull();
    expect(h.items).not.toHaveBeenCalled(); expect(h.facets).not.toHaveBeenCalled();
  });
  it('sends an older server only the legacy catalog request', async () => {
    h.filters = false;
    render(KindCatalog, { props: { kind: 'movies' } });
    await waitFor(() => expect(h.items).toHaveBeenCalled());
    expect(h.facets).not.toHaveBeenCalled();
    expect(h.items.mock.calls.every(([, query]) => !query.genre && !query.watch && !query.resolution && !query.year)).toBe(true);
    expect(screen.getByRole('combobox', { name: 'Sort' }).querySelectorAll('option')).toHaveLength(6);
  });
  it('has an escape when the kind has no library', () => {
    h.libraries = [tv];
    render(KindCatalog, { props: { kind: 'movies' } });
    expect(screen.getByRole('link', { name: 'Go to My Pleya' })).toHaveAttribute('href', '/server');
    expect(h.items).not.toHaveBeenCalled();
  });
});
