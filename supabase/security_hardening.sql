-- 2026-11-30: reforço de segurança (aplicado com o OK do dono da loja)

-- 1) Permissões mínimas. O Supabase dá permissão total por padrão; quem barrava tudo eram só as regras (RLS).
--    Agora são duas camadas: a permissão da tabela e a regra de cada linha.
revoke all on public.profiles, public.orders, public.inventory, public.coupons, public.admins from anon, authenticated;
grant select on public.inventory, public.coupons to anon;          -- vitrine: estoque e cupons ativos
grant insert on public.orders to anon;                              -- pedido como convidado
grant select, insert, update on public.profiles to authenticated;   -- o próprio perfil (RLS)
grant select, insert, update on public.orders to authenticated;     -- os próprios pedidos; admin muda status (RLS)
grant select, insert, update on public.inventory to authenticated;  -- só admin altera (RLS)
grant select, insert, update, delete on public.coupons to authenticated; -- só admin altera (RLS)
-- public.admins: ninguém lê nem altera pelo site; só pelo painel do Supabase.

-- 2) Pedido falso não esvazia o estoque: no máximo 20 itens, de 1 a 20 unidades cada,
--    só variações que existem e nunca mais do que há em estoque.
create or replace function public.order_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare it jsonb; q int; have int;
begin
  if jsonb_array_length(new.items) > 20 then
    raise exception 'too many items in one order' using errcode = '22023';
  end if;
  for it in select * from jsonb_array_elements(new.items) loop
    q := coalesce((it ->> 'qty')::int, 0);
    if q < 1 or q > 20 then
      raise exception 'invalid quantity' using errcode = '22023';
    end if;
    select qty into have from public.inventory
     where slug = it ->> 'slug' and color = it ->> 'k' and size = it ->> 'size';
    if have is null or q > have then
      raise exception 'not enough stock' using errcode = '22023';
    end if;
  end loop;
  return new;
end;
$$;
revoke execute on function public.order_check() from public, anon, authenticated;
drop trigger if exists orders_check on public.orders;
create trigger orders_check before insert on public.orders for each row execute procedure public.order_check();
