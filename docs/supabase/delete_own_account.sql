-- =====================================================================
-- VisionGuard mobile: let a signed-in user delete their own account.
--
-- Google Play requires apps that let people sign up to also let them delete
-- their account from inside the app (Settings > Delete account). The app
-- calls this function after checking the user's password again.
--
-- Run ONCE in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- Safe to re-run.
--
-- What it deletes: the auth user (email, password, sessions) and, through
-- ON DELETE CASCADE, their row in public.profiles. Incident notes and actions
-- live in the VisionGuard server's own database and are kept as the
-- organization's security records (the privacy policy says so).
--
-- Safety:
--   * No parameters: a caller can only ever delete their own account.
--   * The last active admin can't delete themselves, so someone can still
--     approve accounts.
--   * Anonymous callers can't run it.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.delete_own_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  me uuid := auth.uid();
BEGIN
  IF me IS NULL THEN
    RAISE EXCEPTION 'Not signed in' USING ERRCODE = '42501';
  END IF;

  -- Lock the active admins so two admins deleting at once can't remove the last one.
  PERFORM 1 FROM public.profiles WHERE role = 'admin' AND status = 'active' FOR UPDATE;

  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = me AND role = 'admin' AND status = 'active')
     AND NOT EXISTS (
       SELECT 1 FROM public.profiles WHERE id <> me AND role = 'admin' AND status = 'active'
     ) THEN
    RAISE EXCEPTION 'You are the only administrator. Make someone else an administrator first.'
      USING ERRCODE = 'P0001';
  END IF;

  DELETE FROM auth.users WHERE id = me;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_own_account() TO authenticated;
