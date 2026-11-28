\pset null '(null)'
begin;

-- A demo shopper. seed.sql creates no auth users.
insert into auth.users (id, aud, role, email, created_at, updated_at)
values (
  '11111111-1111-4111-8111-111111111111',
  'authenticated', 'authenticated', 'shopper@example.test', now(), now()
);

-- Act as that signed-in shopper, the way the checkout edge function does.
set local role authenticated;
set local request.jwt.claims =
  '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated","email":"shopper@example.test"}';

\echo '1. create_checkout_order: a new order'
select order_id, order_number, paystack_reference, total
from public.create_checkout_order(
  '{"name":"Ama Mensah","phone":"0240000000","address":"12 Oxford St, Osu","city":"Accra"}'::jsonb,
  '[{"product_id":"b1000000-0000-4000-8000-000000000001","quantity":1,"size":"M","color":"Gold"}]'::jsonb,
  null,
  'c0000000-0000-4000-8000-000000000001'
);

-- A second checkout that nobody pays. The expiry job will release it.
select order_id, order_number
from public.create_checkout_order(
  '{"name":"Ama Mensah","phone":"0240000000","address":"12 Oxford St, Osu","city":"Accra"}'::jsonb,
  '[{"product_id":"b1000000-0000-4000-8000-000000000002","quantity":1}]'::jsonb,
  null,
  'c0000000-0000-4000-8000-000000000002'
);

reset role;
select id as paid_id, paystack_reference as paid_ref, total as paid_total
from public.orders
where checkout_key = 'c0000000-0000-4000-8000-000000000001' \gset
select id as unpaid_id
from public.orders
where checkout_key = 'c0000000-0000-4000-8000-000000000002' \gset

\echo '   history for the new order'
select o.order_number, h.from_status, h.to_status, h.changed_by, h.changed_by_role
from public.order_status_history h
join public.orders o on o.id = h.order_id
where h.order_id = :'paid_id'
order by h.id;

-- The Paystack webhook and verify path: service role, no signed-in user.
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';

\echo '2. finalize_paid_checkout, called once'
select public.finalize_paid_checkout(
  :'paid_ref', (round(:paid_total * 100))::bigint, 'ghs', 'demo-txn-1'
) as order_number;

reset role;
select o.order_number, h.from_status, h.to_status, h.changed_by, h.changed_by_role
from public.order_status_history h
join public.orders o on o.id = h.order_id
where h.order_id = :'paid_id'
order by h.id;

-- The expiry job: pg_cron runs it as postgres. Move the unpaid checkout's
-- expiry one minute into the past so the job treats it as expired.
set local request.jwt.claims = '';
update public.orders
set reservation_expires_at = now() - interval '1 minute'
where id = :'unpaid_id';

\echo '3. release_expired_checkout_orders'
select public.release_expired_checkout_orders() as released;

select o.order_number, h.from_status, h.to_status, h.changed_by, h.changed_by_role
from public.order_status_history h
join public.orders o on o.id = h.order_id
where h.order_id = :'unpaid_id'
order by h.id;

\echo '4. The same paid -> delivered move from Phase 1 now fails'
\set ON_ERROR_STOP off
\set VERBOSITY verbose
update public.orders
set status = 'delivered'
where id = :'paid_id';

rollback;
