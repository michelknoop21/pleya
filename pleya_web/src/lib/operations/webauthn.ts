/**
 * De browserkant van WebAuthn (W3C Web Authentication Level 2): opties uit JSON
 * met base64url omzetten naar buffers, de ceremonie draaien, en het resultaat
 * terug naar precies de velden die het contract toelaat.
 *
 * `PublicKeyCredential.parseRequestOptionsFromJSON` en `toJSON()` doen hetzelfde,
 * maar ontbreken in oudere Safari-versies, en `toJSON()` mag velden toevoegen
 * die het gesloten aanvraagschema weigert. Eén eigen omzetting geeft één pad.
 */
import type { WebAuthnAssertion, WebAuthnAttestation } from '../api/operations';

export type PasskeyFailure = 'unsupported' | 'cancelled' | 'duplicate' | 'failed';

export class PasskeyError extends Error {
  readonly reason: PasskeyFailure;
  constructor(reason: PasskeyFailure) {
    super(reason);
    this.name = 'PasskeyError';
    this.reason = reason;
  }
}

/**
 * Of deze pagina over HTTPS open staat. Localhost is voor de browser een veilige
 * context, maar het contract telt het niet als HTTPS-route (hoofdstuk 6). De
 * server controleert het zelf nog eens.
 */
export function onSecureRoute(): boolean {
  return window.isSecureContext && location.protocol === 'https:';
}

export function passkeysSupported(): boolean {
  return typeof PublicKeyCredential !== 'undefined' && Boolean(navigator.credentials);
}

export function fromBase64Url(value: string): Uint8Array<ArrayBuffer> {
  const binary = atob(value.replace(/-/g, '+').replace(/_/g, '/'));
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) out[i] = binary.charCodeAt(i);
  return out;
}

export function toBase64Url(buffer: ArrayBuffer): string {
  let binary = '';
  for (const byte of new Uint8Array(buffer)) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

type Json = Record<string, unknown>;
type DescriptorJson = { id: string; type: 'public-key'; transports?: AuthenticatorTransport[] };

const descriptors = (list: unknown): PublicKeyCredentialDescriptor[] =>
  ((list ?? []) as DescriptorJson[]).map((d) => ({ ...d, id: fromBase64Url(d.id) }));

export function requestOptions(options: Json): PublicKeyCredentialRequestOptions {
  return {
    ...options,
    challenge: fromBase64Url(String(options['challenge'])),
    allowCredentials: descriptors(options['allowCredentials']),
    userVerification: 'required'
  } as PublicKeyCredentialRequestOptions;
}

export function creationOptions(options: Json): PublicKeyCredentialCreationOptions {
  const user = options['user'] as Json;
  return {
    ...options,
    challenge: fromBase64Url(String(options['challenge'])),
    user: { ...user, id: fromBase64Url(String(user['id'])) },
    excludeCredentials: descriptors(options['excludeCredentials'])
  } as unknown as PublicKeyCredentialCreationOptions;
}

async function ceremony(run: () => Promise<Credential | null>): Promise<PublicKeyCredential> {
  if (!passkeysSupported()) throw new PasskeyError('unsupported');
  try {
    const credential = await run();
    if (credential) return credential as PublicKeyCredential;
  } catch (cause) {
    const name = cause instanceof Error || cause instanceof DOMException ? cause.name : '';
    // NotAllowedError dekt weigeren, sluiten en een verlopen tijd: de browser
    // maakt daar met opzet geen onderscheid in.
    if (name === 'NotAllowedError' || name === 'AbortError') throw new PasskeyError('cancelled');
    if (name === 'InvalidStateError') throw new PasskeyError('duplicate');
  }
  throw new PasskeyError('failed');
}

const common = (credential: PublicKeyCredential) => ({
  id: credential.id,
  rawId: toBase64Url(credential.rawId),
  type: 'public-key' as const,
  clientExtensionResults: {}
});

export async function askPasskey(options: Json): Promise<WebAuthnAssertion> {
  const credential = await ceremony(() =>
    navigator.credentials.get({ publicKey: requestOptions(options) })
  );
  const response = credential.response as AuthenticatorAssertionResponse;
  return {
    ...common(credential),
    response: {
      clientDataJSON: toBase64Url(response.clientDataJSON),
      authenticatorData: toBase64Url(response.authenticatorData),
      signature: toBase64Url(response.signature),
      userHandle: response.userHandle ? toBase64Url(response.userHandle) : null
    }
  };
}

export async function makePasskey(options: Json): Promise<WebAuthnAttestation> {
  const credential = await ceremony(() =>
    navigator.credentials.create({ publicKey: creationOptions(options) })
  );
  const response = credential.response as AuthenticatorAttestationResponse;
  return {
    ...common(credential),
    response: {
      clientDataJSON: toBase64Url(response.clientDataJSON),
      attestationObject: toBase64Url(response.attestationObject),
      transports: response.getTransports?.() ?? []
    }
  };
}
