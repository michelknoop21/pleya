-- 0039 operations en akkoorden voor G1 (Roadmap C-05/S16).
--
-- Eigenaar: internal/operations. Een agent met een API-token doet een beheer- of
-- zware actie niet meer rechtstreeks, maar bereidt een operation voor. De server
-- maakt de preview en legt de revisie vast; een mens keurt goed in Pleya Web; pas
-- daarna voert de voorbereider uit. Contractvoorstel
-- docs/pleya-server-mcp-g1-contract-proposal.md, hoofdstuk 4 tot en met 11.
--
-- params bevat de padparameters, query en body van de onderliggende route. De
-- server weigert bij voorbereiden elke params met een wachtwoord of token, dus
-- hier staat nooit een geheim. params_hash is de SHA-256 van de canonieke vorm; een
-- akkoord bindt aan die hash en aan preview_revision.
--
-- credential_id is de sessie (sessions.id) waarmee is voorbereid: een gewone
-- sessie of een API-token. Uitvoeren draait als die sessie en controleert opnieuw
-- of hij nog leeft. credential_scope is het bereik van het API-token, NULL voor
-- een menselijke sessie.
--
-- idempotency_key is uniek per aanvrager, zodat een agent die na een time-out
-- herhaalt dezelfde operation terugkrijgt.
--
-- Geen backfill, de tabellen beginnen leeg. Terugdraaien: tabellen droppen,
-- capabilities.management_operations gaat uit.

CREATE TABLE management_operations (
    id               uuid        PRIMARY KEY,
    capability       text        NOT NULL CHECK (char_length(capability) BETWEEN 1 AND 128),
    class            text        NOT NULL CHECK (class IN ('a', 'a2', 'b', 'c')),
    state            text        NOT NULL CHECK (state IN (
        'awaiting_approval', 'approved', 'executing', 'executed',
        'refused', 'failed', 'unknown', 'cancelled', 'expired')),
    actor_user_id    uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    actor_via        text        NOT NULL CHECK (actor_via IN ('session', 'api_token', 'mcp')),
    credential_id    uuid        NOT NULL REFERENCES sessions (id) ON DELETE CASCADE,
    credential_scope text        NULL,
    params           jsonb       NOT NULL,
    params_hash      text        NOT NULL CHECK (char_length(params_hash) = 64),
    preview          jsonb       NOT NULL,
    preview_revision text        NOT NULL,
    idempotency_key  text        NOT NULL CHECK (char_length(idempotency_key) BETWEEN 16 AND 128),
    expires_at       timestamptz NOT NULL,
    outcome          jsonb       NULL,
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now(),
    executed_at      timestamptz NULL,
    CONSTRAINT management_operations_idempotency_key UNIQUE (actor_user_id, idempotency_key)
);

CREATE INDEX management_operations_actor_idx ON management_operations (actor_user_id, created_at DESC, id DESC);
CREATE INDEX management_operations_created_idx ON management_operations (created_at DESC, id DESC);
-- Bij het opstarten zet de server elke operation die nog op executing staat op
-- unknown: dat proces is weg, en of de wijziging landde weet niemand.
CREATE INDEX management_operations_executing_idx ON management_operations (id) WHERE state = 'executing';

-- Eén akkoord per operation. approver_session_id is de menselijke sessie die
-- goedkeurde; params_hash en preview_revision zijn wat die mens zag.
-- passkey_credential_id krijgt zijn foreign key in 0040, waar de tabel ontstaat.
CREATE TABLE management_approvals (
    operation_id          uuid        PRIMARY KEY REFERENCES management_operations (id) ON DELETE CASCADE,
    approved_by           uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    approver_session_id   uuid        NOT NULL REFERENCES sessions (id) ON DELETE CASCADE,
    method                text        NOT NULL CHECK (method IN ('button', 'passkey')),
    passkey_credential_id uuid        NULL,
    params_hash           text        NOT NULL,
    preview_revision      text        NOT NULL,
    approved_at           timestamptz NOT NULL DEFAULT now(),
    -- Een knop draagt nooit een passkey. Een passkey-akkoord houdt zijn id tot de
    -- passkey verwijderd wordt; dan blijft method staan als spoor.
    CHECK (method = 'passkey' OR passkey_credential_id IS NULL)
);

COMMENT ON TABLE management_operations IS
    'G1: voorbereide beheerhandelingen met preview, revisie en uitkomst. Nooit een geheim in params.';
COMMENT ON TABLE management_approvals IS
    'G1: het menselijk akkoord op een operation, gebonden aan params_hash en preview_revision.';
