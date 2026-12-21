-- 0040 passkeys en hun challenges voor klasse c van G1 (Roadmap C-05/S16).
--
-- Eigenaar: internal/auth. Contractvoorstel hoofdstuk 6 en 11. Bewaard wordt
-- alleen de publieke sleutel (COSE), nooit iets geheims. sign_count volgt de
-- teller van de authenticator; een assertie met een lagere teller dan bewaard
-- wordt geweigerd en zet suspect, waarna deze passkey niets meer goedkeurt.
--
-- backup_eligible, aaguid en attestation_type houdt de WebAuthn-bibliotheek bij
-- een assertie tegen de registratie aan (de BE-vlag mag niet omslaan).
--
-- webauthn_challenges is kort levend en één keer bruikbaar: used_at wordt in
-- dezelfde stap gezet die de challenge verbruikt. Een challenge voor een akkoord
-- draagt de koppeling uit hoofdstuk 6: operation, params_hash, preview_revision,
-- de goedkeurder en zijn sessie. Een challenge voor het verwijderen van een
-- eigen passkey draagt de passkey die weg mag (target_credential_id).
-- session_data is de ceremonietoestand van de
-- bibliotheek (challenge, rpId, toegestane credentials); er staat geen geheim in.
--
-- Geen backfill. Terugdraaien: de foreign key op management_approvals en beide
-- tabellen droppen; klasse c wordt dan nergens meer beschikbaar.

CREATE TABLE webauthn_credentials (
    id               uuid        PRIMARY KEY,
    user_id          uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    credential_id    bytea       NOT NULL UNIQUE CHECK (octet_length(credential_id) BETWEEN 1 AND 1023),
    public_key       bytea       NOT NULL,
    sign_count       bigint      NOT NULL DEFAULT 0 CHECK (sign_count >= 0),
    suspect          boolean     NOT NULL DEFAULT false,
    backup_eligible  boolean     NOT NULL DEFAULT false,
    aaguid           bytea       NULL,
    attestation_type text        NOT NULL DEFAULT 'none',
    transports       text[]      NOT NULL DEFAULT '{}',
    name             text        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 100),
    created_at       timestamptz NOT NULL DEFAULT now(),
    last_used_at     timestamptz NULL
);

CREATE INDEX webauthn_credentials_user_idx ON webauthn_credentials (user_id, created_at, id);

CREATE TABLE webauthn_challenges (
    id               uuid        PRIMARY KEY,
    purpose          text        NOT NULL CHECK (purpose IN ('registration', 'approval', 'deletion')),
    challenge        bytea       NOT NULL UNIQUE CHECK (octet_length(challenge) = 32),
    user_id          uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    session_id       uuid        NOT NULL REFERENCES sessions (id) ON DELETE CASCADE,
    operation_id     uuid        NULL REFERENCES management_operations (id) ON DELETE CASCADE,
    params_hash      text        NULL,
    preview_revision text        NULL,
    session_data     jsonb       NOT NULL,
    -- Alleen bij registratie op een account dat al een passkey heeft: de
    -- ceremonie waarmee een bestaande passkey de nieuwe bevestigt.
    confirm_challenge bytea      NULL CHECK (confirm_challenge IS NULL OR octet_length(confirm_challenge) = 32),
    confirm_data     jsonb       NULL,
    -- Alleen bij het verwijderen van een eigen passkey: welke passkey weg mag.
    target_credential_id uuid    NULL REFERENCES webauthn_credentials (id) ON DELETE CASCADE,
    expires_at       timestamptz NOT NULL,
    used_at          timestamptz NULL,
    created_at       timestamptz NOT NULL DEFAULT now(),
    CHECK ((purpose = 'approval') = (operation_id IS NOT NULL)),
    CHECK (purpose = 'approval' OR (params_hash IS NULL AND preview_revision IS NULL)),
    CHECK ((confirm_challenge IS NULL) = (confirm_data IS NULL)),
    CHECK ((purpose = 'deletion') = (target_credential_id IS NOT NULL))
);

CREATE INDEX webauthn_challenges_expires_idx ON webauthn_challenges (expires_at);

ALTER TABLE management_approvals
    ADD CONSTRAINT management_approvals_passkey_fk
    FOREIGN KEY (passkey_credential_id) REFERENCES webauthn_credentials (id) ON DELETE SET NULL;

COMMENT ON TABLE webauthn_credentials IS
    'G1 klasse c: publieke sleutels van passkeys met user verification. Geen geheimen.';
COMMENT ON TABLE webauthn_challenges IS
    'G1 klasse c: eenmalige challenges van 32 bytes, twee minuten geldig, met hun koppeling.';
