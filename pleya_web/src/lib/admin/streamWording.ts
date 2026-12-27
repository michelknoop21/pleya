/**
 * Welke woorden bij `max_stream_sessions` horen.
 *
 * Een server met `capabilities.stream_session_end` telt toestellen die kijken;
 * een oudere server telt streamsessies. De instelling heet op de lijn hetzelfde,
 * dus de beheerschermen kiezen de tekst naar de vlag van de server waarmee ze
 * praten, en houden tegen een oudere server de oude tekst.
 */
import type { MessageKey } from '../i18n';
import { session } from '../stores/session.svelte';

export function countsDevices(): boolean {
  return session.info?.capabilities.stream_session_end === true;
}

/** De naam van de instelling, in het instellingenscherm en in foutmeldingen. */
export function maxStreamsLabel(): MessageKey {
  return countsDevices() ? 'admin.set.field.max_stream_devices' : 'admin.set.field.max_stream_sessions';
}

/** De uitleg onder de instelling. */
export function maxStreamsHint(): MessageKey {
  return countsDevices() ? 'admin.media.streams.maxDevicesHint' : 'admin.media.streams.maxHint';
}

/** De naam van het veld in het bewerkingenlogboek. */
export function maxStreamsOpsField(): MessageKey {
  return countsDevices() ? 'ops.field.max_stream_devices' : 'ops.field.max_stream_sessions';
}
