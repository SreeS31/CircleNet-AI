-- An operator-approved, single account owner may enroll with confirmed TOTP
-- without claiming phone verification. No application API writes this table.
CREATE TABLE owner_administrator_authorization (
    singleton INTEGER PRIMARY KEY CHECK (singleton = 1),
    user_id BIGINT NOT NULL UNIQUE REFERENCES users(id),
    authorized_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reason VARCHAR(500) NOT NULL
);
