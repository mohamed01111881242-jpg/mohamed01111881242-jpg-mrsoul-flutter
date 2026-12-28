-- Keep clean migration replays aligned with the hosted account_role enum.
alter type public.account_role add value if not exists 'support_agent';
