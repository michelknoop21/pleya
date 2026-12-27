/**
 * De streamsessie per toestel in de spelerschil: teruggeven bij sluiten en
 * `pagehide`, vanzelf verder op dezelfde plek als de server de sleutel heeft
 * beëindigd, en een wissel van kwaliteit die bij een volle grens de lopende
 * film laat staan.
 */
import { fireEvent, render, screen, waitFor } from '@testing-library/svelte';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import type { Item } from '../api/types';
import { setLocale } from '../i18n';
import Player from './Player.svelte';
import { DEVICE_CAPS, apiError, deps, fakeApi, fakeHls, manualTimers, transcodePlan } from './playerFake';

const item: Item = {
  id: 'item-1', kind: 'movie', title: 'Dune: Part Two', year: 2024, added_at: '2026-01-01T00:00:00Z',
  versions: [{
    id: 'v-1', container: 'mp4', duration_ms: 9_963_000, file_count: 1,
    video_streams: [{ id: 'vs', index: 0, codec: 'hevc', width: 3840, height: 2160 }],
    audio_streams: [{ id: 'a1', index: 1, codec: 'aac', channels: 2, language: 'dut', is_default: true }],
    subtitle_streams: []
  }]
};

beforeEach(() => {
  setLocale('nl');
  vi.spyOn(HTMLMediaElement.prototype, 'play').mockImplementation(() => Promise.resolve());
  vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => undefined);
  vi.spyOn(HTMLMediaElement.prototype, 'load').mockImplementation(() => undefined);
});
afterEach(() => setLocale('en'));

function numbered(opts: Parameters<typeof fakeApi>[0] = {}) {
  let n = 0;
  return fakeApi({
    streamSession: async () => ({ stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' }),
    ...opts
  });
}

function mount(api: ReturnType<typeof fakeApi>, caps: Record<string, boolean> = {}) {
  const timers = manualTimers();
  const view = render(Player, {
    props: {
      item, version: item.versions![0], onclose: vi.fn(), onlogin: vi.fn(),
      deps: deps(api, { hls: fakeHls(), timers, server: { ...DEVICE_CAPS, ...caps } })
    }
  });
  return { view, timers };
}

describe('de sleutel van deze pagina', () => {
  it('gaat terug bij unmount', async () => {
    const api = numbered();
    const { view } = mount(api);
    await waitFor(() => expect(document.querySelector('video')?.getAttribute('src')).toBe('/pleya/v1/stream/v-1?ss=ss-1'));
    view.unmount();
    expect(api.ended).toEqual([{ id: 'ss-1', keepalive: false }]);
  });

  it('gaat terug met keepalive bij pagehide', async () => {
    const api = numbered();
    mount(api);
    await waitFor(() => expect(document.querySelector('video')?.getAttribute('src')).toBeTruthy());
    window.dispatchEvent(new Event('pagehide'));
    expect(api.ended).toEqual([{ id: 'ss-1', keepalive: true }]);
  });
});

describe('een sleutel die de server heeft beëindigd', () => {
  it('de speler gaat vanzelf verder op dezelfde plek, zonder melding (48)', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    mount(api);
    await screen.findByText('Direct afspelen · HEVC 4K');
    const video = document.querySelector('video')!;
    video.currentTime = 1200;
    await fireEvent.playing(video);
    await fireEvent.timeUpdate(video);

    alive = false;
    // jsdom speelt niets af: zonder dit staat het element altijd op pauze, en dan wacht het herstel.
    Object.defineProperty(video, 'paused', { value: false, configurable: true });
    Object.defineProperty(video, 'error', { value: { code: 2 }, configurable: true });
    await fireEvent.error(video);
    await waitFor(() => expect(video.getAttribute('src')).toBe('/pleya/v1/stream/v-1?ss=ss-2'));
    expect(screen.queryByRole('button', { name: 'Opnieuw proberen' })).toBeNull();
    // Dezelfde plek: de nieuwe bron springt na het laden terug naar minuut twintig.
    video.currentTime = 0;
    Object.defineProperty(video, 'duration', { value: 9963, configurable: true });
    await fireEvent.loadedMetadata(video);
    expect(video.currentTime).toBe(1200);
  });
});

describe('een sleutel die op pauze is beëindigd', () => {
  it('de film begint niet vanzelf: pas de knop van de kijker haalt een nieuwe sleutel', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    mount(api);
    await screen.findByText('Direct afspelen · HEVC 4K');
    const video = document.querySelector('video')!;
    // jsdom speelt niets af: het element staat op pauze, zoals een vergeten tabblad.
    expect(video.paused).toBe(true);
    const plays = vi.mocked(HTMLMediaElement.prototype.play).mock.calls.length;

    alive = false;
    Object.defineProperty(video, 'error', { value: { code: 4 }, configurable: true });
    await fireEvent.error(video);
    await new Promise((r) => setTimeout(r, 20));
    expect(video.getAttribute('src')).toBe('/pleya/v1/stream/v-1?ss=ss-1');
    expect(api.streamSession).toHaveBeenCalledTimes(1);
    expect(vi.mocked(HTMLMediaElement.prototype.play).mock.calls.length).toBe(plays);
    expect(screen.queryByRole('button', { name: 'Opnieuw proberen' })).toBeNull();

    // Een element in de foutstaat meldt zijn eigen `play` niet altijd; de knop vraagt de speler.
    await fireEvent.click(video);
    await waitFor(() => expect(video.getAttribute('src')).toBe('/pleya/v1/stream/v-1?ss=ss-2'));
  });
});

