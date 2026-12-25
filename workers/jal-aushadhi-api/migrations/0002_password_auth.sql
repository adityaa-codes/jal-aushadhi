-- Switch Partner Mode auth from email OTP to email + password + recovery code.
DROP TABLE IF EXISTS otp_challenges;
DROP TABLE IF EXISTS security_action_tokens;

ALTER TABLE users ADD COLUMN password_hash TEXT NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN password_salt TEXT NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN password_iterations INTEGER NOT NULL DEFAULT 100000;
ALTER TABLE users ADD COLUMN recovery_code_hash TEXT NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN password_updated_at_ms INTEGER NOT NULL DEFAULT 0;
