/**
 * Wat Pleya Web met een operation mag aanbieden. De server beslist; deze regels
 * houden alleen knoppen weg waarvan het contract al zegt dat ze geweigerd worden
 * (hoofdstuk 3, 4 en 5 van het contractvoorstel G1).
 */
import type { Operation, OperationClass } from '../api/operations';
import { ApiError, describeError } from '../api/errors';
import type { PillTone } from '../components/StatusPill.svelte';
import type { User } from '../api/types';
import { t, type MessageKey } from '../i18n';
import { formatDayClock } from '../util/format';
import { maxStreamsOpsField } from '../admin/streamWording';
import { plainText } from './visibleText';

type PreviewResource = Operation['preview']['resources'][number];

export interface Viewer {
  id: string | null;
  admin: boolean;
}

const STATES: Record<string, PillTone> = {
  awaiting_approval: 'warn',
  approved: 'run',
  executing: 'run',
  executed: 'ok',
  refused: 'err',
  failed: 'err',
  unknown: 'warn',
  cancelled: 'idle',
  expired: 'idle'
};
const OPEN = new Set(['awaiting_approval', 'approved', 'executing']);
const CLASSES = new Set<string>(['a', 'a2', 'b', 'c']);
const KINDS = new Set(['library', 'item', 'user', 'collection', 'playlist', 'job', 'backup', 'session', 'settings', 'history']);

/** Een nieuwere server kan een onbekende waarde sturen; die krijgt een eigen zin en nooit een knop. */
const known = (table: Record<string, unknown>, value: string) => Object.hasOwn(table, value);

export function stateTone(state: string): PillTone {
  return known(STATES, state) ? STATES[state]! : 'idle';
}

export function stateLabel(state: string): string {
  return known(STATES, state) ? t(`ops.state.${state}` as MessageKey) : plainText(state, 40);
}

export function statusText(state: string): string {
  return t((known(STATES, state) ? `ops.status.${state}` : 'ops.status.unrecognized') as MessageKey);
}

export function classText(value: string): string {
  return t((CLASSES.has(value) ? `ops.class.${value}` : 'ops.class.unrecognized') as MessageKey);
}

export function kindText(kind: string): string {
  return KINDS.has(kind) ? t(`ops.kind.${kind}` as MessageKey) : plainText(kind, 40);
}

export function viaText(via: string): string {
  return ['session', 'api_token', 'mcp'].includes(via)
    ? t(`ops.via.${via}` as MessageKey)
    : t('ops.via.unrecognized');
}

export const isOpen = (op: Operation): boolean => OPEN.has(op.state);
export const isRedacted = (op: Operation): boolean => op.preview.redacted === true;
/** Alles wat niet aantoonbaar uit een gewone sessie komt, heet een agent. */
export const byAgent = (op: Operation): boolean => op.actor.via !== 'session';
const needsAdmin = (value: OperationClass | string) => value === 'b' || value === 'c';

/** De klasse in een paar woorden, voor de lijst. */
export function classShort(value: string): string {
  return t((CLASSES.has(value) ? `ops.short.${value}` : 'ops.short.unrecognized') as MessageKey);
}

/** Waarom er geen akkoordknop staat, of null als die er wel hoort. */
export type ApprovalBlock = 'state' | 'redacted' | 'class' | 'admin' | 'preparer';

export function approvalBlock(op: Operation, viewer: Viewer): ApprovalBlock | null {
  if (op.state !== 'awaiting_approval') return 'state';
  // De neutrale weergave draagt ook geen revisie: een akkoord zou blind zijn.
  if (isRedacted(op) || !op.preview_revision) return 'redacted';
  if (!CLASSES.has(op.class)) return 'class';
  if (needsAdmin(op.class)) return viewer.admin ? null : 'admin';
  return op.actor.user_id === viewer.id ? null : 'preparer';
}

export function canExecute(op: Operation, viewer: Viewer): boolean {
  return (
    op.state === 'approved' &&
    !isRedacted(op) &&
    viewer.id !== null &&
    (op.actor.user_id === viewer.id || op.approval?.approved_by === viewer.id)
  );
}

