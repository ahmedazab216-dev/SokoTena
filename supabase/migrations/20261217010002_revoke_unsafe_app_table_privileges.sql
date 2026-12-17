-- Application roles must never have DDL-level privileges on public tables.
-- RLS does not protect TRUNCATE, and users do not need table-trigger,
-- REFERENCES, or MAINTAIN privileges for normal marketplace operations.
REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN
ON ALL TABLES IN SCHEMA public
FROM anon, authenticated;

-- Prevent future public tables created by the migration owner from inheriting
-- these unnecessary privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN
ON TABLES FROM anon, authenticated;
