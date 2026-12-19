-- Defense in depth for one-way account revocation markers.
-- No client/API policies are intentional: only trusted SECURITY DEFINER
-- routines owned by postgres may read/write this internal table.
ALTER TABLE system.revoked_accounts ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE system.revoked_accounts
  FROM PUBLIC, anon, authenticated, meu_acervo_api;
