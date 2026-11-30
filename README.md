# Ruelle Studio — streetwear store with a virtual try-on

**Live demo:** https://ruelle-studio.kynex-sites.workers.dev

A bilingual (English / Portuguese) e-commerce concept for a fictional Miami streetwear brand, built with plain HTML, CSS and JavaScript. It is the KYNEX example of the **advanced e-commerce** plan: customer accounts, simulated checkout, stock per variant and a store admin.

> Concept project by **KYNEX**. The brand, products, customers and reviews are fictional. Payments are simulated and only public test cards are accepted, so nobody can be charged.

## Highlights

- **Virtual try-on hero**: glass garment cards orbit the model in 3D; a scan line "dresses" the model in the chosen piece, and picking a color re-dresses the model in that color. Men / Women tabs, drag, flick, wheel, keys or click.
- **Catalog**: 82 products in 11 categories, men / women / unisex, filters (audience, category, size, color, price, sale), search in both languages, sorting, "show more".
- **Product page** (its own address, `#p/slug`): Amazon-style buy box with delivery date, front and back photos, "find my size", frequently bought together, "customers also viewed", details and size chart, Q&A, full reviews with customer photos and fit, recently viewed.
- **Bag**: coupon wallet, "2+ tees, 10% off", shipping by US ZIP code, free shipping bar, wishlist.
- **Checkout (simulated)**: contact, address, standard / express delivery, Florida sales tax, test cards only, order confirmation with tracking steps. Each order takes the items out of stock.
- **Customer account**: sign up, sign in, password reset, saved address that pre-fills checkout, order history with status and "buy again", delete account.
- **Store admin**: revenue chart and KPIs (7 / 30 / 90 days), best sellers, low stock, orders with status changes, stock editor per variant, coupons, customers. Visitors get a **read-only demo** with sample data; the store owner gets live data.

## Tech stack

| Part | Choice |
|---|---|
| Front end | HTML, CSS, vanilla JavaScript (no framework, no build step) |
| Accounts and data | [Supabase](https://supabase.com): Auth + Postgres with Row Level Security |
| Fonts | Inter (Google Fonts) |
| Images | AI-generated sheets plus free mockups from [GraphicBurger](https://graphicburger.com) and [Magnific](https://www.magnific.com) (by tohamina and muhammad.abdullah), cut out and recolored with Python |

## Demo mode vs. live mode

`SB_URL` and `SB_KEY` in `index.html` point to the Ruelle Supabase project (publishable key only). If you clear them, the store runs in **demo mode**: accounts and orders are saved only in the visitor's browser (passwords are hashed, but this is a demo, not real security). Fill them in and the same screens use Supabase instead.

## Set up Supabase

1. Create a **new** Supabase project for Ruelle (don't reuse another store's project).
2. Run `supabase/schema.sql`, then `supabase/seed_inventory_novas.sql` and `supabase/security_revoke.sql` in the SQL Editor.
3. Optionally turn off **Confirm email** under Authentication → Sign In / Providers → Email.
4. Put the project URL and the **publishable** key in `SB_URL` and `SB_KEY` in `index.html`. Never use the secret / service_role key in the site.
5. Add the site address under Authentication → URL Configuration.
6. Create your own account on the site, then make it an admin in the SQL Editor:
   ```sql
   insert into public.admins (user_id) select id from auth.users where email = 'you@example.com';
   ```

## Security notes

- Every table has Row Level Security. Customers read only their own profile and orders; visitors can place guest orders but can't read any.
- Only accounts listed in `admins` can see all orders, change status, edit stock and manage coupons. Nobody can become an admin from the website.
- Stock is taken out by the database when an order arrives, not by the browser.
- Card numbers never leave the browser and are never stored; only the last 4 digits of the test card are saved with the order.

## Run it locally

```bash
python -m http.server 8005
```

Then open http://localhost:8005 (the store) or http://localhost:8005/#admin (the admin demo).

---

**Português:** loja-conceito bilíngue da marca fictícia Ruelle Studio, feita pela KYNEX como exemplo do plano E-commerce avançado. Provador virtual em 3D com troca de cor, 82 produtos com estoque por variação, sacola com cupom e frete por ZIP, checkout com pagamento simulado, conta de cliente (Supabase) e painel admin com demonstração só de leitura para visitantes.
