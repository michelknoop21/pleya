/**
 * Het akkoordscherm tegen een nepserver. Elke beveiligingsregel heeft een
 * negatieve controle: wat er niet mag staan, en wat er niet de deur uit mag.
 */
import { render, screen, waitFor, within } from '@testing-library/svelte';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { setLocale } from '../i18n';
import type { Operation } from '../api/operations';
import { apiError, assertion, json, ME, operation, operationsFake, OTHER, passkey, type OperationsFakeOptions } from './operationsFake';

const h = vi.hoisted(() => ({ client: null as unknown, admin: false, me: '', supported: true, secure: true }));
vi.mock('../stores/session.svelte', () => ({
  session: {
    get client() { return h.client; },
    get me() { return { id: h.me }; },
    get canAdminister() { return h.admin; },
    get capabilities() { return { management_operations: h.supported }; }
  }
}));
vi.mock('./webauthn', async (original) => ({
  ...(await original<typeof import('./webauthn')>()),
  onSecureRoute: () => h.secure
}));

import OperationDetail from './OperationDetail.svelte';

const get = vi.fn();
const button = (name: string) => screen.queryByRole('button', { name });
const press = (name: string) => userEvent.click(screen.getByRole('button', { name }));

async function open(extra: Partial<Operation> = {}, options: OperationsFakeOptions = {}) {
  const server = operationsFake({ operations: [operation('op1', extra)], ...options });
  h.client = server.client;
  render(OperationDetail, { props: { id: 'op1' } });
  // Het skelet heeft ook een status; wachten op de kop van het voorstel zelf.
  await waitFor(() => expect(document.getElementById('ops-what')).not.toBeNull());
  return server;
}

const heavy: Partial<Operation> = {
  class: 'c',
  capability: 'deleteLibrary',
  actor: { user_id: OTHER, via: 'mcp' },
  preview: {
    summary: 'Bibliotheek "Films" verwijderen.',
    resources: [{ kind: 'library', id: 'lib-1', label: 'Films' }],
    reversible: false,
    loses: 'De bibliotheek en 1.204 titels verdwijnen uit Pleya.'
  }
};

beforeEach(() => {
  setLocale('nl');
  Object.assign(h, { admin: false, me: ME, supported: true, secure: true });
  get.mockReset().mockResolvedValue(assertion());
  vi.stubGlobal('PublicKeyCredential', class {});
  Object.defineProperty(navigator, 'credentials', { configurable: true, value: { get } });
});
afterEach(() => {
  setLocale('en');
  vi.unstubAllGlobals();
  vi.useRealTimers();
});

describe('beoordelen', () => {
  it('toont wat verandert, door wie, welke klasse en tot wanneer', async () => {
    await open();
    expect(screen.getByRole('heading', { level: 2, name: 'Afspeellijst "Zomer" hernoemen.' })).toBeInTheDocument();
    const row = within(screen.getByRole('table', { name: 'Wat er verandert' })).getAllByRole('row')[1]!;
    expect(row).toHaveTextContent(/title.*Zomer.*Winter/);
    expect(screen.getByText('jij, agent via MCP')).toBeInTheDocument();
    expect(screen.getByText('Je eigen account. Je kunt dit terugdraaien.')).toBeInTheDocument();
    expect(screen.getByText('Verloopt')).toBeInTheDocument();
    expect(screen.getByText('Een agent stelde dit voor.')).toBeInTheDocument();
  });

  it('noemt geen agent bij een voorstel uit een gewone sessie', async () => {
    await open({ actor: { user_id: ME, via: 'session' } });
    expect(screen.queryByText('Een agent stelde dit voor.')).not.toBeInTheDocument();
  });

  it('toont HTML uit een titel als tekst en maakt er geen element van', async () => {
    const evil = '<img src=x onerror="alert(1)"><b>Goedgekeurd</b>';
    await open({
      preview: {
        summary: evil,
        resources: [{ kind: 'item', id: '<i>x</i>', label: evil }],
        reversible: true,
        loses: evil,
        changes: [{ field: '<u>title</u>', from: evil, to: { nested: evil } }]
      }
    });
    expect(screen.getByRole('heading', { level: 2, name: evil })).toBeInTheDocument();
    expect(document.querySelector('.stack img, .stack bdi b, .stack bdi i, .stack bdi u')).toBeNull();
  });

  it('maakt een omgekeerde naam zichtbaar en kapt een lange af met uitklapknop', async () => {
    await open({
      preview: {
        summary: 'x',
        resources: [{ kind: 'item', id: 'i1', label: `film\u202Egpj.exe${'a'.repeat(500)}EINDE` }],
        reversible: true
      }
    });
    expect(screen.getByText('U+202E')).toBeInTheDocument();
    expect(screen.queryByText(/EINDE/)).not.toBeInTheDocument();
    expect(screen.getByText(/nog 357 tekens/)).toBeInTheDocument();
    await press('Alles tonen');
    expect(screen.getByText(/EINDE/)).toBeInTheDocument();
    expect(button('Minder tonen')).toHaveAttribute('aria-expanded', 'true');
  });

  it('onderscheidt een ontbrekende huidige waarde van null, leeg en een afgerond getal', async () => {
    await open({
      preview: {
        summary: 'x', resources: [], reversible: true,
        changes: [{ field: 'a', to: null }, { field: 'b', from: '', to: false }, { field: 'c', from: 1, to: 9007199254740993 }]
      }
    });
    const rows = within(screen.getByRole('table', { name: 'Wat er verandert' })).getAllByRole('row');
    expect(rows[1]).toHaveTextContent(/huidige waarde niet bekend.*geen waarde/);
    expect(rows[2]).toHaveTextContent(/lege tekst.*nee/);
    expect(rows[3]).toHaveTextContent(/kan dit getal afronden/);
  });
});

