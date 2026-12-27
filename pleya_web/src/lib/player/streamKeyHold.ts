/**
 * De streamsessie van deze speler op een server die toestellen telt
 * (`capabilities.stream_session_end`).
 *
 * Zo'n server telt per gebruiker de toestellen die kijken, en een toestel telt
 * mee zolang het een sleutel gebruikt. Daarom houdt de speler altijd één
 * sleutel vast, ook bij een omgezette film die zelf over het accesstoken loopt,
 * en gebruikt hij hem elke dertig seconden met een lichte aanvraag. Na zeven
 * minuten onafgebroken pauze stopt die hartslag; drie minuten later, tien
 * minuten na het begin van de pauze, mag een ander toestel de plaats nemen.
 *
 * De id staat alleen hier, in het geheugen van de pagina. Een gedupliceerd
 * tabblad vraagt daardoor zijn eigen sleutel, en deze speler geeft alleen
 * terug wat hij zelf opende. Het geheim zit in de HttpOnly-cookie en is voor
 * deze code onzichtbaar.
 */
import type { PlaybackApi } from './playbackApi';
import { realTimers, type Timers } from './transcodeHold';

export const KEY_BEAT_EVERY_MS = 30_000;
/** Zo lang loopt de hartslag door op pauze. */
export const PAUSE_BEAT_LIMIT_MS = 7 * 60_000;
/** Zo lang moet er gewoon afgespeeld zijn voor de speler zichzelf nog eens herstelt. */
export const REPAIR_AGAIN_AFTER_MS = 5 * 60_000;

type KeyApi = Pick<PlaybackApi, 'streamSession' | 'streamBeat' | 'endStreamSession'>;

export class StreamKeyHold {
  #api: KeyApi;
  #timers: Timers;
  #now: () => number;
  #onLost: () => void;
  #key: { id: string; versionId: string } | null = null;
  #handle: unknown = null;
  #pausedSince: number | null = null;
  #repaired = false;
  #playedSinceRepair = 0;
  #open = true;
  #opening: Promise<unknown> = Promise.resolve();

  constructor(api: KeyApi, onLost: () => void, timers: Timers = realTimers, now: () => number = () => Date.now()) {
    this.#api = api;
    this.#onLost = onLost;
    this.#timers = timers;
    this.#now = now;
  }

  get id(): string | null {
    return this.#key?.id ?? null;
  }

  get versionId(): string | null {
    return this.#key?.versionId ?? null;
  }

  /** De speler gaat (weer) open; een sleutel die daarna binnenkomt mag blijven. */
  reopen(): void {
    this.#open = true;
  }

  /**
   * De sleutel voor deze versie. Dezelfde versie houdt de sleutel die er al
   * is; een andere versie krijgt eerst een nieuwe en geeft dan de oude terug,
   * zodat het toestel tussendoor niet ophoudt met kijken.
   */
  ensure(versionId: string): Promise<string> {
    const step = this.#opening
      .catch(() => undefined)
      .then(async () => {
        if (this.#key?.versionId === versionId) return this.#key.id;
        const fresh = await this.#api.streamSession(versionId);
        const id = fresh.stream_session_id;
        if (!this.#open) {
          // De speler sloot terwijl de aanvraag liep: niemand gebruikt deze sleutel.
          void this.#api.endStreamSession(id, false);
          throw new Error('player closed');
        }
        const old = this.#key;
        this.#key = { id, versionId };
        if (old) void this.#api.endStreamSession(old.id, false);
        if (this.#handle === null) {
          this.#handle = this.#timers.setInterval(() => void this.beat(), KEY_BEAT_EVERY_MS);
        }
        return id;
      });
    this.#opening = step;
    return step;
  }

  /**
   * Volgt het element: een pauze begint te tellen, afspelen wist hem. Geeft
   * terug of de hartslag door deze pauze stil was gevallen.
   */
  setPaused(paused: boolean): boolean {
    if (paused) {
      if (this.#pausedSince === null) this.#pausedSince = this.#now();
      return false;
    }
    const silent = this.#pausedSince !== null && this.#now() - this.#pausedSince >= PAUSE_BEAT_LIMIT_MS;
    this.#pausedSince = null;
    return silent;
  }

  /**
   * Eén tik van de hartslag. Een `401` betekent dat de server de sleutel niet
   * meer kent. `tick` is onwaar voor een losse controle buiten het ritme om.
   */
  async beat(tick = true): Promise<void> {
    const key = this.#key;
    if (!key) return;
    if (this.#pausedSince !== null) {
      if (this.#now() - this.#pausedSince >= PAUSE_BEAT_LIMIT_MS) return;
    } else if (tick) {
      this.#playedSinceRepair += KEY_BEAT_EVERY_MS;
    }
    const status = await this.probe();
    if (status === 401 && this.#key === key) {
      this.drop();
      this.#onLost();
    }
  }

  /** Of de sleutel nog leeft: de status van een lichte aanvraag, of null zonder antwoord of sleutel. */
  async probe(): Promise<number | null> {
    const key = this.#key;
    if (!key) return null;
    try {
      return await this.#api.streamBeat(key.versionId, key.id);
    } catch {
      // Geen antwoord is geen oordeel: de volgende tik probeert het opnieuw.
      return null;
    }
  }

  /** Eén keer achter elkaar; na vijf minuten gewoon afspelen mag het opnieuw. */
  takeRepair(): boolean {
    if (this.#repaired && this.#playedSinceRepair < REPAIR_AGAIN_AFTER_MS) return false;
    this.#repaired = true;
    this.#playedSinceRepair = 0;
    return true;
  }

  #stopTimer(): void {
    if (this.#handle !== null) this.#timers.clearInterval(this.#handle);
    this.#handle = null;
  }

  /** De server kent de sleutel niet meer: vergeten, zonder iets terug te geven. */
  drop(): void {
    this.#stopTimer();
    this.#key = null;
  }

  /** Geeft de eigen sleutel terug. `keepalive` hoort bij `pagehide`. */
  release(keepalive: boolean, closing = false): void {
    if (closing) this.#open = false;
    const key = this.#key;
    this.drop();
    if (key) void this.#api.endStreamSession(key.id, keepalive);
  }
}
