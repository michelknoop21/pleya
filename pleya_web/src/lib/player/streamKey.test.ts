/**
 * De streamsessie per toestel in de speler, tegen nepdubbels: een eigen
 * sleutel in het paginageheugen, de hartslag die op pauze stopt, teruggeven,
 * zelfherstel één keer, de sleutel bij een omgezette film en de melding bij
 * de grens. De nummers verwijzen naar de controles in
 * `docs/pleya-server-streamsessie-venstervoorstel.md`, hoofdstuk 14.
 */
import { describe, expect, it } from 'vitest';

import { setLocale } from '../i18n';
import {
  DEVICE_CAPS,
  SERVER_CAPS,
  apiError,
  deps,
  fakeApi,
  fakeMedia,
  manualTimers,
  plan,
  transcodePlan,
  type FakeApi
} from './playerFake';
import { PlayerSession, type PlayerDeps } from './playerSession.svelte';
import { KEY_BEAT_EVERY_MS, PAUSE_BEAT_LIMIT_MS, REPAIR_AGAIN_AFTER_MS } from './streamKeyHold';
import { STREAM_SESSION_KEY, StreamSessionCache } from './streamSessionCache';

setLocale('en');

const target = { itemId: 'item-1', versionId: 'v-1' };
const asMedia = (m: unknown) => m as HTMLMediaElement;
const settle = () => new Promise((r) => setTimeout(r, 0));
const limit = (n = 1) => apiError('session.stream_session_limit', 429, { limit: n, active: n });

