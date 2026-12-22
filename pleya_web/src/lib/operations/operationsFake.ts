/**
 * Een nepserver voor de tests van G1: operations en passkeys in het geheugen,
 * elke aanvraag bijgehouden, en per route een foutantwoord in te stellen. Alleen
 * voor tests; niets in de app importeert dit.
 */
import { clientFor, json, apiError, type Seen } from '../admin/libraryFake';
import type { Operation, Passkey } from '../api/operations';

export { apiError, json };

export const ME = 'user-me-00000001';
export const OTHER = 'user-other-00000002';

/** Base64url van "uitdaging". */
export const CHALLENGE = 'dWl0ZGFnaW5n';

export function operation(id: string, extra: Partial<Operation> = {}): Operation {
  return {
    id,
    capability: 'updatePlaylist',
    params_hash: 'a'.repeat(64),
    actor: { user_id: ME, via: 'mcp' },
    class: 'a',
    state: 'awaiting_approval',
    preview: {
      summary: 'Afspeellijst "Zomer" hernoemen.',
      resources: [{ kind: 'playlist', id: 'pl-1', label: 'Zomer' }],
      reversible: true,
      changes: [{ field: 'title', from: 'Zomer', to: 'Winter' }]
    },
    preview_revision: `rev-${id}`,
    created_at: '2026-12-22T10:00:00Z',
    expires_at: '2026-12-22T10:15:00Z',
    ...extra
  };
}

export const passkey = (id: string, name: string, extra: Partial<Passkey> = {}): Passkey => ({
  id,
  name,
  created_at: '2026-12-01T10:00:00Z',
  last_used_at: null,
  suspect: false,
  ...extra
});

type Handler = Response | (() => Response | Promise<Response>);

export interface OperationsFakeOptions {
  operations?: Operation[];
  passkeys?: Passkey[];
  /** `'POST /management/operations/op1/approve'` naar een antwoord of een worp. */
  on?: Record<string, Handler>;
  next?: string | null;
}

export function operationsFake(options: OperationsFakeOptions = {}) {
  const operations = new Map((options.operations ?? []).map((op) => [op.id, op]));
  let passkeys = options.passkeys ?? [];
  const on: Record<string, Handler> = { ...options.on };
  const seen: Seen[] = [];

  const set = (id: string, patch: Partial<Operation>): Response => {
    const next = { ...operations.get(id)!, ...patch };
    operations.set(id, next);
    return json(next);
  };

  const client = clientFor(async (input, init) => {
    const request = new Request(input as RequestInfo, init);
    const url = new URL(request.url);
    const path = url.pathname.replace('/pleya/v1', '');
    const text = await request.text();
    const body: unknown = text ? JSON.parse(text) : undefined;
    seen.push({ method: request.method, path: path + url.search, body });
    const key = `${request.method} ${path}`;
    const handler = on[key];
    if (handler) return typeof handler === 'function' ? handler() : handler.clone();

    if (key === 'GET /users') {
      return json({ items: [{ id: ME, username: 'Michel', role: 'owner' }, { id: OTHER, username: 'Sanne', role: 'member' }] });
    }
    if (key === 'GET /management/operations') {
      return json({ items: [...operations.values()], next_cursor: options.next ?? null });
    }
    if (key === 'GET /auth/webauthn/credentials') return json({ items: passkeys });
    const removal = /^DELETE \/auth\/webauthn\/credentials\/(.+)$/.exec(key);
    if (removal) {
      passkeys = passkeys.filter((p) => p.id !== removal[1]);
      return new Response(null, { status: 204 });
    }
    if (key === 'POST /auth/webauthn/registration/options') {
      return json({
        creation: {
          challenge: CHALLENGE,
          rp: { id: 'server.test', name: 'Pleya' },
          user: { id: 'bWU', name: 'michel', displayName: 'Michel' },
          pubKeyCredParams: [{ type: 'public-key', alg: -7 }],
          excludeCredentials: passkeys.map(() => ({ type: 'public-key', id: 'b3Vk' }))
        },
        ...(passkeys.length > 0
          ? { confirmation: { challenge: CHALLENGE, allowCredentials: [{ type: 'public-key', id: 'b3Vk' }] } }
          : {})
      });
    }
    if (key === 'POST /auth/webauthn/registration') {
      const made = passkey('pk-new', (body as { name: string }).name);
      passkeys = [...passkeys, made];
      return json(made, 201);
    }

    const [, id = '', step = ''] = /^\/management\/operations\/([^/]+)(?:\/(.+))?$/.exec(path) ?? [];
    if (!operations.has(id)) return apiError('operation.not_found', 404);
    switch (`${request.method} ${step}`) {
      case 'GET ':
        return json(operations.get(id));
      case 'POST approve/options':
        return json({
          operation_id: id,
          method: 'passkey',
          public_key: { challenge: CHALLENGE, allowCredentials: [{ type: 'public-key', id: 'b3Vk' }], userVerification: 'required' }
        });
      case 'POST approve':
        return set(id, {
          state: 'approved',
          approval: { approved_by: ME, approved_at: '2026-12-22T10:01:00Z', method: (body as { webauthn?: unknown }).webauthn ? 'passkey' : 'button' }
        });
      case 'POST execute':
        return set(id, { state: 'executed', outcome: {} });
      case 'POST cancel':
        return set(id, { state: 'cancelled' });
      default:
        return apiError('operation.not_found', 404);
    }
  });

  return {
    client,
    seen,
    on,
    set,
    /** Alles wat iets verandert of een akkoord begint. */
    posts: () => seen.filter((r) => r.method !== 'GET').map((r) => `${r.method} ${r.path}`),
    sent: (key: string) => seen.find((r) => `${r.method} ${r.path}` === key)
  };
}

const bytes = (text: string) => new TextEncoder().encode(text).buffer;

/** Wat `navigator.credentials.get` teruggeeft, met een veld dat het contract niet kent. */
export const assertion = () => ({
  id: 'b3Vk',
  rawId: bytes('oud'),
  type: 'public-key',
  authenticatorAttachment: 'platform',
  response: {
    clientDataJSON: bytes('client'),
    authenticatorData: bytes('auth'),
    signature: bytes('sig'),
    userHandle: null,
    extra: 'hoort niet mee'
  }
});

export const attestation = () => ({
  id: 'bmlldXc',
  rawId: bytes('nieuw'),
  type: 'public-key',
  response: {
    clientDataJSON: bytes('client'),
    attestationObject: bytes('att'),
    getTransports: () => ['internal']
  }
});