describe('goedkeuren en uitvoeren', () => {
  it('stuurt de revisie die in beeld staat, en voert pas na een tweede klik uit', async () => {
    const server = await open();
    await press('Goedkeuren');
    expect(await screen.findByRole('button', { name: 'Nu uitvoeren' })).toBeInTheDocument();
    expect(server.sent('POST /management/operations/op1/approve')?.body).toEqual({ preview_revision: 'rev-op1' });
    expect(server.posts()).toEqual(['POST /management/operations/op1/approve']);
    expect(screen.getByRole('status')).toHaveFocus();
    await press('Nu uitvoeren');
    expect(await screen.findByText('Deze wijziging is uitgevoerd.')).toBeInTheDocument();
    expect(button('Nu uitvoeren')).toBeNull();
    expect(button('Voorstel annuleren')).toBeNull();
  });

  it('werkt met alleen het toetsenbord', async () => {
    const server = await open();
    screen.getByRole('button', { name: 'Goedkeuren' }).focus();
    await userEvent.keyboard('{Enter}');
    await screen.findByRole('button', { name: 'Nu uitvoeren' });
    expect(server.posts()).toHaveLength(1);
  });

  it('stuurt bij een dubbele klik één akkoord', async () => {
    let answer: (r: Response) => void = () => {};
    const server = await open({}, { on: { 'POST /management/operations/op1/approve': () => new Promise((r) => (answer = r)) } });
    await userEvent.dblClick(screen.getByRole('button', { name: 'Goedkeuren' }));
    expect(server.posts()).toHaveLength(1);
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'true');
    answer(server.set('op1', { state: 'approved' }));
    await screen.findByText(/^Goedgekeurd\./);
  });

  it('a2: noemt wat verdwijnt en stuurt niets voor de bevestiging', async () => {
    const server = await open({
      class: 'a2',
      preview: { summary: 'Afspeellijst verwijderen.', resources: [], reversible: false, loses: 'De afspeellijst en 12 plekken.' }
    });
    await press('Goedkeuren');
    const dialog = await screen.findByRole('dialog', { name: 'Dit goedkeuren?' });
    expect(dialog).toHaveTextContent('De afspeellijst en 12 plekken.');
    expect(within(dialog).getByRole('button', { name: 'Annuleren' })).toHaveFocus();
    await userEvent.keyboard('{Escape}');
    expect(server.posts()).toEqual([]);
    await press('Goedkeuren');
    await userEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Goedkeuren' }));
    await screen.findByText(/^Goedgekeurd\./);
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  it('annuleert', async () => {
    const server = await open();
    await press('Voorstel annuleren');
    expect(await screen.findByText(/Dit voorstel is geannuleerd/)).toBeInTheDocument();
    expect(server.posts()).toEqual(['POST /management/operations/op1/cancel']);
  });

  it('geeft een lid geen akkoordknop voor klasse b, met de reden', async () => {
    await open({ class: 'b' });
    expect(button('Goedkeuren')).toBeNull();
    expect(screen.getByText('Een eigenaar of beheerder moet dit goedkeuren.')).toBeInTheDocument();
  });

  it('geeft een beheerder geen akkoordknop voor de klasse a van een ander', async () => {
    h.admin = true;
    await open({ actor: { user_id: OTHER, via: 'api_token' } });
    expect(button('Goedkeuren')).toBeNull();
    expect(button('Voorstel annuleren')).toBeInTheDocument();
    expect(await screen.findByText('Sanne, API-token')).toBeInTheDocument();
  });

  it('geeft geen knop bij een klasse die deze pagina niet kent', async () => {
    h.admin = true;
    await open({ class: 'z' as Operation['class'] });
    expect(button('Goedkeuren')).toBeNull();
    expect(screen.getAllByText(/kent dit soort wijziging niet/).length).toBeGreaterThan(0);
  });
});

describe('klasse c', () => {
  beforeEach(() => { h.admin = true; });

  it('keurt goed met een passkey', async () => {
    const server = await open(heavy, { passkeys: [passkey('pk1', 'Mac')] });
    await press('Goedkeuren met passkey');
    await screen.findByText(/^Goedgekeurd\./);
    const body = server.sent('POST /management/operations/op1/approve')?.body as { webauthn: { id: string } };
    expect(body.webauthn.id).toBe('b3Vk');
  });

  it('zonder passkey: geen knop, wel de weg erheen, en er gaat niets de deur uit', async () => {
    const server = await open(heavy, { passkeys: [passkey('pk1', 'Oud', { suspect: true })] });
    expect(await screen.findByText('Je hebt nog geen bruikbare passkey.')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Goedkeuren/ })).toBeNull();
    expect(screen.getByRole('link', { name: 'Naar passkeys' })).toHaveAttribute('href', '/server/passkeys');
    expect(server.posts()).toEqual([]);
  });

  it('zonder HTTPS: zegt dat het hier niet kan en biedt geen omweg', async () => {
    h.secure = false;
    const server = await open(heavy, { passkeys: [passkey('pk1', 'Mac')] });
    expect(screen.getByText('Kan niet via deze verbinding.')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Goedkeuren/ })).toBeNull();
    expect(screen.queryByRole('link', { name: 'Naar passkeys' })).toBeNull();
    expect(server.posts()).toEqual([]);
  });

  it('stuurt geen akkoord als de passkeyvraag wordt gesloten', async () => {
    get.mockRejectedValue(new DOMException('x', 'NotAllowedError'));
    const server = await open(heavy, { passkeys: [passkey('pk1', 'Mac')] });
    await press('Goedkeuren met passkey');
    expect(await screen.findByRole('alert')).toHaveTextContent('De passkeyvraag is gesloten');
    expect(server.posts()).toEqual(['POST /management/operations/op1/approve/options']);
  });

  it('weigert opties die een gewone knop voorstellen', async () => {
    const server = await open(heavy, {
      passkeys: [passkey('pk1', 'Mac')],
      on: { 'POST /management/operations/op1/approve/options': () => json({ operation_id: 'op1', method: 'button', public_key: { challenge: 'dWl0' } }) }
    });
    await press('Goedkeuren met passkey');
    await screen.findByRole('alert');
    expect(get).not.toHaveBeenCalled();
    expect(server.posts()).not.toContain('POST /management/operations/op1/approve');
  });

  it('toont de weigering van de server als die geen HTTPS-route ziet', async () => {
    await open(heavy, {
      passkeys: [passkey('pk1', 'Mac')],
      on: { 'POST /management/operations/op1/approve/options': apiError('operation.secure_context_required', 409) }
    });
    await press('Goedkeuren met passkey');
    expect(await screen.findByRole('alert')).toHaveTextContent('alleen via het HTTPS-adres');
  });
});

