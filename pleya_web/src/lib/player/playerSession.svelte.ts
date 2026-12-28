/**
 * Eén afspeelpoging, van capability-probe tot opruimen.
 *
 * De volgorde volgt de app (`getPlaybackInitialization` in
 * `lib/services/pleya_server_client/parts/playback.dart`): plan vragen met wat
 * dit toestel kan, de weg uit het plan nemen, en een omzetsessie levend houden
 * tot er gestopt wordt. Het verschil met de app zit in het credential: een
 * `<video src>` kan geen header zetten, dus direct play loopt over een
 * browser-streamsessie, en HLS over hls.js met de bearer in de header.
 *
 * Elke start krijgt een volgnummer. Een antwoord dat binnenkomt nadat de
 * speler al gesloten of opnieuw gestart is, wordt weggegooid, en een
 * omzetsessie die daarbij hoort meteen gestopt: anders blijft hij op de server
 * staan tot de time-out van een minuut.
 *
 * Kijkstatus volgt de werkelijke media-events in Player via WatchProgress.
 * De audiokeuze gaat als `audio_stream_id` mee en een kwaliteitslimiet als `quality`.
 *
 * Startpositie (DEC-213, startpositie in het afspeelplan): met
 * `playback_start_position` vraagt een start op een later punt het plan vanaf
 * dat punt, en begint een omzetting daar in plaats van op nul. Het antwoord
 * meldt het eerste tijdstempel van de stream; de segmenten dragen filmtijd.
 * hls.js verschuift de stream naar nul, dus dat getal is `offset`, en de
 * positie in de film is overal `offset + currentTime`. Alleen onder hls.js: wat
 * de eigen HLS-speler van Safari met de tijden van zo'n stream doet is niet
 * gemeten, dus die houdt het oude gedrag.
 *
 * Streamsessie per toestel (`capabilities.stream_session_end`): de server telt
 * dan toestellen die kijken. De speler houdt bij elke leveringswijze één eigen
 * sleutel vast (`StreamKeyHold`), geeft hem terug bij sluiten, en herstelt
 * zichzelf één keer als de server de sleutel intussen heeft beëindigd. Bij
 * `429` start hij niet; een omzetsessie die het plan al opende stopt dan mee.
 * Zonder de vlag blijft alles zoals het was: een gedeelde id per tabblad en
 * geen hartslag op de sleutel.
 */
import type { Capabilities } from '../api/types';
import type { DeviceCapabilities, PlaybackQuality } from './types';
import type { HlsSupport } from './capabilities';
import {
  absolute,
  chooseDelivery,
  DeliveryError,
  directUrlWithSession,
  urlWithStreamToken,
  type Delivery
} from './delivery';
import { attachHls, type HlsCtor, type HlsHandle } from './hlsEngine';
import type { PlaybackApi } from './playbackApi';
import {
  mediaErrorCode,
  playerProblem,
  playerProblemFromCode,
  type PlayerProblem
} from './playerErrors';
import { ApiError } from '../api/errors';
import { StreamKeyHold } from './streamKeyHold';
import { StreamSessionCache } from './streamSessionCache';
import { TranscodeHold, type Timers } from './transcodeHold';

export type PlayerPhase = 'idle' | 'loading' | 'ready' | 'error';

/** Zo lang wacht een volgend plan hooguit op de DELETE van de vorige omzetsessie. */
export const STOP_WAIT_MS = 3000;

export interface PlayerDeps {
  api: PlaybackApi;
  /** De capabilities uit `GET /info`; null als die (nog) niet bekend zijn. */
  server: Capabilities | null;
  probe: () => { caps: DeviceCapabilities; hls: HlsSupport };
  loadHls: () => Promise<HlsCtor>;
  origin: string;
  timers?: Timers;
  /** Gedeeld per tabblad in de browser; zonder waarde een eigen cache. */
  streamSessions?: StreamSessionCache;
  /** Of de laatste verversing opgaf zonder oordeel over het token. */
  refreshUnavailable?: () => boolean;
  /** De klok van de hartslag op de streamsessie; in tests een nepklok. */
  now?: () => number;
}

