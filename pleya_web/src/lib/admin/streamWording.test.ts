/**
 * De woorden bij `max_stream_sessions` volgen de vlag van de server: toestellen
 * met `capabilities.stream_session_end`, streamsessies zonder.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { setLocale } from '../i18n';

const h = vi.hoisted(() => ({ info: null as unknown }));
vi.mock('../stores/session.svelte', () => ({
  session: {
    get info() {
      return h.info;
    }
  }
}));

import { fieldText } from '../operations/operations';
import { changeLine } from './settings/settings';
import { settingsProblem } from './settings/settingsErrors';
import { ApiError } from '../api/errors';

const refused = () =>
  settingsProblem(
    new ApiError({ code: 'settings.invalid_value', message: 'x', status: 422, retryable: false, details: { field: 'max_stream_sessions' } })
  );

beforeEach(() => setLocale('nl'));
afterEach(() => setLocale('en'));

describe('de naam van de grens', () => {
  it('is toestellen op een server die toestellen telt', () => {
    h.info = { capabilities: { stream_session_end: true } };
    expect(fieldText('max_stream_sessions')).toBe('Hoogste aantal toestellen dat tegelijk kijkt');
    expect(changeLine('max_stream_sessions', 2)).toBe('Toestellen die tegelijk kijken, per gebruiker: 2');
    expect(JSON.stringify(refused())).toContain('Toestellen die tegelijk kijken, per gebruiker');
  });

  it.each([{ capabilities: {} }, { capabilities: { stream_session_end: false } }, null])(
    'blijft streamsessies op een oudere server (%j)',
    (info) => {
      h.info = info;
      expect(fieldText('max_stream_sessions')).toBe('Hoogste aantal streams tegelijk');
      expect(changeLine('max_stream_sessions', 2)).toBe('Streamsessies per gebruiker: 2');
      expect(JSON.stringify(refused())).toContain('Streamsessies per gebruiker');
    }
  );

  it('raakt geen ander veld', () => {
    h.info = { capabilities: { stream_session_end: true } };
    expect(fieldText('stream_session_ttl')).toBe('Geldigheid van een streamsessie');
  });
});