describe('neutrale weergave', () => {
  const redacted: Partial<Operation> = {
    class: 'b',
    actor: { user_id: OTHER, via: 'mcp' },
    preview: { summary: 'Voorbereide operation updateCollection.', resources: [], reversible: true, redacted: true },
    preview_revision: ''
  };
  it('toont de vaste omschrijving en geen akkoord- of uitvoerknop, ook niet voor een beheerder', async () => {
    h.admin = true;
    await open(redacted);
    expect(screen.getByText('Je kunt de inhoud niet zien.')).toBeInTheDocument();
    expect(screen.getByRole('heading', { level: 2, name: 'Voorbereide operation updateCollection.' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Goedkeuren|uitvoeren/ })).toBeNull();
    // Annuleren mag de beheerder volgens het contract wel, ook zonder inhoud.
    expect(button('Voorstel annuleren')).toBeInTheDocument();
  });
  it('biedt ook na een akkoord geen uitvoerknop', async () => {
    h.me = OTHER;
    await open({ ...redacted, state: 'approved' });
    expect(button('Nu uitvoeren')).toBeNull();
  });
});

describe('eindstanden', () => {
  const none = () => expect(screen.queryByRole('button', { name: /Goedkeuren|uitvoeren|annuleren|opnieuw/i })).toBeNull();

  it('unknown: zegt dat het onzeker is en heeft geen herhaalknop', async () => {
    h.admin = true;
    await open({ state: 'unknown', approval: { approved_by: ME, approved_at: '2026-12-22T10:01:00Z', method: 'button' } });
    expect(screen.getByRole('status')).toHaveTextContent('Het is niet zeker of dit is uitgevoerd. Controleer het zelf');
    expect(screen.queryByRole('region', { name: 'Jouw besluit' })).toBeNull();
    none();
  });

  it.each([
    ['failed', /Dit is mislukt/],
    ['refused', /De server weigerde/],
    ['expired', /Dit voorstel is verlopen/],
    ['cancelled', /geannuleerd/],
    ['executed', /is uitgevoerd/],
    ['executing', /voert deze wijziging uit/],
    ['iets_nieuws', /kent de status/]
  ])('%s heeft een zin en geen knop', async (state, text) => {
    await open({ state: state as Operation['state'] });
    expect(screen.getByRole('status')).toHaveTextContent(text);
    none();
  });

  it('failed noemt de reden uit de code, niet het bericht van de server', async () => {
    await open({
      state: 'failed',
      outcome: { error: { error: { code: 'auth.last_admin', message: '<b>rauw</b>', retryable: false } } }
    });
    expect(screen.getByRole('status')).toHaveTextContent('Maak eerst iemand anders beheerder.');
    expect(screen.queryByText(/rauw/)).toBeNull();
  });
});

