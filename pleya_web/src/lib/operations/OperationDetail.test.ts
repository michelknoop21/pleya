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
/** Voorbij de wachttijd waarin een net verschenen vervolgknop nog niets doet. */
const settle = () => vi.advanceTimersByTimeAsync(2_100);
const APPROVE = 'POST /management/operations/op1/approve';
const EXECUTE = 'POST /management/operations/op1/execute';
async function runNow() {
  await screen.findByRole('button', { name: 'Nu uitvoeren' });
  await settle();
  await press('Nu uitvoeren');
}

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
    summary: 'Verwijder de bibliotheek Films.',
    resources: [{ kind: 'library', id: 'lib-1', label: 'Films' }],
    reversible: false,
    loses: 'De bibliotheek en haar catalogus verdwijnen.'
  }
};

beforeEach(() => {
  vi.useFakeTimers({ shouldAdvanceTime: true });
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
    expect(screen.getByRole('heading', { level: 2, name: /^Wijzig de afspeellijst ?“Zomer”\.$/ })).toBeInTheDocument();
    const row = within(screen.getByRole('table', { name: 'Wat er verandert' })).getAllByRole('row')[1]!;
    expect(row).toHaveTextContent(/Naam.*title.*huidige waarde niet bekend.*“Winter”/);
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
    expect(screen.getByRole('heading', { level: 2, name: `“${evil}”` })).toBeInTheDocument();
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
    expect(screen.getAllByRole('status')[0]).toHaveFocus();
    await runNow();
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

  it.each([
    ['een dubbele klik', async () => { await userEvent.dblClick(screen.getByRole('button', { name: 'Goedkeuren' })); }],
    ['een ingedrukte Enter', async () => {
      screen.getByRole('button', { name: 'Goedkeuren' }).focus();
      await userEvent.keyboard('{Enter>5/}');
    }]
  ])('voert na %s niets uit, ook niet als het akkoord direct terug is', async (_name, gesture) => {
    const server = await open();
    await gesture();
    const run = await screen.findByRole('button', { name: 'Nu uitvoeren' });
    expect(run).toHaveAttribute('aria-disabled', 'true');
    expect(run).toHaveAccessibleDescription('Uitvoeren kan over een ogenblik.');
    // De tweede klik op precies de knop die net verscheen.
    for (let i = 0; i < 3; i += 1) { await userEvent.click(run); await vi.advanceTimersByTimeAsync(200); }
    expect(server.posts()).toEqual([APPROVE]);
    await settle();
    expect(run).toHaveAttribute('aria-disabled', 'false');
    expect(screen.getByText('Je kunt dit nu uitvoeren.')).toHaveAttribute('role', 'status');
    await userEvent.click(run);
    expect(await screen.findByText('Deze wijziging is uitgevoerd.')).toBeInTheDocument();
    expect(server.posts()).toEqual([APPROVE, EXECUTE]);
  });

  it('wacht ook als een al goedgekeurd voorstel net is geopend, en een verversing begint niet opnieuw', async () => {
    const server = await open({ state: 'approved' });
    await press('Nu uitvoeren');
    expect(server.posts()).toEqual([]);
    await settle();
    // De verversing van na vijf seconden zet een nieuw object neer met dezelfde stand.
    const reads = () => server.seen.filter((r) => r.method === 'GET').length;
    const before = reads();
    while (reads() === before) await vi.advanceTimersByTimeAsync(100);
    await vi.advanceTimersByTimeAsync(200);
    expect(button('Nu uitvoeren')).toHaveAttribute('aria-disabled', 'false');
  });

  it('een ingedrukte Enter op een knop klikt niet door', async () => {
    const server = await open({ state: 'approved' });
    await settle();
    const run = screen.getByRole('button', { name: 'Nu uitvoeren' });
    const held = new KeyboardEvent('keydown', { key: 'Enter', repeat: true, bubbles: true, cancelable: true });
    run.dispatchEvent(held);
    expect(held.defaultPrevented).toBe(true);
    const fresh = new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true });
    run.dispatchEvent(fresh);
    expect(fresh.defaultPrevented).toBe(false);
    expect(server.posts()).toEqual([]);
  });

  it('a2: een dubbele klik loopt niet door de bevestiging heen, en daarna niet door naar uitvoeren', async () => {
    const server = await open({ class: 'a2' });
    await userEvent.dblClick(screen.getByRole('button', { name: 'Goedkeuren' }));
    const dialog = await screen.findByRole('dialog');
    const confirm = within(dialog).getByRole('button', { name: 'Goedkeuren' });
    expect(confirm).toBeDisabled();
    expect(within(dialog).getByRole('status')).toHaveTextContent('Goedkeuren kan over een ogenblik.');
    await userEvent.click(confirm);
    expect(server.posts()).toEqual([]);
    await settle();
    await userEvent.dblClick(confirm);
    await userEvent.click(await screen.findByRole('button', { name: 'Nu uitvoeren' }));
    expect(server.posts()).toEqual([APPROVE]);
  });

  it('a2: sluit de knop in de bevestiging als het voorstel intussen vervalt', async () => {
    const server = await open({ class: 'a2' });
    await press('Goedkeuren');
    const dialog = await screen.findByRole('dialog');
    await settle();
    expect(within(dialog).getByRole('button', { name: 'Goedkeuren' })).toBeEnabled();
    server.set('op1', { state: 'expired' });
    await vi.advanceTimersByTimeAsync(5_100);
    expect(within(dialog).getByRole('button', { name: 'Goedkeuren' })).toBeDisabled();
    expect(server.posts()).toEqual([]);
  });

  it('a2: een opnieuw geopende bevestiging wacht opnieuw', async () => {
    const server = await open({ class: 'a2' });
    await press('Goedkeuren');
    await settle();
    await press('Terug');
    await press('Goedkeuren');
    const confirm = within(await screen.findByRole('dialog')).getByRole('button', { name: 'Goedkeuren' });
    expect(confirm).toBeDisabled();
    await userEvent.click(confirm);
    expect(server.posts()).toEqual([]);
  });

  it('a2: sluit de knop in de bevestiging als er intussen een ingekorte waarde staat', async () => {
    const server = await open({ class: 'a2' });
    await press('Goedkeuren');
    const dialog = await screen.findByRole('dialog');
    await settle();
    expect(within(dialog).getByRole('button', { name: 'Goedkeuren' })).toBeEnabled();
    server.set('op1', { preview: { summary: 'x', resources: [], reversible: true, changes: [{ field: 'summary', to: 'a'.repeat(500) }] } });
    await vi.advanceTimersByTimeAsync(5_100);
    expect(within(dialog).getByRole('button', { name: 'Goedkeuren' })).toBeDisabled();
    expect(within(dialog).getByRole('status')).toHaveTextContent(/Klap eerst alles uit/);
  });

  it('een lezing van voor het akkoord zet de stand niet terug', async () => {
    const old = json(operation('op1'));
    let late: (r: Response) => void = () => {};
    const server = await open();
    server.on['GET /management/operations/op1'] = () => new Promise((r) => (late = r));
    await vi.advanceTimersByTimeAsync(5_100);
    await press('Goedkeuren');
    await screen.findByRole('button', { name: 'Nu uitvoeren' });
    late(old);
    await vi.advanceTimersByTimeAsync(50);
    expect(button('Goedkeuren')).toBeNull();
    expect(button('Nu uitvoeren')).toBeInTheDocument();
  });

  it('geeft geen akkoordknop zonder revisie', async () => {
    await open({ preview_revision: '' });
    expect(button('Goedkeuren')).toBeNull();
  });

  it('a2: noemt wat verdwijnt en stuurt niets voor de bevestiging', async () => {
    const server = await open({
      class: 'a2',
      preview: { summary: 'Afspeellijst verwijderen.', resources: [], reversible: false, loses: 'De afspeellijst en 12 plekken.' }
    });
    await press('Goedkeuren');
    const dialog = await screen.findByRole('dialog', { name: 'Dit goedkeuren?' });
    expect(dialog).toHaveTextContent('De afspeellijst en 12 plekken.');
    expect(within(dialog).getByRole('button', { name: 'Terug' })).toHaveFocus();
    await userEvent.keyboard('{Escape}');
    expect(server.posts()).toEqual([]);
    await press('Goedkeuren');
    await screen.findByRole('dialog');
    await settle();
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

describe('alles in beeld voor het akkoord', () => {
  const lib = (n: number) => ({ kind: 'library' as const, id: `lib-${n}`, label: `Bibliotheek ${n}` });
  const rights = (count: number, high: number[]) =>
    Array.from({ length: count }, (_, n) => ({ library_id: `lib-${n}`, permission: high.includes(n) ? 'manage' : 'view' }));
  const change = (field: string, to: unknown, resources: Operation['preview']['resources'] = []): Partial<Operation> => ({
    preview: { summary: 'Vervang de bibliotheekrechten van Sanne.', reversible: true, resources, changes: [{ field, to }] }
  });

  it('houdt goedkeuren tegen zolang een waarde is ingekort', async () => {
    const server = await open(change('summary', `${'a'.repeat(500)}EINDE`));
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'true');
    expect(button('Goedkeuren')).toHaveAccessibleDescription(/Klap eerst alles uit/);
    await press('Goedkeuren');
    expect(server.posts()).toEqual([]);
    await press('Alles tonen');
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'false');
    await press('Minder tonen');
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'true');
    await press('Alles tonen');
    await press('Goedkeuren');
    await waitFor(() => expect(server.posts()).toEqual([APPROVE]));
  });

  it('noemt de bibliotheek en zet rechten boven kijken vooraan, waar de agent ze ook zette', async () => {
    await open(change('permissions', rights(9, [7, 8]), [{ kind: 'user', id: OTHER, label: 'Sanne' }, ...Array.from({ length: 8 }, (_, n) => lib(n))]));
    const items = within(screen.getByRole('table')).getAllByRole('listitem');
    expect(items).toHaveLength(9);
    expect(items[0]).toHaveTextContent(/Beheren.*“Bibliotheek 7”.*lib-7/);
    expect(items[0]!.querySelector('.pill--warn')).not.toBeNull();
    expect(items[1]).toHaveTextContent(/Beheren.*naam niet bekend.*lib-8/);
    expect(items[2]).toHaveTextContent(/Kijken.*“Bibliotheek 0”/);
    expect(items[2]!.querySelector('.pill')).toBeNull();
    // Wat al bij naam in de tabel staat, staat er niet nog eens onder.
    const about = screen.getByRole('heading', { name: 'Waar het over gaat' }).closest('section')!;
    expect(within(about).getAllByRole('listitem')).toHaveLength(1);
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'false');
  });

  it('kort een lange lijst in en telt die als niet gezien', async () => {
    await open(change('item_ids', Array.from({ length: 30 }, (_, n) => `it-${n}`), [{ kind: 'item', id: 'it-29', label: 'Alien' }]));
    expect(screen.queryByText('Alien')).toBeNull();
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'true');
    await press('Alle 30 tonen');
    expect(screen.getByText('Alien')).toBeInTheDocument();
    expect(button('Goedkeuren')).toHaveAttribute('aria-disabled', 'false');
  });

  it('toont een onverwacht recht en een onbekende vorm zoals ze zijn', async () => {
    await open({ preview: { summary: 'x', resources: [], reversible: true, changes: [
      { field: 'permissions', to: [{ library_id: 'l1', permission: 'alles' }] },
      { field: 'permissions', to: [{ library_id: 'l1', permission: 'view', extra: true }] },
      { field: 'iets_nieuws', to: 'x' }
    ] } });
    const rows = within(screen.getByRole('table')).getAllByRole('row');
    expect(rows[1]!.querySelector('.pill--warn')).toHaveTextContent('alles');
    expect(rows[2]).toHaveTextContent('"extra": true');
    expect(within(rows[3]!).getByRole('rowheader')).toHaveTextContent(/^iets_nieuws$/);
  });

  it('zegt bij een regel die verdwijnt wanneer en op welk toestel', async () => {
    await open({ preview: { summary: 'x', resources: [], reversible: false, changes: [
      { field: 'history_id', from: { ended_at: '2024-03-02T20:15:00Z', device_name: 'Woonkamer' }, to: null }
    ] } });
    const row = within(screen.getByRole('table')).getAllByRole('row')[1]!;
    expect(row).toHaveTextContent(/Regel uit de geschiedenis.*2 mrt.*op “Woonkamer”.*geen waarde/);
  });

  it('verzwijgt geen veld van een regel dat deze pagina niet kent', async () => {
    await open({ preview: { summary: 'x', resources: [], reversible: false, changes: [
      { field: 'history_id', from: { ended_at: '2024-03-02T20:15:00Z', aantal: 40 }, to: null }
    ] } });
    expect(within(screen.getByRole('table')).getAllByRole('row')[1]!).toHaveTextContent('"aantal": 40');
  });
});

