-- 2026-11-30: as funções de gatilho só são chamadas pelo próprio banco
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.order_takes_stock() from public, anon, authenticated;
revoke execute on function public.touch_updated_at() from public, anon, authenticated;
-- is_admin() continua liberada: a regra "read active" dos cupons usa essa função para visitantes