export interface PlayerTarget {
  itemId: string;
  versionId: string | null;
  /** Hervatpositie in seconden. */
  startAt?: number;
  /** Een expliciet gekozen audiospoor; alleen met `playback_audio_selection` en een versie. */
  audioStreamId?: string;
  /** Een kwaliteitslimiet uit het instellingenmenu; alleen met `playback_quality`. */
  quality?: PlaybackQuality;
}

/** Zoekt naar het hervatpunt zodra de bron bekend is; een groeiende omzetting heeft geen duur en wel `seekable`. */
function seekAfterMetadata(media: HTMLMediaElement, startAt: number): void {
  if (startAt <= 0) return;
  media.addEventListener(
    'loadedmetadata',
    () => {
      const seekable = media.seekable;
      const end = Number.isFinite(media.duration)
        ? media.duration
        : seekable?.length ? seekable.end(seekable.length - 1) : 0;
      if (startAt < end) media.currentTime = startAt;
    },
    { once: true }
  );
}

export class PlayerSession {
  phase = $state<PlayerPhase>('idle');
  problem = $state<PlayerProblem | null>(null);
  delivery = $state<Delivery | null>(null);
  /** Seconden in de film waar de huidige stream begint (hls.js telt vanaf daar 0); 0 zonder startpositie. */
  offset = $state(0);

  #deps: PlayerDeps;
  #hold: TranscodeHold;
  /** De DELETE's die nog onderweg zijn; een volgend plan wacht erop, want een sessie telt mee voor de limiet. */
  #stopping: Promise<void> | null = null;
  #hls: HlsHandle | null = null;
  #media: HTMLMediaElement | null = null;
  #run = 0;
  #streamSessions: StreamSessionCache;
  #key: StreamKeyHold;
  /** Het element waarop al naar pauze en afspelen geluisterd wordt. */
  #listening: HTMLMediaElement | null = null;
  /** De sleutel van een gepauzeerde film is weg; hervatten herstelt hem. */
  #repairOnPlay = false;

  /** Een mededeling die de lopende film niet stopt, of null. */
  notice = $state<string | null>(null);
  /**
   * Zet de speler opnieuw op dezelfde plek. Player vult dit met zijn eigen
   * start, zodat kijkstatus, ondertitels en hervatpunt het gewone pad volgen.
   */
  onRepair: (() => void) | null = null;

  constructor(deps: PlayerDeps) {
    this.#deps = deps;
    this.#streamSessions = deps.streamSessions ?? new StreamSessionCache();
    this.#hold = new TranscodeHold(deps.api, () => this.#sessionLost(), deps.timers);
    this.#key = new StreamKeyHold(deps.api, () => this.#keyLost(), deps.timers, deps.now);
  }

