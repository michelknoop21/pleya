/**
 * De routes van G1 (Roadmap C-05/S16): operations met menselijk akkoord, en de
 * passkeys van het eigen account. Contract: `docs/pleya-protocol/v1/openapi.yaml`,
 * uitleg in `docs/pleya-server-mcp-g1-contract-proposal.md`.
 *
 * Voorbereiden staat hier bewust niet: dat doet een agent. Pleya Web keurt
 * goed, voert uit of annuleert.
 */
import type { components } from './schema';
import type { PleyaClient } from './client';

type S = components['schemas'];

export type Operation = S['Operation'];
export type OperationPage = S['OperationPage'];
export type OperationClass = S['OperationClass'];
export type OperationState = S['OperationState'];
export type OperationPreviewChange = S['OperationPreviewChange'];
export type OperationApprovalOptions = S['OperationApprovalOptions'];
export type WebAuthnAssertion = S['WebAuthnAssertion'];
export type WebAuthnAttestation = S['WebAuthnAttestation'];
export type Passkey = S['Passkey'];
export type PasskeyRegistrationOptions = S['PasskeyRegistrationOptions'];

const at = (id: string) => ({ params: { path: { operation_id: id } } });

export function operationsApi(client: PleyaClient) {
  return {
    list: (cursor?: string, signal?: AbortSignal): Promise<OperationPage> =>
      client.request((raw) =>
        raw.GET('/management/operations', { params: { query: cursor ? { cursor } : {} }, signal })
      ),
    get: (id: string, signal?: AbortSignal): Promise<Operation> =>
      client.request((raw) => raw.GET('/management/operations/{operation_id}', { ...at(id), signal })),
    /** Alleen nodig bij klasse c: daar maakt de server de eenmalige challenge. */
    approvalOptions: (id: string): Promise<OperationApprovalOptions> =>
      client.request((raw) => raw.POST('/management/operations/{operation_id}/approve/options', at(id))),
    /** `revision` is die van de preview die in beeld stond, nooit een verse. */
    approve: (id: string, revision: string, webauthn?: WebAuthnAssertion): Promise<Operation> =>
      client.request((raw) =>
        raw.POST('/management/operations/{operation_id}/approve', {
          ...at(id),
          body: { preview_revision: revision, ...(webauthn ? { webauthn } : {}) }
        })
      ),
    execute: (id: string): Promise<Operation> =>
      client.request((raw) => raw.POST('/management/operations/{operation_id}/execute', at(id))),
    cancel: (id: string): Promise<Operation> =>
      client.request((raw) => raw.POST('/management/operations/{operation_id}/cancel', at(id)))
  };
}

export function passkeysApi(client: PleyaClient) {
  return {
    list: async (signal?: AbortSignal): Promise<Passkey[]> =>
      (await client.request((raw) => raw.GET('/auth/webauthn/credentials', { signal }))).items,
    start: (password: string): Promise<PasskeyRegistrationOptions> =>
      client.request((raw) => raw.POST('/auth/webauthn/registration/options', { body: { password } })),
    finish: (
      name: string,
      credential: WebAuthnAttestation,
      confirmation?: WebAuthnAssertion
    ): Promise<Passkey> =>
      client.request((raw) =>
        raw.POST('/auth/webauthn/registration', {
          body: { name, credential, ...(confirmation ? { confirmation } : {}) }
        })
      ),
    remove: (id: string, password: string): Promise<true> =>
      client.request<true>(async (raw) => {
        const result = await raw.DELETE('/auth/webauthn/credentials/{credential_id}', {
          params: { path: { credential_id: id } },
          body: { password }
        });
        return result.response.ok
          ? { data: true, response: result.response }
          : { error: result.error, response: result.response };
      })
  };
}
