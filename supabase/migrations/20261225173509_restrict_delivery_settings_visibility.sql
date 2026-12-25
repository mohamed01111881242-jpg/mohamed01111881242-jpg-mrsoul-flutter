DROP POLICY IF EXISTS delivery_settings_read_authenticated ON public.delivery_settings;
DROP POLICY IF EXISTS delivery_settings_admin_update ON public.delivery_settings;
-- Keep the existing delivery_settings_admin_only policy, which grants access
-- only to active administrators. This removes the broad authenticated read
-- and duplicate update policy without changing any delivery-setting values.