/** Annuleren mag ook op een neutrale weergave: het contract geeft dat de beheerder. */
export function canCancel(op: Operation, viewer: Viewer): boolean {
  return (
    (op.state === 'awaiting_approval' || op.state === 'approved') &&
    (viewer.admin || op.actor.user_id === viewer.id)
  );
}

export function whoText(userId: string, viewer: Viewer, users: readonly User[]): string {
  if (userId === viewer.id) return t('ops.who.you');
  const name = users.find((u) => u.id === userId)?.username;
  return name ? plainText(name, 60) : t('ops.who.account', { id: userId.slice(-8) });
}

/** De fout in een uitkomst, in woorden. De code is het contract, het bericht niet. */
export function outcomeReason(op: Operation): string | null {
  const error = op.outcome?.error?.error;
  if (!error) return null;
  return describeError(
    new ApiError({ code: plainText(error.code, 80), message: '', status: 0, retryable: false })
  );
}

/** De naam die de server bij een id gaf, of null als hij er geen mocht of kon geven. */
export type Names = (kind: string, id: string) => string | null;

export function namesOf(resources: readonly PreviewResource[]): Names {
  const labels = new Map(resources.map((res) => [`${res.kind} ${res.id}`, res.label]));
  return (kind, id) => {
    const label = labels.get(`${kind} ${id}`);
    // Zonder leesrecht stuurt de server de soort als label, zonder naam het id.
    return !label || label === kind || label === id ? null : label;
  };
}

export interface ShownEntry {
  /** Naam uit de bibliotheek, of null: dan staat er dat de naam onbekend is. */
  name: string | null;
  id?: string;
  /** Alleen bij rechten: het recht, en of het meer is dan kijken. */
  right?: string;
  high?: boolean;
}

export type ShownValue =
  /** Een vast woord van Pleya. */
  | { kind: 'word'; text: string }
  | { kind: 'text'; text: string }
  | { kind: 'number'; text: string; rounded: boolean }
  | { kind: 'json'; text: string; rounded: boolean }
  | { kind: 'list'; entries: ShownEntry[] }
  | { kind: 'row'; at: string | null; device: string | null };

/** Velden die de pagina kent. Een ander veld toont alleen zijn technische naam. */
const FIELDS = new Set([
  'access_token_ttl', 'audio_language', 'backdrop', 'base_revision', 'base_token', 'confirm', 'content_rating',
  'cors_origins', 'download_id', 'epoch', 'explicit_action', 'external_id', 'facts', 'genres', 'history_id',
  'item_id', 'item_ids', 'kind', 'max_stream_sessions', 'mcp_enabled', 'people', 'permissions', 'poster',
  'public_url', 'rating', 'refresh_token_ttl', 'role', 'root_paths', 'scan_interval_seconds', 'scan_on_start',
  'server_name', 'session_id', 'share_activity', 'shared_with', 'stream_session_ttl', 'stream_token_ttl',
  'subtitle_language', 'subtitle_mode', 'summary', 'title', 'version_id', 'visibility', 'web_origin', 'year'
]);
/** Velden met id's, en waar die naar wijzen. */
const ID_FIELDS: Record<string, string> = { item_id: 'item', item_ids: 'item', shared_with: 'user' };
const RIGHTS = new Set(['view', 'download', 'manage']);
/** Velden waarbij `from` de regel beschrijft die verdwijnt. */
const ROW_FIELDS = new Set(['history_id', 'download_id', 'session_id']);

export function fieldText(field: string): string | null {
  if (field === 'max_stream_sessions') return t(maxStreamsOpsField());
  return FIELDS.has(field) ? t(`ops.field.${field}` as MessageKey) : null;
}

/** JSON.parse maakt van een lang getal een ander getal; zeg dat dan. */
function mayBeRounded(value: number): boolean {
  return Math.abs(value) > Number.MAX_SAFE_INTEGER || String(value).replace(/\D/g, '').length > 15;
}

function hasRounded(value: unknown): boolean {
  if (typeof value === 'number') return mayBeRounded(value);
  return typeof value === 'object' && value !== null && Object.values(value).some(hasRounded);
}

const isText = (value: unknown): value is string => typeof value === 'string';

