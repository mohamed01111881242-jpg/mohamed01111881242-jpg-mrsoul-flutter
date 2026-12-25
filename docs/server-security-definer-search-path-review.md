# Server SECURITY DEFINER search-path review

Seven public SECURITY DEFINER functions use a non-empty search_path. Catalog inspection confirms all seven are restricted to the database owner and `service_role`; none is executable by `anon` or `authenticated`. Six are trigger functions; the scheduled reminder function is server-only.

The current schema also does not grant CREATE on `public` to anon or authenticated. Therefore this was not identified as a client-callable privilege escalation.

The proposed migration pins all seven functions to an empty search_path as defense in depth. Their bodies already use schema-qualified application objects, and the change does not alter their EXECUTE ACLs.

Validation ran the ALTER statements and regression test inside a transaction and rolled it back. No live function configuration was changed.