  /** Of deze server toestellen telt en een sleutel laat teruggeven. */
  get #perDevice(): boolean {
    return this.#deps.server?.stream_sessions === true && this.#deps.server?.stream_session_end === true;
  }

  /** De id van de streamsessie die deze speler zelf opende, of null. */
  get heldStreamSession(): string | null {
    return this.#key.id;
  }

  /** De id van de omzetsessie die nu levend gehouden wordt, of null. */
  get heldSession(): string | null {
    return this.#hold.sessionId;
  }

  /** Of een omzetting op de gevraagde positie begint, en niet op nul. */
  get startsAtPosition(): boolean {
    return this.#deps.server?.playback_start_position === true && this.#deps.probe().hls.hlsjs;
  }

  async start(media: HTMLMediaElement, target: PlayerTarget): Promise<void> {
    const run = ++this.#run;
    this.#teardown(false);
    const stopping = this.#stopping;
    this.#media = media;
    this.#key.reopen();
    this.#repairOnPlay = false;
    this.#follow(media);
    this.phase = 'loading';
    this.problem = null;
    this.notice = null;
    this.delivery = null;
    this.offset = 0;
    const { api, server } = this.#deps;
    const stale = () => run !== this.#run;

    try {
      const { caps, hls } = this.#deps.probe();
      const startAt = target.startAt ?? 0;
      const startMs = server?.playback_start_position === true && hls.hlsjs && startAt > 0 ? Math.round(startAt * 1000) : null;
      let plan = null;
      if (server?.playback_plan) {
        // De vorige omzetsessie is eerst weg: anders telt hij nog mee voor de limiet van de server.
        // Dat geldt ook na een fout ("Opnieuw") en na een plan dat tijdens het laden verouderde.
        if (stopping) {
          await stopping;
          if (stale()) return;
        }
        plan = await api.plan({
          item_id: target.itemId,
          ...(target.versionId ? { version_id: target.versionId } : {}),
          ...(target.versionId && target.audioStreamId ? { audio_stream_id: target.audioStreamId } : {}),
          ...(target.quality && server.playback_quality === true ? { quality: target.quality } : {}),
          ...(startMs !== null ? { start_position_ms: startMs } : {}),
          capabilities: caps
        });
        // Eerst verouderd, dan pas vasthouden: `hold` stopt de vorige sessie, en
        // na twee snelle keuzes is dat de sessie van de start die wel speelt.
        if (stale()) {
          if (plan.session_id) this.#track(api.stop(plan.session_id, false));
          return;
        }
        if (plan.session_id) this.#hold.hold(plan.session_id);
      }
      if (!plan && !target.versionId) throw new DeliveryError('client.no_version');

      const delivery = chooseDelivery(plan, target.versionId ?? '', hls);
      // Bij direct play meldt de server 0: de stream is het bestand en het element zoekt zelf.
      const offset = (plan?.start_position_ms ?? 0) / 1000;
      // De server begon al op (het keyframe vóór) de positie; de stream speelt dan vanaf zijn eigen nul.
      // hls.js begint op de gevraagde positie binnen de stream: anders speelt het stuk vanaf het keyframe opnieuw.
      const local = offset > 0 ? Math.max(0, startAt - offset) : startAt;
      if (delivery.kind === 'hls') await this.#openHls(media, delivery, local, stale);
      else await this.#openDirect(media, delivery, local, stale);
      if (stale()) return;

      this.offset = offset;
      this.delivery = delivery;
      this.phase = 'ready';
      media.play()?.catch(() => {
        // Autoplay geweigerd: de speler staat klaar en wacht op de knop.
      });
    } catch (err) {
      if (stale()) return;
      this.#fail(playerProblem(err, this.#deps.refreshUnavailable?.() === true, this.#perDevice));
    }
  }

  /** Volgt pauze en afspelen van het element, voor de hartslag op de sleutel. */
  #follow(media: HTMLMediaElement): void {
    this.#key.setPaused(media.paused);
    if (this.#listening === media) return;
    this.#listening = media;
    media.addEventListener('pause', () => this.#key.setPaused(true));
    media.addEventListener('play', () => {
      const silent = this.#key.setPaused(false);
      if (this.#media !== media || this.phase !== 'ready' || !this.#perDevice) return;
      if (this.#repairOnPlay) this.#repair();
      // Na een lange pauze stond de hartslag stil: meteen kijken of de sleutel er nog is.
      else if (silent) void this.#key.beat(false);
    });
  }

  /**
   * Vóór een wissel van kwaliteit of audio. Een speler zonder sleutel (de
   * server gaf hem eerder aan een ander toestel) vraagt hem eerst terug; is de
   * grens dan bereikt, dan blijft de lopende film staan en komt er alleen een
   * mededeling. Geeft terug of de wissel door mag gaan.
   */
  async readyToSwitch(): Promise<boolean> {
    const delivery = this.delivery;
    if (!this.#perDevice || this.phase !== 'ready' || !delivery || this.#key.id) return true;
    const run = this.#run;
    try {
      await this.#key.ensure(delivery.versionId);
    } catch (err) {
      if (run !== this.#run) return false;
      if (err instanceof ApiError && err.code === 'session.stream_session_limit') {
        this.notice = playerProblem(err, false, true).message;
        return false;
      }
      // Elke andere fout beoordeelt de gewone start, met zijn eigen melding.
    }
    return run === this.#run;
  }

  async #openDirect(
    media: HTMLMediaElement,
    delivery: Extract<Delivery, { kind: 'direct' }>,
    startAt: number,
    stale: () => boolean
  ): Promise<void> {
    const { api, server } = this.#deps;
    let src: string;
    if (this.#perDevice) {
      src = directUrlWithSession(delivery, await this.#key.ensure(delivery.versionId));
    } else if (server?.stream_sessions) {
      const id = await this.#streamSessions.get(delivery.versionId, () =>
        api.streamSession(delivery.versionId)
      );
      src = directUrlWithSession(delivery, id);
    } else {
      const token = await api.streamToken(delivery.versionId);
      src = urlWithStreamToken(delivery.path, token.stream_token);
    }
    if (stale()) return;
    seekAfterMetadata(media, startAt);
    media.src = src;
  }

  async #openHls(
    media: HTMLMediaElement,
    delivery: Extract<Delivery, { kind: 'hls' }>,
    startAt: number,
    stale: () => boolean
  ): Promise<void> {
    const { api, origin } = this.#deps;
    // De film loopt over het accesstoken, maar het toestel telt alleen mee met een sleutel in gebruik.
    // Bij `429` gooit dit, en de foutafhandeling stopt de omzetsessie die het plan al opende.
    if (this.#perDevice) {
      await this.#key.ensure(delivery.versionId);
      if (stale()) return;
    }
    if (delivery.engine === 'native') {
      // Alleen een browser zonder MediaSource komt hier (iOS vóór 17.1). Die
      // kan geen header zetten; het contract staat voor zo'n speler het
      // streamtoken in de query toe, en de server hangt het aan elke
      // verwijzing in de afspeellijst. Het token leeft enkele minuten, dus een
      // lange omzetting kan hier halverwege stranden; zie de PR-tekst.
      const token = await api.streamToken(delivery.versionId);
      if (stale()) return;
      seekAfterMetadata(media, startAt);
      media.src = urlWithStreamToken(delivery.path, token.stream_token);
      return;
    }
    const Hls = await this.#deps.loadHls();
    if (stale()) return;
    this.#hls = attachHls({
      Hls,
      media,
      url: absolute(delivery.path, origin),
      startAt,
      bearer: () => api.bearer(),
      onFatal: (code) => {
        this.#hls = null;
        this.#fail(playerProblemFromCode(code));
      }
    });
  }

  /** Een fout van het `<video>`-element. Onder hls.js beslist hls.js zelf. */
  mediaFailed(error: { code: number } | null): void {
    if (this.phase !== 'ready' || this.#hls) return;
    const code = mediaErrorCode(error);
    if (!code) return;
    if (this.#perDevice && this.delivery?.kind === 'direct') {
      void this.#sourceRefused(code);
      return;
    }
    // Een geweigerde bron kan een verlopen streamsessie zijn: opnieuw proberen
    // vraagt dan een verse in plaats van dezelfde id nog eens.
    if (this.delivery?.kind === 'direct') this.#streamSessions.forget(this.delivery.versionId);
    this.#fail(playerProblemFromCode(code));
  }

  /**
   * De bron weigert. Welke fout het element daarbij geeft verschilt per
   * browser, dus een lichte aanvraag beslist: kent de server de sleutel niet
   * meer, dan herstelt de speler zichzelf; anders is het de fout van het element.
   */
  async #sourceRefused(code: string): Promise<void> {
    const run = this.#run;
    const gone = this.#key.id === null || (await this.#key.probe()) === 401;
    if (run !== this.#run || this.phase !== 'ready') return;
    if (!gone) return this.#fail(playerProblemFromCode(code));
    this.#key.drop();
    // Op pauze vraagt niemand om beeld: wachten tot de kijker hervat, anders begint een vergeten
    // tabblad vanzelf te spelen en neemt het een plaats in.
    if (this.#media?.paused) this.#repairOnPlay = true;
    else this.#repair();
  }

  /** De hartslag kreeg `401`: de server heeft de sleutel beëindigd. */
  #keyLost(): void {
    if (this.phase !== 'ready' || !this.delivery) return;
    if (this.delivery.kind === 'hls') {
      // De film loopt over het accesstoken en dus gewoon door. Eén keer een nieuwe sleutel; lukt dat
      // niet, dan blijft de film lopen zonder sleutel en zonder hartslag, tot een volgende start.
      if (this.#key.takeRepair()) void this.#key.ensure(this.delivery.versionId).catch(() => undefined);
      return;
    }
    // Op pauze heeft de speler de bron niet nodig: wachten tot de gebruiker hervat.
    if (this.#media?.paused) this.#repairOnPlay = true;
    else this.#repair();
  }

  /**
   * De kijker hervat. Wacht er een herstel op dat moment, dan voert de speler
   * dat uit en geeft hij waar terug: de aanroeper hoeft het element dan niet
   * zelf te starten. Een element in de foutstaat meldt zijn eigen `play` niet
   * in elke browser, dus de knop vraagt het hier eerst.
   */
  resume(): boolean {
    if (!this.#repairOnPlay || this.phase !== 'ready') return false;
    this.#repair();
    return true;
  }

  /** Eén keer vanzelf een nieuwe sleutel en verder op dezelfde plek; anders de melding met de knop. */
  #repair(): void {
    this.#repairOnPlay = false;
    if (this.onRepair && this.#key.takeRepair()) this.onRepair();
    else this.#fail(playerProblemFromCode('client.session_ended'));
  }

  #sessionLost(): void {
    if (this.phase === 'error' || this.phase === 'idle') return;
    this.#fail(playerProblemFromCode('client.session_ended'));
  }

  #fail(problem: PlayerProblem): void {
    void this.#teardown(false);
    // Een speler die niet speelt houdt geen plaats bezet; opnieuw proberen vraagt een nieuwe sleutel.
    // Ook een sleutel die nog onderweg is gaat terug zodra hij binnenkomt; `start` zet dat weer open.
    this.#key.release(false, true);
    this.problem = problem;
    this.phase = 'error';
  }

  #teardown(keepalive: boolean): Promise<void> {
    this.#hls?.destroy();
    this.#hls = null;
    const held = this.#hold.sessionId !== null;
    const stopped = this.#hold.release(keepalive);
    if (held) this.#track(stopped);
    const media = this.#media;
    if (media) {
      media.pause();
      // Ontkoppelen: zonder `load()` na het weghalen van `src` blijft de
      // browser de oude bron vasthouden en soms ook verder ophalen.
      media.removeAttribute('src');
      media.load();
    }
    return stopped;
  }

  #track(stop: Promise<void>): void {
    // Begrensd: een DELETE die nooit antwoordt mag een volgende start niet op
    // "laden" laten hangen. De server ruimt een sessie zonder hartslag zelf op.
    const bounded = Promise.race([stop.catch(() => undefined), new Promise<void>((r) => setTimeout(r, STOP_WAIT_MS))]);
    const all: Promise<void> = Promise.all([this.#stopping, bounded]).then(() => {
      if (this.#stopping === all) this.#stopping = null;
    });
    this.#stopping = all;
  }

  /**
   * Sluiten: bij unmount, routewissel of `pagehide`. Een lopende start wordt
   * ongeldig, hls.js gaat weg, de `<video>` laat los, de omzetsessie stopt en
   * de eigen streamsessie gaat terug naar de server.
   */
  dispose(keepalive = false): void {
    this.#run += 1;
    void this.#teardown(keepalive);
    this.#key.release(keepalive, true);
    this.#media = null;
    this.phase = 'idle';
  }
}
