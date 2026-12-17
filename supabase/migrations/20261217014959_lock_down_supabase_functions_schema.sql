-- Restrict application roles from the internal Supabase Functions schema.
-- Platform-owned ACL grants may remain controlled by supabase_admin; app
-- migrations still remove grants created by the postgres migration role.
REVOKE ALL ON SCHEMA supabase_functions FROM anon, authenticated;
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA supabase_functions FROM anon, authenticated;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA supabase_functions FROM anon, authenticated;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA supabase_functions FROM anon, authenticated;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA supabase_functions
REVOKE ALL ON TABLES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA supabase_functions
REVOKE ALL ON SEQUENCES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA supabase_functions
REVOKE EXECUTE ON FUNCTIONS FROM anon, authenticated;