describe('conflict en storing', () => {
  it('revisieconflict: geen akkoordknop meer, wel de uitleg', async () => {
    const server = await open({}, { on: { 'POST /management/operations/op1/approve': apiError('operation.revision_mismatch', 409) } });
    await press('Goedkeuren');
    expect(await screen.findByText(/Laat de agent het opnieuw voorbereiden/)).toBeInTheDocument();
    expect(button('Goedkeuren')).toBeNull();
    expect(button('Voorstel annuleren')).toBeInTheDocument();
    expect(server.posts()).toHaveLength(1);
  });

  it('leest de stand opnieuw als het antwoord op uitvoeren wegvalt', async () => {
    const server = await open({ state: 'approved' }, {
      on: { 'POST /management/operations/op1/execute': () => { throw new TypeError('weg'); } }
    });
    server.set('op1', { state: 'unknown' });
    await press('Nu uitvoeren');
    expect(await screen.findByText(/Het is niet zeker of dit is uitgevoerd/)).toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent('De verbinding viel weg');
    expect(button('Nu uitvoeren')).toBeNull();
  });

  it('haalt de knoppen weg als ook het lezen niet lukt', async () => {
    const server = await open({ state: 'approved' }, {
      on: { 'POST /management/operations/op1/execute': () => { throw new TypeError('weg'); } }
    });
    server.on['GET /management/operations/op1'] = () => { throw new TypeError('weg'); };
    await press('Nu uitvoeren');
    expect(await screen.findByText(/Vernieuw deze pagina voordat/)).toBeInTheDocument();
    expect(button('Nu uitvoeren')).toBeNull();
    delete server.on['GET /management/operations/op1'];
    await press('Vernieuwen');
    expect(await screen.findByRole('button', { name: 'Nu uitvoeren' })).toBeInTheDocument();
  });

  it('een onbekend of andermans voorstel geeft een zin en geen knop', async () => {
    h.client = operationsFake().client;
    render(OperationDetail, { props: { id: 'weg' } });
    expect(await screen.findByText(/Dit voorstel bestaat niet/)).toBeInTheDocument();
    expect(screen.queryAllByRole('button')).toEqual([]);
  });

  it('vraagt niets aan een server die dit niet kent', async () => {
    h.supported = false;
    const server = operationsFake({ operations: [operation('op1')] });
    h.client = server.client;
    render(OperationDetail, { props: { id: 'op1' } });
    expect(screen.getByText(/kent geen voorgestelde wijzigingen/)).toBeInTheDocument();
    await waitFor(() => expect(server.seen).toEqual([]));
  });

  it('volgt een openstaand voorstel tot het klaar is', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    const server = await open();
    server.set('op1', { state: 'expired' });
    await vi.advanceTimersByTimeAsync(5_100);
    expect(await screen.findByText(/Dit voorstel is verlopen/)).toBeInTheDocument();
    expect(button('Goedkeuren')).toBeNull();
  });
});
