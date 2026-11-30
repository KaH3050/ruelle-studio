-- estoque inicial: mesma fórmula do site (hash de "produto+cor+tamanho"); só entra o que ainda não existe
with p(slug, colors, sizes) as (values
    ('essential-tee', '{white,ash,charcoal,navy}', '{S,M,L,XL}'),
    ('ringer-tee', '{white,cream,grey,sage}', '{S,M,L,XL}'),
    ('pullover-hoodie', '{heather,bone,forest,black}', '{S,M,L,XL}'),
    ('track-jacket', '{black}', '{S,M,L,XL}'),
    ('pique-polo', '{black}', '{S,M,L,XL}'),
    ('cropped-tee', '{white,black,blush,butter}', '{XS,S,M,L}'),
    ('ringer-baby-tee', '{white,cream,pink,sage}', '{XS,S,M,L}'),
    ('cropped-half-zip', '{heather,bone,lilac,black}', '{XS,S,M,L}'),
    ('fitted-tee', '{navy}', '{XS,S,M,L}'),
    ('oversized-sweatshirt', '{white,oat,sage,black}', '{XS,S,M,L,XL}'),
    ('linen-shirt', '{white,sand,sky,olive}', '{XS,S,M,L,XL}'),
    ('chino-pants', '{ecru,khaki,olive,navy,black}', '{S,M,L,XL}'),
    ('relaxed-jeans', '{lightwash,midwash,blackwash}', '{S,M,L,XL}'),
    ('cargo-pants', '{khaki,olive,black,stone}', '{S,M,L,XL}'),
    ('linen-pants', '{ecru,sand,olive,black}', '{S,M,L,XL}'),
    ('chino-shorts', '{stone,navy,olive,ecru}', '{S,M,L,XL}'),
    ('sweat-shorts', '{heather,black,forest,oat}', '{S,M,L,XL}'),
    ('wide-trousers', '{ecru,black,camel,sage}', '{XS,S,M,L}'),
    ('straight-jeans', '{lightwash,midwash,blackwash}', '{XS,S,M,L}'),
    ('satin-skirt', '{champagne,black,sage,blush}', '{XS,S,M,L}'),
    ('linen-shorts', '{white,sand,sky,black}', '{XS,S,M,L}'),
    ('tennis-skirt', '{white,black,sage,pink}', '{XS,S,M,L}'),
    ('wide-sweatpants', '{heather,oat,black,lilac}', '{XS,S,M,L}'),
    ('knit-polo', '{cream,navy,sage,black}', '{S,M,L,XL}'),
    ('oxford-shirt', '{white,sky,pink}', '{S,M,L,XL}'),
    ('henley', '{ecru,charcoal,olive,navy}', '{S,M,L,XL}'),
    ('pocket-tee', '{white,black,sage,sand}', '{S,M,L,XL}'),
    ('rib-tank-m', '{white,black,heather}', '{S,M,L,XL}'),
    ('quarter-zip', '{oat,navy,forest,charcoal}', '{S,M,L,XL}'),
    ('rib-tank-w', '{white,black,butter,blush}', '{XS,S,M,L}'),
    ('bodysuit', '{white,black,mocha,sage}', '{XS,S,M,L}'),
    ('crop-cardigan', '{cream,lilac,butter,black}', '{XS,S,M,L}'),
    ('blazer', '{sand,black,camel}', '{XS,S,M,L}'),
    ('knit-polo-crop', '{white,black,sky,pink}', '{XS,S,M,L}'),
    ('ls-baby-tee', '{white,black,grey,blush}', '{XS,S,M,L}'),
    ('denim-jacket', '{lightwash,midwash,blackwash}', '{XS,S,M,L,XL}'),
    ('coach-jacket', '{stone,black,olive,navy}', '{XS,S,M,L,XL}'),
    ('varsity-jacket', '{sand,navy,forest,black}', '{XS,S,M,L,XL}'),
    ('windbreaker', '{ash,black,sage,navy}', '{XS,S,M,L,XL}'),
    ('overshirt', '{oat,camel,charcoal,olive}', '{XS,S,M,L,XL}'),
    ('puffer-vest', '{cream,black,sage,sand}', '{XS,S,M,L,XL}'),
    ('rib-midi-dress', '{white,black,sage,mocha}', '{XS,S,M,L}'),
    ('linen-shirt-dress', '{white,sand,sky,olive}', '{XS,S,M,L}'),
    ('tee-dress', '{heather,black,oat,sage}', '{XS,S,M,L}'),
    ('slip-dress', '{champagne,black,blush,sky}', '{XS,S,M,L}'),
    ('polo-dress', '{white,black,navy,butter}', '{XS,S,M,L}'),
    ('maxi-knit-dress', '{cream,black,sage,mocha}', '{XS,S,M,L}'),
    ('cable-sweater', '{cream,navy,forest,charcoal}', '{S,M,L,XL}'),
    ('fine-knit', '{white,black,navy,oat}', '{S,M,L,XL}'),
    ('knit-cardigan', '{oat,charcoal,navy,olive}', '{S,M,L,XL}'),
    ('zip-hoodie', '{heather,black,navy,forest}', '{S,M,L,XL}'),
    ('sweatpants', '{heather,black,navy,oat}', '{S,M,L,XL}'),
    ('track-pants', '{ecru,black,olive,navy}', '{S,M,L,XL}'),
    ('cap', '{ecru,black,navy,olive}', '{OS}'),
    ('bucket-hat', '{ecru,black,sage,sand}', '{OS}'),
    ('tote', '{ecru,black,olive}', '{OS}'),
    ('socks', '{white,black,grey}', '{S,M,L}'),
    ('beanie', '{ash,black,oat,forest}', '{OS}'),
    ('belt', '{tan,black,brown}', '{S,M,L,XL}'),
    ('sneakers', '{white,bone,black}', '{7,8,9,10,11,12}'),
    ('slides', '{bone,black,sage,sand}', '{7,8,9,10,11,12}'),
    ('crossbody', '{cream,black,tan,sage}', '{OS}'),
    ('sunglasses', '{black}', '{OS}'),
    ('belt-bag', '{stone,black,olive,navy}', '{OS}'),
    ('chain', '{silver,gold}', '{OS}')
), v as (
  select p.slug, c.color, z.size from p, unnest(p.colors::text[]) as c(color), unnest(p.sizes::text[]) as z(size)
), h as (
  select v.*, (
    select coalesce((
      with recursive r(i, hv) as (
        select 0, 7::bigint
        union all
        select i + 1, (hv * 31 + ascii(substr(v.slug || v.color || v.size, i + 1, 1))) % 4294967296
        from r where i < length(v.slug || v.color || v.size)
      ) select hv from r order by i desc limit 1), 7)
  ) % 11 as r11 from v
)
insert into public.inventory (slug, color, size, qty)
select slug, color, size, case when r11 = 0 then 0 when r11 < 3 then r11 else 3 + (r11 % 9) end from h
on conflict (slug, color, size) do nothing;
