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
import { plainText } from './visibleText';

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

export interface ShownValue {
  /** Een vast woord van Pleya, of tekst uit het voorstel. */
  kind: 'word' | 'text' | 'json';
  text: string;
  rounded?: boolean;
}

/** JSON.parse maakt van een lang getal een ander getal; zeg dat dan. */
function mayBeRounded(value: number): boolean {
  return Math.abs(value) > Number.MAX_SAFE_INTEGER || String(value).replace(/\D/g, '').length > 15;
}

function hasRounded(value: unknown): boolean {
  if (typeof value === 'number') return mayBeRounded(value);
  return typeof value === 'object' && value !== null && Object.values(value).some(hasRounded);
}

export function shownValue(value: unknown): ShownValue {
  if (value === null || value === undefined) return { kind: 'word', text: t('ops.value.none') };
  if (value === '') return { kind: 'word', text: t('ops.value.empty') };
  if (typeof value === 'boolean') {
    return { kind: 'word', text: t(value ? 'ops.value.true' : 'ops.value.false') };
  }
  if (typeof value === 'string') return { kind: 'text', text: value };
  if (typeof value === 'number') return { kind: 'text', text: String(value), rounded: mayBeRounded(value) };
  return { kind: 'json', text: JSON.stringify(value, null, 2), rounded: hasRounded(value) };
}
