import { afterEach, describe, expect, it, vi } from 'vitest';
import { assertion, attestation, CHALLENGE } from './operationsFake';
import { askPasskey, fromBase64Url, makePasskey, onSecureRoute, PasskeyError, toBase64Url } from './webauthn';

const get = vi.fn();
const create = vi.fn();
function browser(): void {
  vi.stubGlobal('PublicKeyCredential', class {});
  vi.stubGlobal('navigator', { credentials: { get, create } });
}
afterEach(() => vi.unstubAllGlobals());

describe('base64url', () => {
  it('gaat heen en terug, ook met de tekens die van base64 afwijken', () => {
    const data = new Uint8Array([251, 255, 190, 0, 1]);
    expect(toBase64Url(data.buffer)).toBe('-_--AAE');
    expect(fromBase64Url('-_--AAE')).toEqual(data);
  });
});

describe('ceremonies', () => {
  it('eist user verification, ook als de opties dat niet zeggen', async () => {
    browser();
    get.mockResolvedValue(assertion());
    await askPasskey({ challenge: CHALLENGE, allowCredentials: [{ type: 'public-key', id: 'b3Vk' }] });
    const options = get.mock.calls[0]![0].publicKey;
    expect(options.userVerification).toBe('required');
    expect(new TextDecoder().decode(options.challenge)).toBe('uitdaging');
    expect(new TextDecoder().decode(options.allowCredentials[0].id)).toBe('oud');
  });

  it('stuurt precies de velden uit het contract, niets extra', async () => {
    browser();
    get.mockResolvedValue(assertion());
    create.mockResolvedValue(attestation());
    expect(await askPasskey({ challenge: CHALLENGE })).toEqual({
      id: 'b3Vk', rawId: 'b3Vk', type: 'public-key', clientExtensionResults: {},
      response: { clientDataJSON: 'Y2xpZW50', authenticatorData: 'YXV0aA', signature: 'c2ln', userHandle: null }
    });
    expect(await makePasskey({ challenge: CHALLENGE, user: { id: 'bWU' } })).toEqual({
      id: 'bmlldXc', rawId: 'bmlldXc', type: 'public-key', clientExtensionResults: {},
      response: { clientDataJSON: 'Y2xpZW50', attestationObject: 'YXR0', transports: ['internal'] }
    });
  });

  it('geeft de browser de bestaande passkeys mee, zodat hij geen tweede maakt', async () => {
    browser();
    create.mockClear().mockResolvedValue(attestation());
    await makePasskey({ challenge: CHALLENGE, user: { id: 'bWU' }, excludeCredentials: [{ type: 'public-key', id: 'b3Vk' }] });
    const [known] = create.mock.calls[0]![0].publicKey.excludeCredentials;
    expect(new TextDecoder().decode(known.id)).toBe('oud');
  });

  it.each([['NotAllowedError', 'cancelled'], ['InvalidStateError', 'duplicate'], ['SecurityError', 'failed']])(
    'vertaalt %s naar %s',
    async (name, reason) => {
      browser();
      get.mockRejectedValue(new DOMException('x', name));
      await expect(askPasskey({ challenge: CHALLENGE })).rejects.toEqual(
        expect.objectContaining({ reason, constructor: PasskeyError })
      );
    }
  );

  it('zegt het als de browser geen passkeys kent', async () => {
    vi.stubGlobal('PublicKeyCredential', undefined);
    await expect(askPasskey({ challenge: CHALLENGE })).rejects.toMatchObject({ reason: 'unsupported' });
  });
});

describe('veilige route', () => {
  it.each([
    ['https:', true, true],
    ['http:', false, false],
    // Localhost: een veilige context voor de browser, geen HTTPS voor het contract.
    ['http:', true, false]
  ])('%s met isSecureContext %s geeft %s', (protocol, isSecureContext, expected) => {
    vi.stubGlobal('location', { protocol });
    vi.stubGlobal('window', { isSecureContext });
    expect(onSecureRoute()).toBe(expected);
  });
});