describe('namen apart van de tekst van Pleya', () => {
  it('houdt een naam die op een mededeling lijkt binnen zijn aanhalingstekens', async () => {
    const label = 'Test (leeg). Er verdwijnt verder niets';
    await open({ preview: { summary: `Verwijder de afspeellijst ${label}.`, resources: [{ kind: 'playlist', id: 'p', label }], reversible: false } });
    expect(screen.getByRole('heading', { level: 2, name: /^Verwijder de afspeellijst ?“Test \(leeg\)\. Er verdwijnt verder niets”\.$/ })).toBeInTheDocument();
    expect(document.querySelector('#ops-what .name')).toHaveTextContent(`“${label}”`);
  });

  it('markeert twee namen, de langste eerst', async () => {
    await open({ preview: { summary: 'Haal Alien 3 weg uit de collectie Alien.', reversible: true, resources: [
      { kind: 'collection', id: 'c', label: 'Alien' }, { kind: 'item', id: 'i', label: 'Alien 3' }
    ] } });
    expect(document.getElementById('ops-what')!.textContent).toBe('Haal “Alien 3” weg uit de collectie “Alien”.');
  });
  it('markeert geen vast woord van de server', async () => {
    await open({ preview: { summary: 'Wis je hele kijkgeschiedenis.', reversible: false, resources: [{ kind: 'history', id: ME, label: 'kijkgeschiedenis' }] } });
    expect(document.getElementById('ops-what')!.textContent).toBe('Wis je hele kijkgeschiedenis.');
  });

  it('zet tekst tussen aanhalingstekens en een woord van Pleya niet', async () => {
    await open({ preview: { summary: 'x', resources: [], reversible: true, changes: [{ field: 'a', from: true, to: 'ja' }, { field: 'b', from: null, to: 'geen waarde' }] } });
    const rows = within(screen.getByRole('table')).getAllByRole('row');
    const cells = (n: number) => within(rows[n]!).getAllByRole('cell').map((c) => c.textContent?.replace(/^(Van|Naar)/, '').trim());
    expect(cells(1)).toEqual(['ja', '“ja”']);
    expect(cells(2)).toEqual(['geen waarde', '“geen waarde”']);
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

  it('voert na de passkey niet meteen uit', async () => {
    const server = await open(heavy, { passkeys: [passkey('pk1', 'Mac')] });
    await userEvent.dblClick(screen.getByRole('button', { name: 'Goedkeuren met passkey' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Nu uitvoeren' }));
    expect(server.posts()).toEqual([`${APPROVE}/options`, APPROVE]);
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
    expect(screen.getAllByRole('status')[0]).toHaveTextContent('Het is niet zeker of dit is uitgevoerd. Controleer het zelf');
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
    expect(screen.getAllByRole('status')[0]).toHaveTextContent(text);
    none();
  });

  it('failed noemt de reden uit de code, niet het bericht van de server', async () => {
    await open({
      state: 'failed',
      outcome: { error: { error: { code: 'auth.last_admin', message: '<b>rauw</b>', retryable: false } } }
    });
    expect(screen.getAllByRole('status')[0]).toHaveTextContent('Maak eerst iemand anders beheerder.');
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

  it('zegt bij een tweede tabblad dat het al is goedgekeurd, niet dat het klaar is', async () => {
    const server = await open({}, { on: { [APPROVE]: apiError('operation.already_finished', 409) } });
    server.set('op1', { state: 'approved' });
    await press('Goedkeuren');
    expect(await screen.findByRole('alert')).toHaveTextContent('Dit voorstel was al goedgekeurd');
    expect(screen.queryByText(/al afgehandeld/)).toBeNull();
    expect(button('Nu uitvoeren')).toBeInTheDocument();
  });

  it('zegt dat het is afgehandeld als het dat echt is', async () => {
    const server = await open({}, { on: { [APPROVE]: apiError('operation.already_finished', 409) } });
    server.set('op1', { state: 'cancelled' });
    await press('Goedkeuren');
    expect(await screen.findByRole('alert')).toHaveTextContent('al afgehandeld');
  });

  it('haalt een voorstel uit beeld zodra je het niet meer mag zien', async () => {
    const server = await open();
    server.on['GET /management/operations/op1'] = apiError('operation.not_found', 404);
    await vi.advanceTimersByTimeAsync(5_100);
    expect(await screen.findByText(/Dit voorstel bestaat niet/)).toBeInTheDocument();
    expect(document.getElementById('ops-what')).toBeNull();
    expect(screen.queryAllByRole('button')).toEqual([]);
  });

  it('leest de stand opnieuw als het antwoord op uitvoeren wegvalt', async () => {
    const server = await open({ state: 'approved' }, {
      on: { 'POST /management/operations/op1/execute': () => { throw new TypeError('weg'); } }
    });
    server.set('op1', { state: 'unknown' });
    await runNow();
    expect(await screen.findByText(/Het is niet zeker of dit is uitgevoerd/)).toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent('De verbinding viel weg');
    expect(button('Nu uitvoeren')).toBeNull();
  });

  it('haalt de knoppen weg als ook het lezen niet lukt', async () => {
    const server = await open({ state: 'approved' }, {
      on: { 'POST /management/operations/op1/execute': () => { throw new TypeError('weg'); } }
    });
    server.on['GET /management/operations/op1'] = () => { throw new TypeError('weg'); };
    await runNow();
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
    const server = await open();
    server.set('op1', { state: 'expired' });
    await vi.advanceTimersByTimeAsync(5_100);
    expect(await screen.findByText(/Dit voorstel is verlopen/)).toBeInTheDocument();
    expect(button('Goedkeuren')).toBeNull();
  });
});