function rights(value: readonly unknown[], names: Names): ShownEntry[] | null {
  const entries: ShownEntry[] = [];
  for (const row of value) {
    const { library_id: id, permission, ...rest } = (row ?? {}) as Record<string, unknown>;
    if (!isText(id) || !isText(permission) || Object.keys(rest).length > 0) return null;
    entries.push({
      id,
      name: names('library', id),
      right: RIGHTS.has(permission) ? t(`admin.users.perm.${permission}` as MessageKey) : plainText(permission, 40),
      high: permission !== 'view'
    });
  }
  // Wat meer geeft dan kijken staat bovenaan: de volgorde kiest de agent.
  return entries.sort((a, b) => Number(b.high) - Number(a.high));
}

export function shownValue(value: unknown, field = '', names: Names = () => null): ShownValue {
  if (value === null || value === undefined) return { kind: 'word', text: t('ops.value.none') };
  if (value === '') return { kind: 'word', text: t('ops.value.empty') };
  if (typeof value === 'boolean') {
    return { kind: 'word', text: t(value ? 'ops.value.true' : 'ops.value.false') };
  }
  const target = Object.hasOwn(ID_FIELDS, field) ? ID_FIELDS[field]! : null;
  if (isText(value)) {
    return target ? { kind: 'list', entries: [{ id: value, name: names(target, value) }] } : { kind: 'text', text: value };
  }
  if (typeof value === 'number') return { kind: 'number', text: String(value), rounded: mayBeRounded(value) };
  if (Array.isArray(value)) {
    if (value.length === 0) return { kind: 'word', text: t('ops.value.emptyList') };
    if (field === 'permissions') {
      const entries = rights(value, names);
      if (entries) return { kind: 'list', entries };
    } else if (value.every(isText)) {
      return { kind: 'list', entries: value.map((text) => (target ? { id: text, name: names(target, text) } : { name: text })) };
    }
  }
  if (ROW_FIELDS.has(field)) {
    const { ended_at, created_at, started_at, device_name, ...rest } = value as Record<string, unknown>;
    const at = ended_at ?? created_at ?? started_at;
    if (isText(at) && Object.keys(rest).length === 0) {
      return { kind: 'row', at: formatDayClock(at) ?? at, device: isText(device_name) ? device_name : null };
    }
  }
  return { kind: 'json', text: JSON.stringify(value, null, 2), rounded: hasRounded(value) };
}

/** De resources die niet al met hun naam in de tabel met wijzigingen staan. */
export function otherResources(preview: Operation['preview'], names: Names): PreviewResource[] {
  const shown = new Set<string>();
  for (const change of preview.changes ?? []) {
    for (const side of [change.from, change.to]) {
      const value = shownValue(side, change.field, names);
      if (value.kind === 'list') value.entries.forEach((entry) => entry.id && shown.add(entry.id));
    }
  }
  return preview.resources.filter((res) => !shown.has(res.id));
}

/** Bij deze soorten is het label een vast woord van de server, geen naam. */
const OWN_WORDS = new Set(['history', 'settings']);

export interface SummaryPart {
  text: string;
  /** Een naam uit de bibliotheek of van de agent, geen tekst van Pleya. */
  name: boolean;
}

/**
 * De zin van de server, met de namen erin apart. Een naam als "Test (leeg). Er
 * verdwijnt niets" leest anders als een mededeling van Pleya. De server zet
 * hoogstens de eerste twee labels in de zin. De langste gaat eerst, zodat een
 * naam die in de andere zit niet het verkeerde stuk pakt.
 */
export function summaryParts(preview: Operation['preview']): SummaryPart[] {
  let parts: SummaryPart[] = [{ text: preview.summary, name: false }];
  const labels = preview.resources
    .slice(0, 2)
    .filter((res) => res.label && res.label !== res.kind && !OWN_WORDS.has(res.kind))
    .map((res) => res.label)
    .sort((a, b) => b.length - a.length);
  for (const label of labels) {
    const index = parts.findLastIndex((part) => !part.name && part.text.includes(label));
    if (index < 0) continue;
    const { text } = parts[index]!;
    const at = text.lastIndexOf(label);
    parts = [
      ...parts.slice(0, index),
      { text: text.slice(0, at), name: false },
      { text: label, name: true },
      { text: text.slice(at + label.length), name: false },
      ...parts.slice(index + 1)
    ];
  }
  return parts.filter((part) => part.text !== '');
}