describe('een audiowissel zonder sleutel bij een volle grens', () => {
  it('laat de lopende film staan en toont alleen de mededeling', async () => {
    let alive = true;
    let n = 0;
    const api = fakeApi({
      plan: async () => transcodePlan(),
      streamBeat: () => (alive ? 200 : 401),
      streamSession: async () => {
        if (!alive) throw apiError('session.stream_session_limit', 429, { limit: 1, active: 1 });
        return { stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' };
      }
    });
    const timers = manualTimers();
    const two: Item = {
      ...item,
      versions: [{
        ...item.versions![0]!,
        audio_streams: [
          { id: 'a-en', index: 1, codec: 'eac3', channels: 6, language: 'eng', is_default: true },
          { id: 'a-nl', index: 2, codec: 'aac', channels: 2, language: 'nld', is_default: false }
        ]
      }]
    };
    render(Player, {
      props: {
        item: two, version: two.versions![0], onclose: vi.fn(), onlogin: vi.fn(),
        deps: deps(api, { hls: fakeHls(), timers, server: { ...DEVICE_CAPS, playback_audio_selection: true } })
      }
    });
    await screen.findByText('Omgezet');
    await fireEvent.play(document.querySelector('video')!);
    alive = false;
    timers.tick();
    await waitFor(() => expect(api.streamSession).toHaveBeenCalledTimes(2));

    await fireEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await fireEvent.click(screen.getByRole('menuitem', { name: /Audio/ }));
    const radios = screen.getAllByRole('menuitemradio');
    await fireEvent.click(radios.find((r) => r.getAttribute('aria-checked') === 'false')!);
    await screen.findByText(/kan 1 toestel tegelijk kijken/);
    expect(api.plan).toHaveBeenCalledTimes(1);
    expect(api.stops).toEqual([]);
    expect(screen.getByText('Omgezet')).toBeInTheDocument();
  });
});

describe('een wissel van kwaliteit zonder sleutel bij een volle grens', () => {
  it('laat de lopende film staan en toont alleen de mededeling', async () => {
    let alive = true;
    let n = 0;
    const api = fakeApi({
      plan: async () => transcodePlan(),
      streamBeat: () => (alive ? 200 : 401),
      streamSession: async () => {
        if (!alive) throw apiError('session.stream_session_limit', 429, { limit: 1, active: 1 });
        return { stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' };
      }
    });
    const { timers } = mount(api, { playback_quality: true });
    await screen.findByText('Omgezet');
    const video = document.querySelector('video')!;
    await fireEvent.play(video);

    // De server gaf de plaats aan een ander toestel: de hartslag krijgt 401 en een nieuwe sleutel 429.
    alive = false;
    timers.tick();
    await waitFor(() => expect(api.streamSession).toHaveBeenCalledTimes(2));
    expect(screen.getByText('Omgezet')).toBeInTheDocument();

    await fireEvent.click(screen.getByRole('button', { name: 'Instellingen' }));
    await fireEvent.click(screen.getByRole('menuitem', { name: /Kwaliteit/ }));
    await fireEvent.click(screen.getByRole('menuitemradio', { name: /^720p/ }));
    await screen.findByText(/kan 1 toestel tegelijk kijken/);
    // Geen nieuw plan, de omzetsessie loopt nog, en het menu staat nog op de oude keuze.
    expect(api.plan).toHaveBeenCalledTimes(1);
    expect(api.stops).toEqual([]);
    expect(screen.getByText('Omgezet')).toBeInTheDocument();
    expect(screen.getByRole('menuitemradio', { name: 'Origineel · 4K' })).toHaveAttribute('aria-checked', 'true');
  });
});
