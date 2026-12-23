import { describe, expect, it } from 'vitest';
import { render, screen } from '@testing-library/svelte';
import userEvent from '@testing-library/user-event';

import TopNav from './TopNav.svelte';
import MobileHeader from './MobileHeader.svelte';
import TabBar from './TabBar.svelte';
import { navItems } from './navItems';
import type { Capabilities } from '../api/types';

const caps: Capabilities = {
  external_id_lookup: false,
  applied_external_identity: false,
  related_items: false,
  person_items: false,
  metadata_match_status: false,
  metadata_search: false,
  metadata_overrides: false,
  library_maintenance: false,
  watch_state_tree: false,
  item_metadata_refresh: false,
  scan_schedule: false,
  artwork_choices: false,
  assistant_memory: false,
  browse: true,
  search: true,
  artwork: true,
  artwork_sizes: false,
  filters: false,
  watch_state: false,
  playback_plan: false,
  playback_quality: false,
  playback_audio_selection: false,
  playback_start_position: false,
  embedded_subtitles: false,
  playback_subtitles: false,
  history: false,
  favorites: false,
  ratings: false,
  track_preferences: false,
  personal_data: false,
  collections: false,
  playlists: false,
  item_activity: false,
  transcode: false,
  downloads: false,
  backups: false,
  live_tv: false,
  realtime: false,
  users: false,
  watch_state_ownership: false,
  watch_state_copy: false,
  stream_sessions: false,
  sessions: false,
  api_tokens: false,
  cookie_auth: false,
  cookie_upgrade: false,
  refresh_attempt: false,
  administration: false,
  media_delete: false,
  mcp: false
};
const items = navItems(caps, [
  { id: 'f', kind: 'movies' },
  { id: 's', kind: 'shows' }
]);

describe('de bovenbalk', () => {
  it('draagt een naam, het merk en één link per slot', () => {
    render(TopNav, { props: { items, activeId: 'home' } });
    expect(screen.getByRole('navigation', { name: 'Primary' })).toBeInTheDocument();
    // Het merk staat er ook in, vandaar één meer dan het aantal slots.
    expect(screen.getAllByRole('link')).toHaveLength(items.length + 1);
  });

  it('markeert het actieve slot met aria-current', () => {
    render(TopNav, { props: { items, activeId: 'films' } });
    expect(screen.getByRole('link', { current: 'page' })).toHaveAttribute('href', '/films');
  });

  it('toont zoeken als actie, alleen wanneer de server het aanbiedt', () => {
    const { unmount } = render(TopNav, { props: { items, activeId: 'home', showSearch: true } });
    expect(screen.getByRole('link', { name: 'Search' })).toHaveAttribute('href', '/search');
    unmount();

    render(TopNav, { props: { items, activeId: 'home', showSearch: false } });
    expect(screen.queryByRole('link', { name: 'Search' })).toBeNull();
  });

  it('is volledig met het toetsenbord te doorlopen', async () => {
    render(TopNav, { props: { items, activeId: 'home', showSearch: true } });
    const user = userEvent.setup();
    for (const link of screen.getAllByRole('link')) {
      await user.tab();
      expect(link).toHaveFocus();
    }
  });
});

describe('de Beheer-pil', () => {
  it('staat in de bovenbalk voor wie beheer mag, en wijst naar /admin', () => {
    render(TopNav, { props: { items, activeId: 'home', showAdmin: true } });
    const pill = screen.getByRole('link', { name: 'Admin' });
    expect(pill).toHaveAttribute('href', '/admin');
    expect(pill).not.toHaveAttribute('aria-current');
  });

  it('is in beheer het actieve onderdeel van de bovenbalk', () => {
    render(TopNav, { props: { items, activeId: null, showAdmin: true, adminActive: true } });
    expect(screen.getByRole('link', { current: 'page' })).toHaveAttribute('href', '/admin');
  });

  it('ontbreekt in de bovenbalk en de mobiele kop zonder beheerrecht', () => {
    const { unmount } = render(TopNav, { props: { items, activeId: 'home', showSearch: true } });
    expect(screen.queryByRole('link', { name: 'Admin' })).toBeNull();
    expect(document.querySelector('a[href^="/admin"]')).toBeNull();
    unmount();

    render(MobileHeader, { props: { showSearch: true } });
    expect(screen.queryByRole('link', { name: 'Admin' })).toBeNull();
    expect(document.querySelector('a[href^="/admin"]')).toBeNull();
  });

  it('staat in de mobiele kop voor wie beheer mag, niet in de terugkop van beheer zelf', () => {
    const { unmount } = render(MobileHeader, { props: { showSearch: true, showAdmin: true } });
    expect(screen.getByRole('link', { name: 'Admin' })).toHaveAttribute('href', '/admin');
    unmount();

    render(MobileHeader, { props: { showAdmin: true, back: { href: '/', title: 'Admin' } } });
    expect(screen.queryByRole('link', { name: 'Admin' })).toBeNull();
    expect(screen.getByRole('link', { name: 'Back' })).toHaveAttribute('href', '/');
  });
});

describe('de mobiele kop', () => {
  it('draagt het merk en, met zoeken, een zoekactie', () => {
    render(MobileHeader, { props: { showSearch: true } });
    expect(screen.getByRole('link', { name: 'Search' })).toHaveAttribute('href', '/search');
  });

  it('laat de zoekactie weg zonder zoeken', () => {
    render(MobileHeader, { props: { showSearch: false } });
    expect(screen.queryByRole('link', { name: 'Search' })).toBeNull();
  });
});

describe('de tabbalk', () => {
  it('draagt dezelfde slots als de bovenbalk', () => {
    render(TabBar, { props: { items, activeId: 'series' } });
    expect(screen.getAllByRole('link')).toHaveLength(items.length);
    expect(screen.getByRole('link', { current: 'page' })).toHaveAttribute('href', '/series');
  });

  it('toont een leesbaar label naast het icoon', () => {
    render(TabBar, { props: { items, activeId: 'home' } });
    for (const item of items) {
      expect(screen.getByText(item.label)).toBeInTheDocument();
    }
  });

  it('toont Boeken alleen met een boekenbibliotheek', () => {
    const without = navItems(caps, [{ id: 'f', kind: 'movies' }]);
    const withBooks = navItems(caps, [
      { id: 'f', kind: 'movies' },
      { id: 'b', kind: 'books' }
    ]);

    const first = render(TabBar, { props: { items: without, activeId: 'home' } });
    expect(screen.queryByText('Books')).toBeNull();
    first.unmount();

    render(TabBar, { props: { items: withBooks, activeId: 'home' } });
    expect(screen.getByText('Books')).toBeInTheDocument();
  });
});
