import { render, screen, within } from '@testing-library/svelte';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { setLocale } from '../i18n';
import { json, ME, operation, operationsFake, OTHER } from './operationsFake';

const h = vi.hoisted(() => ({ client: null as unknown, admin: false, supported: true }));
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
