begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into public.orders (
  customer_name, customer_email, customer_phone,
  shipping_address, shipping_city, payment_method,
  subtotal, paystack_reference, status, payment_status
) values
  ('Test', 't@example.test', '020', 'Osu',
   'Accra', 'card', 100, 'T1', 'draft', 'pending'),
  ('Test', 't@example.test', '020', 'Osu',
   'Accra', 'card', 100, 'T2', 'delivered', 'paid'),
  ('Test', 't@example.test', '020', 'Osu',
   'Accra', 'card', 100, 'T3', 'cancelled', 'failed'),
  ('Test', 't@example.test', '020', 'Osu',
   'Accra', 'card', 100, 'T4', 'draft', 'pending');

select lives_ok($$
  update public.orders
  set status = 'paid', payment_status = 'paid'
  where paystack_reference = 'T1'
$$, 'draft to paid');
select throws_ok($$
  update public.orders
  set status = 'delivered'
  where paystack_reference = 'T1'
$$, '23514', null, 'paid to delivered');
select throws_ok($$
  update public.orders
  set status = 'processing'
  where paystack_reference = 'T2'
$$, '23514', null, 'delivered to processing');
select ok(
  not has_table_privilege(
    'authenticated',
    'public.order_status_history',
    'insert, update, delete'
  ),
  'app users cannot write history'
);
--  throws_ok for cancelled to paid.
--  throws_ok for draft to shipped.
-- history count for T1 should be 2.

select * from finish();
rollback;
