import { render, screen, waitFor, within } from '@testing-library/svelte';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { setLocale } from '../i18n';
import { apiError, assertion, attestation, operationsFake, passkey, type OperationsFakeOptions } from './operationsFake';

const h = vi.hoisted(() => ({ client: null as unknown, secure: true }));
vi.mock('../stores/session.svelte', () => ({
  session: {
    get client() { return h.client; },
    get capabilities() { return { management_operations: true }; }
  }
}));
vi.mock('./webauthn', async (original) => ({
  ...(await original<typeof import('./webauthn')>()),
  onSecureRoute: () => h.secure
}));
import PasskeysPage from './PasskeysPage.svelte';

const get = vi.fn();
const create = vi.fn();
const PATH = 'POST /auth/webauthn/registration';

async function open(options: OperationsFakeOptions = {}) {
  const server = operationsFake(options);
  h.client = server.client;
  render(PasskeysPage);
  await screen.findByRole('heading', { name: 'Jouw passkeys' });
  return server;
}
async function fill(name = 'Mac', password = 'geheim wachtwoord') {
  await userEvent.type(screen.getByLabelText('Naam'), name);
  await userEvent.type(screen.getByLabelText('Je wachtwoord'), password);
  await userEvent.click(screen.getByRole('button', { name: 'Doorgaan' }));
}

beforeEach(() => {
  setLocale('nl');
  h.secure = true;
  get.mockReset().mockResolvedValue(assertion());
  create.mockReset().mockResolvedValue(attestation());
  vi.stubGlobal('PublicKeyCredential', class {});
  Object.defineProperty(navigator, 'credentials', { configurable: true, value: { get, create } });
});
afterEach(() => { setLocale('en'); vi.unstubAllGlobals(); });

describe('passkeys', () => {
  it('registreert de eerste met naam en wachtwoord', async () => {
    const server = await open();
    await fill();
    expect(await screen.findByText('Mac is toegevoegd.')).toBeInTheDocument();
    expect(await screen.findByRole('button', { name: 'Mac verwijderen' })).toBeInTheDocument();
    expect(server.sent(`${PATH}/options`)?.body).toEqual({ password: 'geheim wachtwoord' });
    expect(server.sent(PATH)?.body).toEqual({ name: 'Mac', credential: expect.objectContaining({ id: 'bmlldXc' }) });
    expect(get).not.toHaveBeenCalled();
    expect(screen.getByLabelText('Je wachtwoord')).toHaveValue('');
  });

  it('vraagt voor een tweede eerst de bestaande, en maakt de nieuwe pas na een eigen klik', async () => {
    const server = await open({ passkeys: [passkey('pk1', 'iPhone')] });
    await fill();
    const next = await screen.findByRole('button', { name: 'Nieuwe passkey maken' });
    expect(next).toHaveFocus();
    expect(create).not.toHaveBeenCalled();
    await userEvent.click(next);
    await screen.findByText('Mac is toegevoegd.');
    expect(server.sent(PATH)?.body).toMatchObject({ confirmation: { id: 'b3Vk' }, credential: { id: 'bmlldXc' } });
  });

  it('noemt lege velden en een fout wachtwoord bij het veld, met één poging naar de server', async () => {
    const server = await open({ on: { [`${PATH}/options`]: apiError('auth.invalid_credentials', 401) } });
    await userEvent.click(screen.getByRole('button', { name: 'Doorgaan' }));
    expect(screen.getAllByText('Vul dit in.')).toHaveLength(2);
    expect(server.posts()).toEqual([]);
    await fill();
    expect(await screen.findByText('Dit wachtwoord klopt niet.')).toBeInTheDocument();
    expect(server.posts()).toEqual([`${PATH}/options`]);
  });

  it('bewaart niets als de browser de vraag sluit, en laat opnieuw beginnen', async () => {
    create.mockRejectedValue(new DOMException('x', 'NotAllowedError'));
    const server = await open();
    await fill();
    expect(await screen.findByRole('alert')).toHaveTextContent('Er is niets goedgekeurd of bewaard');
    expect(server.posts()).toEqual([`${PATH}/options`]);
    expect(screen.getByRole('button', { name: 'Doorgaan' })).toBeInTheDocument();
  });

  it('zonder HTTPS: geen formulier, wel de lijst en verwijderen', async () => {
    h.secure = false;
    await open({ passkeys: [passkey('pk1', 'iPhone')] });
    expect(screen.getByText('Kan niet via deze verbinding.')).toBeInTheDocument();
    expect(screen.queryByLabelText('Naam')).toBeNull();
    expect(screen.getByRole('button', { name: 'iPhone verwijderen' })).toBeInTheDocument();
  });

  it('verwijdert na het wachtwoord, ook de laatste, en zegt dat inloggen blijft werken', async () => {
    const server = await open({ passkeys: [passkey('pk1', 'iPhone')] });
    await userEvent.click(screen.getByRole('button', { name: 'iPhone verwijderen' }));
    const dialog = await screen.findByRole('dialog', { name: 'iPhone verwijderen?' });
    expect(dialog).toHaveTextContent('Je kunt gewoon blijven inloggen.');
    const confirm = within(dialog).getByRole('button', { name: 'Verwijderen' });
    await userEvent.click(confirm);
    expect(server.posts()).toEqual([]);
    await userEvent.type(within(dialog).getByLabelText('Je wachtwoord'), 'geheim');
    await userEvent.click(confirm);
    expect(await screen.findByText('iPhone is verwijderd.')).toBeInTheDocument();
    expect(server.sent('DELETE /auth/webauthn/credentials/pk1')?.body).toEqual({ password: 'geheim' });
    expect(screen.getByText('Je hebt nog geen passkeys.')).toBeInTheDocument();
  });

  it('houdt de dialoog open bij een fout wachtwoord', async () => {
    const server = await open({
      passkeys: [passkey('pk1', 'iPhone')],
      on: { 'DELETE /auth/webauthn/credentials/pk1': apiError('auth.invalid_credentials', 401) }
    });
    await userEvent.click(screen.getByRole('button', { name: 'iPhone verwijderen' }));
    const dialog = await screen.findByRole('dialog');
    await userEvent.type(within(dialog).getByLabelText('Je wachtwoord'), 'fout');
    await userEvent.click(within(dialog).getByRole('button', { name: 'Verwijderen' }));
    expect(await within(dialog).findByText('Dit wachtwoord klopt niet.')).toBeInTheDocument();
    await waitFor(() => expect(server.posts()).toHaveLength(1));
  });

  it('waarschuwt bij een verdachte passkey en toont een naam met HTML als tekst', async () => {
    await open({ passkeys: [passkey('pk1', '<b>x</b>', { suspect: true })] });
    expect(screen.getByText('<b>x</b>')).toBeInTheDocument();
    expect(screen.getByText(/mogelijke kopie/)).toBeInTheDocument();
  });
});
