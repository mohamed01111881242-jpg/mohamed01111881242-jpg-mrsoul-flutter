-- Restrict delivery configuration visibility to active administrators.
-- The previous authenticated SELECT policy exposed operational and financial settings
-- (courier debt limit and revenue shares) to every signed-in account.
drop policy if exists delivery_settings_read_authenticated on public.delivery_settings;

-- The ALL policy already grants active admins the required write access.
-- Remove the overlapping UPDATE policy to keep one unambiguous authorization path.
drop policy if exists delivery_settings_admin_update on public.delivery_settings;