/** Sleutels met een oplopend nummer, zoals een server ze uitgeeft. */
function numbered(opts: Parameters<typeof fakeApi>[0] = {}) {
  let n = 0;
  return fakeApi({
    streamSession: async () => ({ stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' }),
    ...opts
  });
}

function rig(api: FakeApi, over: Partial<PlayerDeps> = {}) {
  const clock = { now: 1_000_000 };
  const timers = manualTimers();
  const session = new PlayerSession(deps(api, { server: DEVICE_CAPS, timers, now: () => clock.now, ...over }));
  const media = fakeMedia();
  /** Eén tik van dertig seconden. */
  const beat = async (times = 1) => {
    for (let i = 0; i < times; i++) {
      clock.now += KEY_BEAT_EVERY_MS;
      timers.tick();
      await settle();
    }
  };
  const play = async () => {
    media.paused = false;
    media.emit('play');
    await settle();
  };
  const pause = () => {
    media.paused = true;
    media.emit('pause');
  };
  return { session, media, clock, timers, beat, play, pause };
}

describe('een eigen sleutel in het paginageheugen', () => {
  it('schrijft de id niet naar de opslag van het tabblad (46)', async () => {
    const stored = new Map<string, string>();
    const storage = { getItem: (k: string) => stored.get(k) ?? null, setItem: (k: string, v: string) => void stored.set(k, v) };
    const api = numbered();
    const r = rig(api, { streamSessions: new StreamSessionCache(() => Date.now(), storage) });
    await r.session.start(asMedia(r.media), target);
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-1');
    expect(stored.has(STREAM_SESSION_KEY)).toBe(false);
  });

  it('zonder de vlag blijft de gedeelde id in de opslag, zonder hartslag en zonder teruggeven (negatieve controle)', async () => {
    const stored = new Map<string, string>();
    const storage = { getItem: (k: string) => stored.get(k) ?? null, setItem: (k: string, v: string) => void stored.set(k, v) };
    const api = numbered();
    const r = rig(api, { server: SERVER_CAPS, streamSessions: new StreamSessionCache(() => Date.parse('2026-12-27T00:00:00Z'), storage) });
    await r.session.start(asMedia(r.media), target);
    await r.play();
    await r.beat(3);
    r.session.dispose();
    expect(stored.has(STREAM_SESSION_KEY)).toBe(true);
    expect(api.beats).toEqual([]);
    expect(api.ended).toEqual([]);
  });

  it('twee spelers hebben elk een sleutel, en sluiten geeft alleen de eigen terug (45, 46)', async () => {
    const api = numbered();
    const a = rig(api);
    const b = rig(api);
    await a.session.start(asMedia(a.media), target);
    await b.session.start(asMedia(b.media), target);
    expect(a.session.heldStreamSession).toBe('ss-1');
    expect(b.session.heldStreamSession).toBe('ss-2');

    a.session.dispose();
    expect(api.ended).toEqual([{ id: 'ss-1', keepalive: false }]);
    // De andere speler houdt zijn sleutel en gebruikt hem verder, ook na een zoekactie.
    b.media.currentTime = 300;
    await b.play();
    await b.beat();
    expect(b.session.heldStreamSession).toBe('ss-2');
    expect(api.beats).toEqual(['v-1 ss-2']);
    expect(b.session.phase).toBe('ready');
  });

  it('geeft bij het verdwijnen van de pagina terug met keepalive', async () => {
    const api = numbered();
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    r.session.dispose(true);
    expect(api.ended).toEqual([{ id: 'ss-1', keepalive: true }]);
  });

  it('houdt de sleutel bij een nieuwe start op dezelfde versie', async () => {
    const api = numbered();
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.session.start(asMedia(r.media), { ...target, startAt: 60 });
    expect(api.calls.filter((c) => c.startsWith('stream-session'))).toHaveLength(1);
    expect(api.ended).toEqual([]);
  });

  it('opent bij een andere versie eerst de nieuwe sleutel en geeft dan de oude terug', async () => {
    const api = numbered({ plan: async (body) => plan({ version_id: body.version_id ?? 'v-1', stream_url: `/pleya/v1/stream/${body.version_id}` }) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.session.start(asMedia(r.media), { itemId: 'item-1', versionId: 'v-2' });
    expect(r.media.src).toBe('/pleya/v1/stream/v-2?ss=ss-2');
    const order = api.calls.filter((c) => c.includes('stream-session'));
    expect(order).toEqual(['stream-session v-1', 'stream-session v-2', 'end-stream-session ss-1']);
  });

  it('geeft een sleutel terug die binnenkomt nadat de speler al gesloten is', async () => {
    let release: (v: { stream_session_id: string; expires_at: string }) => void = () => undefined;
    const api = fakeApi({ streamSession: () => new Promise((r) => (release = r)) });
    const r = rig(api);
    const starting = r.session.start(asMedia(r.media), target);
    await settle();
    r.session.dispose();
    release({ stream_session_id: 'ss-late', expires_at: '2027-01-01T00:00:00Z' });
    await starting;
    expect(api.ended).toEqual([{ id: 'ss-late', keepalive: false }]);
    expect(r.session.heldStreamSession).toBeNull();
  });
});

describe('de hartslag op de sleutel', () => {
  it('loopt elke dertig seconden zolang de speler open is (49)', async () => {
    const api = numbered();
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    await r.beat(4);
    expect(api.beats).toEqual(Array(4).fill('v-1 ss-1'));
    r.session.dispose();
    await r.beat(2);
    expect(api.beats).toHaveLength(4);
    expect(r.timers.active).toBe(0);
  });

  it('stopt na zeven minuten onafgebroken pauze en begint weer bij hervatten (49)', async () => {
    const api = numbered();
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    r.pause();
    const ticks = PAUSE_BEAT_LIMIT_MS / KEY_BEAT_EVERY_MS;
    await r.beat(ticks - 1);
    expect(api.beats).toHaveLength(ticks - 1);
    // Zeven minuten en later: de sleutel blijft, de hartslag zwijgt.
    await r.beat(6);
    expect(api.beats).toHaveLength(ticks - 1);
    expect(r.session.heldStreamSession).toBe('ss-1');
    expect(api.ended).toEqual([]);

    // Hervatten kijkt meteen of de sleutel er nog is, en daarna loopt het ritme weer.
    await r.play();
    expect(api.beats).toHaveLength(ticks);
    await r.beat(2);
    expect(api.beats).toHaveLength(ticks + 2);
  });

  it('een korte pauze onderbreekt de telling: de zeven minuten zijn onafgebroken', async () => {
    const api = numbered();
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    r.pause();
    await r.beat(10);
    await r.play();
    r.pause();
    await r.beat(10);
    expect(api.beats).toHaveLength(20);
  });

  it('een hapering van het netwerk is geen verlies van de sleutel', async () => {
    const api = numbered({ streamBeat: () => Promise.reject(new TypeError('offline')) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    await r.beat(3);
    expect(r.session.phase).toBe('ready');
    expect(r.session.heldStreamSession).toBe('ss-1');
  });
});

describe('zelfherstel', () => {
  it('een bron die halverwege weigert: één nieuwe sleutel vanzelf, daarna de melding met de knop (48)', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => {
      repairs += 1;
      void r.session.start(asMedia(r.media), { ...target, startAt: 250 });
    };
    await r.session.start(asMedia(r.media), target);
    await r.play();

    alive = false;
    r.session.mediaFailed({ code: 2 });
    await settle();
    await settle();
    expect(repairs).toBe(1);
    expect(r.session.phase).toBe('ready');
    expect(r.session.problem).toBeNull();
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-2');
    // De dode sleutel wordt niet teruggegeven: de server kent hem niet meer.
    expect(api.ended).toEqual([]);

    // Nog eens binnen vijf minuten: geen tweede herstel, wel de melding met "opnieuw".
    r.session.mediaFailed({ code: 2 });
    await settle();
    expect(repairs).toBe(1);
    expect(r.session.phase).toBe('error');
    expect(r.session.problem).toMatchObject({ code: 'client.session_ended', wayOut: 'retry' });
  });

  it('na vijf minuten gewoon afspelen mag het herstel opnieuw', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => {
      repairs += 1;
      alive = true;
      void r.session.start(asMedia(r.media), target);
    };
    await r.session.start(asMedia(r.media), target);
    await r.play();
    alive = false;
    await r.beat();
    await settle();
    expect(repairs).toBe(1);

    await r.play();
    await r.beat(REPAIR_AGAIN_AFTER_MS / KEY_BEAT_EVERY_MS);
    alive = false;
    await r.beat();
    await settle();
    expect(repairs).toBe(2);
    expect(r.session.phase).toBe('ready');
  });

  it('een bron die weigert terwijl de sleutel nog leeft is de fout van het element (negatieve controle)', async () => {
    const api = numbered();
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => (repairs += 1);
    await r.session.start(asMedia(r.media), target);
    r.session.mediaFailed({ code: 3 });
    await settle();
    expect(repairs).toBe(0);
    expect(r.session.problem?.code).toBe('client.media_decode');
    // Een speler in de foutstaat houdt geen plaats bezet.
    expect(api.ended).toEqual([{ id: 'ss-1', keepalive: false }]);
  });

  it('een bestand dat weg is (404) is geen verloren sleutel: geen herstel, bij bron en bij hartslag', async () => {
    const api = numbered({ streamBeat: () => 404 });
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => (repairs += 1);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    await r.beat();
    expect(repairs).toBe(0);
    expect(r.session.phase).toBe('ready');
    r.session.mediaFailed({ code: 2 });
    await settle();
    expect(repairs).toBe(0);
    expect(r.session.problem?.code).toBe('client.media_network');
  });

  it('starten met een id die niet meer werkt herstelt ook vanzelf (48)', async () => {
    const api = numbered();
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => {
      repairs += 1;
      void r.session.start(asMedia(r.media), target);
    };
    await r.session.start(asMedia(r.media), target);
    // De server beëindigde de sleutel van deze rustende speler; een nieuwe start gebruikt hem nog.
    (api.streamBeat as unknown as { mockImplementation(f: () => Promise<number>): void }).mockImplementation(async () => 401);
    await r.session.start(asMedia(r.media), { ...target, startAt: 30 });
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-1');
    r.session.mediaFailed({ code: 4 });
    await settle();
    await settle();
    expect(repairs).toBe(1);
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-2');
  });

  it('op pauze wacht het herstel tot de gebruiker hervat', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => (repairs += 1);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    r.pause();
    alive = false;
    await r.beat();
    expect(repairs).toBe(0);
    expect(r.session.phase).toBe('ready');
    await r.play();
    expect(repairs).toBe(1);
  });

  it('een bronfout op pauze wacht ook tot de gebruiker hervat, en start niets vanzelf', async () => {
    let alive = true;
    const api = numbered({ streamBeat: () => (alive ? 200 : 401) });
    const r = rig(api);
    let repairs = 0;
    r.session.onRepair = () => {
      repairs += 1;
      void r.session.start(asMedia(r.media), target);
    };
    await r.session.start(asMedia(r.media), target);
    await r.play();
    r.pause();
    const plays = r.media.play.mock.calls.length;

    // De plaats is weg en de browser haalt op pauze de bron opnieuw op: een fout op het element.
    alive = false;
    r.session.mediaFailed({ code: 2 });
    await settle();
    await settle();
    expect(repairs).toBe(0);
    expect(r.media.play.mock.calls.length).toBe(plays);
    expect(api.calls.filter((c) => c.startsWith('stream-session'))).toHaveLength(1);
    expect(r.session.phase).toBe('ready');
    expect(r.session.problem).toBeNull();

    // De knop vraagt de speler eerst: die herstelt, en het element hoeft niet zelf te starten.
    expect(r.session.resume()).toBe(true);
    await settle();
    expect(repairs).toBe(1);
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-2');
    expect(r.session.resume()).toBe(false);
  });

  it('een sleutel die pas na een fout binnenkomt gaat terug', async () => {
    let alive = true;
    let lost = false;
    let release: (v: { stream_session_id: string; expires_at: string }) => void = () => undefined;
    let n = 0;
    const api = fakeApi({
      plan: async () => transcodePlan(),
      heartbeat: () => (lost ? Promise.reject(apiError('playback.session_not_found', 404)) : Promise.resolve(true as const)),
      streamBeat: () => (alive ? 200 : 401),
      streamSession: () =>
        alive
          ? Promise.resolve({ stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' })
          : new Promise((r) => (release = r))
    });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    alive = false;
    await r.beat();
    expect(api.streamSession).toHaveBeenCalledTimes(2);
    // De nieuwe sleutel is onderweg; intussen meldt de server dat de omzetsessie weg is.
    lost = true;
    await r.beat();
    expect(r.session.phase).toBe('error');
    const beats = api.beats.length;
    release({ stream_session_id: 'ss-late', expires_at: '2027-01-01T00:00:00Z' });
    await settle();
    await settle();
    expect(r.session.heldStreamSession).toBeNull();
    expect(api.ended).toEqual([{ id: 'ss-late', keepalive: false }]);
    await r.beat(2);
    expect(api.beats).toHaveLength(beats);
  });

  it('de grens bij het herstel geeft de melding met de grens', async () => {
    let alive = true;
    let refuse = false;
    let n = 0;
    const api = fakeApi({
      streamBeat: () => (alive ? 200 : 401),
      streamSession: async () => {
        if (refuse) throw limit(2);
        return { stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' };
      }
    });
    const r = rig(api);
    r.session.onRepair = () => void r.session.start(asMedia(r.media), target);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    alive = false;
    refuse = true;
    await r.beat();
    await settle();
    expect(r.session.phase).toBe('error');
    expect(r.session.problem?.message).toContain('2 devices');
  });
});

describe('de grens bij het starten', () => {
  it('start niet, noemt de grens en geen wachttijd (44, 50)', async () => {
    const api = fakeApi({ streamSession: () => Promise.reject(limit(1)) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    expect(r.session.phase).toBe('error');
    expect(r.media.srcHistory).toEqual([]);
    expect(r.session.problem).toMatchObject({ code: 'session.stream_session_limit', wayOut: 'retry' });
    expect(r.session.problem?.message).toBe(
      'This server lets 1 device watch at once with this account, and that number is reached. Stop or close the player on another device and try again.'
    );
    expect(r.session.problem?.message).not.toMatch(/minute|second|wait/i);
    setLocale('nl');
    await r.session.start(asMedia(r.media), target);
    expect(r.session.problem?.message).toContain('kan 1 toestel tegelijk kijken');
    setLocale('en');
  });

  it('zonder de vlag houdt de melding de oude tekst (50, negatieve controle)', async () => {
    const api = fakeApi({ streamSession: () => Promise.reject(limit(1)) });
    const r = rig(api, { server: SERVER_CAPS });
    await r.session.start(asMedia(r.media), target);
    expect(r.session.problem?.message).toContain('eight devices or tabs');
  });

  it('stopt de omzetsessie die het plan al opende (58)', async () => {
    const api = fakeApi({ plan: async () => transcodePlan(), streamSession: () => Promise.reject(limit(1)) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    expect(r.session.phase).toBe('error');
    expect(r.session.problem?.code).toBe('session.stream_session_limit');
    expect(api.stops).toEqual([{ id: 'sess-1', keepalive: false }]);
    expect(r.session.heldSession).toBeNull();
  });
});

describe('een omgezette film', () => {
  it('houdt een sleutel in gebruik terwijl de film over het accesstoken loopt (51)', async () => {
    const api = numbered({ plan: async () => transcodePlan() });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    expect(r.session.delivery?.kind).toBe('hls');
    expect(r.session.heldStreamSession).toBe('ss-1');
    // De sleutel staat niet in de URL van de film: die draagt geen enkel credential.
    expect(r.media.src).toBe('');
    await r.beat(2);
    expect(api.beats).toEqual(['v-1 ss-1', 'v-1 ss-1']);
  });

  it('zonder de vlag opent een omgezette film geen sleutel (51, negatieve controle)', async () => {
    const api = numbered({ plan: async () => transcodePlan() });
    const r = rig(api, { server: SERVER_CAPS });
    await r.session.start(asMedia(r.media), target);
    expect(api.calls.some((c) => c.startsWith('stream-session'))).toBe(false);
  });

  it('wisselt naar de originele kwaliteit op de sleutel die er al is (52)', async () => {
    let direct = false;
    const api = numbered({ plan: async () => (direct ? plan() : transcodePlan()) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    direct = true;
    // Een ander toestel wil intussen kijken: een nieuwe sleutel zou nu geweigerd worden.
    (api.streamSession as unknown as { mockImplementation(f: () => Promise<never>): void }).mockImplementation(() => Promise.reject(limit(1)));
    expect(await r.session.readyToSwitch()).toBe(true);
    await r.session.start(asMedia(r.media), target);
    expect(r.session.phase).toBe('ready');
    expect(r.media.src).toBe('/pleya/v1/stream/v-1?ss=ss-1');
  });

  it('alleen de hartslag krijgt 401: één keer een nieuwe sleutel, en de film loopt door (59)', async () => {
    let alive = true;
    const api = numbered({ plan: async () => transcodePlan(), streamBeat: (_v, id) => (alive || id !== 'ss-1' ? 200 : 401) });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    alive = false;
    await r.beat();
    await settle();
    expect(r.session.phase).toBe('ready');
    expect(r.session.problem).toBeNull();
    expect(r.session.heldStreamSession).toBe('ss-2');
    expect(r.session.heldSession).toBe('sess-1');
    await r.beat();
    expect(api.beats.at(-1)).toBe('v-1 ss-2');
  });

  it('bij 429 op die nieuwe sleutel loopt de film door, zonder melding en zonder hartslag (59)', async () => {
    let alive = true;
    let n = 0;
    const api = fakeApi({
      plan: async () => transcodePlan(),
      streamBeat: () => (alive ? 200 : 401),
      streamSession: async () => {
        if (!alive) throw limit(1);
        return { stream_session_id: `ss-${++n}`, expires_at: '2027-01-01T00:00:00Z' };
      }
    });
    const r = rig(api);
    await r.session.start(asMedia(r.media), target);
    await r.play();
    alive = false;
    await r.beat();
    await settle();
    expect(r.session.phase).toBe('ready');
    expect(r.session.problem).toBeNull();
    expect(r.session.notice).toBeNull();
    expect(r.session.heldStreamSession).toBeNull();
    expect(r.session.heldSession).toBe('sess-1');
    expect(api.stops).toEqual([]);
    const before = api.beats.length;
    await r.beat(4);
    expect(api.beats).toHaveLength(before);
    // De hartslag van de omzetsessie zelf loopt gewoon door.
    expect(api.heartbeats.length).toBeGreaterThan(0);

    // Een wissel van kwaliteit zonder sleutel bij een volle grens: de film blijft, alleen een mededeling.
    expect(await r.session.readyToSwitch()).toBe(false);
    expect(r.session.phase).toBe('ready');
    expect(r.session.notice).toContain('1 device');
    expect(api.stops).toEqual([]);
    expect(r.session.heldSession).toBe('sess-1');

    // Is er weer plaats, dan krijgt de wissel zijn sleutel en gaat hij door.
    alive = true;
    expect(await r.session.readyToSwitch()).toBe(true);
    expect(r.session.heldStreamSession).toBe('ss-2');
  });
});
