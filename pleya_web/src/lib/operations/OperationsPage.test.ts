import { render, screen, waitFor, within } from '@testing-library/svelte';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { setLocale } from '../i18n';
import { apiError, json, ME, operation, operationsFake, OTHER } from './operationsFake';

// Reactief, zodat een andere sessie of rol de pagina bereikt zoals in de app.
const h = await vi.hoisted(async () => {
  const { reactiveSession } = await import('./sessionFake.svelte');
  return reactiveSession();
});
vi.mock('../stores/session.svelte', () => ({
  session: {
    get client() { return h.client; },
    get me() { return { id: 'user-me-00000001' }; },
    get canAdminister() { return h.admin; },
    get capabilities() { return { management_operations: h.supported }; }
  }
}));
import OperationsPage from './OperationsPage.svelte';

beforeEach(() => { setLocale('nl'); h.admin = false; h.supported = true; });
afterEach(() => setLocale('en'));

const section = (name: string) => screen.getByRole('heading', { level: 2, name }).closest('section')!;

describe('lijst met voorstellen', () => {
  it('zet openstaande en recente voorstellen apart, met status en herkomst', async () => {
    h.client = operationsFake({ operations: [operation('op1'), operation('op2', { state: 'executed', actor: { user_id: ME, via: 'session' } })] }).client;
    render(OperationsPage);
    const link = await screen.findByRole('link', { name: /wacht op akkoord/ });
    expect(link).toHaveAttribute('href', '/server/approvals/op1');
    expect(link).toHaveTextContent('jij, agent via MCP');
    expect(section('Openstaand')).toContainElement(link);
    expect(within(section('Recent')).getByRole('link')).toHaveTextContent('jij, ingelogde sessie');
  });

  it('vraagt als lid geen gebruikerslijst op', async () => {
    const server = operationsFake({ operations: [operation('op1')] });
    h.client = server.client;
    render(OperationsPage);
    await screen.findByRole('link', { name: /wacht op akkoord/ });
    expect(server.seen.some((r) => r.path === '/users')).toBe(false);
  });

  it('toont HTML en een omgekeerde naam in de lijst als tekst, zonder knop in de link', async () => {
    h.client = operationsFake({
      operations: [operation('op1', { preview: { summary: `<b>x</b>\u202E${'a'.repeat(400)}`, resources: [], reversible: true } })]
    }).client;
    render(OperationsPage);
    const link = await screen.findByRole('link', { name: /wacht op akkoord/ });
    expect(link).toHaveTextContent('<b>x</b>');
    expect(link).toHaveTextContent('U+202E');
    expect(link.querySelector('b, button')).toBeNull();
  });

  it('markeert een voorstel met verborgen inhoud, met naam voor een beheerder', async () => {
    h.admin = true;
    h.client = operationsFake({
      operations: [operation('op1', { actor: { user_id: OTHER, via: 'mcp' }, preview: { summary: 'Voorbereide operation x.', resources: [], reversible: true, redacted: true } })]
    }).client;
    render(OperationsPage);
    expect(await screen.findByText(/Sanne, agent via MCP/)).toHaveTextContent('inhoud verborgen');
  });

  it('haalt oudere voorstellen op met de cursor', async () => {
    const server = operationsFake({ operations: [operation('op1')], next: 'c2' });
    h.client = server.client;
    render(OperationsPage);
    await screen.findByRole('link', { name: /wacht op akkoord/ });
    server.on['GET /management/operations'] = json({ items: [operation('op9', { state: 'expired' })], next_cursor: null });
    await userEvent.click(screen.getByRole('button', { name: 'Oudere tonen' }));
    expect(await screen.findByRole('link', { name: /verlopen/ })).toHaveAttribute('href', '/server/approvals/op9');
    expect(server.seen.at(-1)?.path).toBe('/management/operations?cursor=c2');
    expect(screen.queryByRole('button', { name: 'Oudere tonen' })).toBeNull();
  });

  it('noemt de klasse, zodat een ingrijpend voorstel opvalt tussen de andere', async () => {
    h.client = operationsFake({ operations: [operation('op1'), operation('op2', { class: 'c' }), operation('op3', { class: 'z' as never })] }).client;
    render(OperationsPage);
    const links = within((await screen.findAllByRole('list'))[0]!).getAllByRole('link');
    expect(links[0]).toHaveTextContent('eigen account · jij');
    expect(links[1]).toHaveTextContent('ingrijpend beheer · jij');
    expect(links[2]).toHaveTextContent('onbekend soort wijziging');
  });

  it('zet een naam in de rij tussen aanhalingstekens', async () => {
    h.client = operationsFake({ operations: [operation('op1')] }).client;
    render(OperationsPage);
    expect(await screen.findByRole('link', { name: /wacht op akkoord/ })).toHaveTextContent('Wijzig de afspeellijst “Zomer”.');
  });

  describe('verversen', () => {
    beforeEach(() => vi.useFakeTimers({ shouldAdvanceTime: true }));
    afterEach(() => vi.useRealTimers());

    async function twoPages() {
      const server = operationsFake({ operations: [operation('op1')], next: 'c2' });
      h.client = server.client;
      let old = operation('op9');
      const answer = () => {
        const second = server.seen.at(-1)!.path.includes('cursor=c2');
        return json(second ? { items: [old], next_cursor: null } : { items: [operation('op1')], next_cursor: 'c2' });
      };
      server.on['GET /management/operations'] = answer;
      render(OperationsPage);
      await userEvent.click(await screen.findByRole('button', { name: 'Oudere tonen' }));
      await waitFor(() => expect(screen.getAllByRole('link', { name: /wacht op akkoord/ })).toHaveLength(2));
      return { server, set: (op: typeof old) => (old = op) };
    }

    it('werkt ook een rij van een oudere bladzijde bij', async () => {
      const { set } = await twoPages();
      set(operation('op9', { state: 'expired' }));
      await vi.advanceTimersByTimeAsync(15_100);
      expect(await screen.findByRole('link', { name: /verlopen/ })).toHaveAttribute('href', '/server/approvals/op9');
    });

    it('laat rijen los die de server niet meer geeft', async () => {
      const { server } = await twoPages();
      server.on['GET /management/operations'] = () => json({ items: [operation('op1')], next_cursor: null });
      await vi.advanceTimersByTimeAsync(15_100);
      await waitFor(() => expect(screen.getAllByRole('link', { name: /wacht op akkoord/ })).toHaveLength(1));
    });

    it('begint bij een andere rol schoon, zonder rijen van een ander in beeld', async () => {
      h.admin = true;
      const server = operationsFake({ operations: [operation('op1', { actor: { user_id: OTHER, via: 'mcp' } })] });
      h.client = server.client;
      render(OperationsPage);
      await screen.findByRole('link', { name: /wacht op akkoord/ });
      server.on['GET /management/operations'] = () => new Promise(() => {});
      h.admin = false;
      await waitFor(() => expect(screen.queryByRole('link', { name: /wacht op akkoord/ })).toBeNull());
    });

    it('laat een oudere bladzijde vallen die nog met de vorige rol gevraagd is', async () => {
      h.admin = true;
      const server = operationsFake({ operations: [operation('op1')], next: 'c2' });
      h.client = server.client;
      render(OperationsPage);
      const older = await screen.findByRole('button', { name: 'Oudere tonen' });
      let answer: (r: Response) => void = () => {};
      server.on['GET /management/operations'] = () => new Promise((r) => (answer = r));
      await userEvent.click(older);
      const late = answer;
      server.on['GET /management/operations'] = json({ items: [operation('op1')], next_cursor: null });
      h.admin = false;
      await waitFor(() => expect(screen.getAllByRole('link', { name: /wacht op akkoord/ })).toHaveLength(1));
      late(json({ items: [operation('op9', { state: 'expired', actor: { user_id: OTHER, via: 'mcp' } })], next_cursor: null }));
      await vi.advanceTimersByTimeAsync(200);
      expect(screen.queryByRole('link', { name: /verlopen/ })).toBeNull();
    });

    it('een verversing die al liep haalt een net geladen bladzijde niet weg', async () => {
      const server = operationsFake({ operations: [operation('op1')], next: 'c2' });
      h.client = server.client;
      render(OperationsPage);
      const older = await screen.findByRole('button', { name: 'Oudere tonen' });
      let answer: (r: Response) => void = () => {};
      server.on['GET /management/operations'] = () => new Promise((r) => (answer = r));
      const reads = server.seen.length;
      await vi.advanceTimersByTimeAsync(15_100);
      expect(server.seen).toHaveLength(reads + 1);
      const late = answer;
      server.on['GET /management/operations'] = json({ items: [operation('op9', { state: 'expired' })], next_cursor: null });
      await userEvent.click(older);
      await screen.findByRole('link', { name: /verlopen/ });
      late(json({ items: [operation('op1')], next_cursor: 'c2' }));
      await vi.advanceTimersByTimeAsync(200);
      expect(screen.getByRole('link', { name: /verlopen/ })).toBeInTheDocument();
    });

    it('begint bij een nieuwe sessie schoon, ook als de nieuwe lijst niet te lezen is', async () => {
      const server = operationsFake({ operations: [operation('op1')] });
      h.client = server.client;
      render(OperationsPage);
      await screen.findByRole('link', { name: /wacht op akkoord/ });
      const next = operationsFake();
      next.on['GET /management/operations'] = apiError('internal', 500);
      h.client = next.client;
      await waitFor(() => expect(screen.queryByRole('link', { name: /wacht op akkoord/ })).toBeNull());
    });
  });

  it('legt een lege lijst uit, en vraagt niets aan een server zonder deze functie', async () => {
    h.client = operationsFake().client;
    const { unmount } = render(OperationsPage);
    expect(await screen.findByText('Geen voorgestelde wijzigingen')).toBeInTheDocument();
    unmount();
    h.supported = false;
    const server = operationsFake();
    h.client = server.client;
    render(OperationsPage);
    expect(screen.getByText(/kent geen voorgestelde wijzigingen/)).toBeInTheDocument();
    expect(server.seen).toEqual([]);
  });
});
