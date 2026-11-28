-- PHASE 1: reproduce the problem before any fix.
-- Run on the database as it is now: the starter migration is applied, but it
-- has no rules and no triggers yet.
\pset null '(null)'
begin;

\echo '1. A paid seeded order'
select id, order_number, status, payment_status
from public.orders
where order_number = '#ASF-SEED-002';

\echo '2. Move it straight to delivered, skipping processing and shipped'
update public.orders
set status = 'delivered'
where order_number = '#ASF-SEED-002'
returning id, order_number, status;

\echo '3. Is there any record of that change?'
select count(*) as history_rows
from public.order_status_history
where order_id = (
  select id from public.orders where order_number = '#ASF-SEED-002'
);

rollback;

\echo '4. After rollback the order is back to paid'
select order_number, status
from public.orders
where order_number = '#ASF-SEED-002';
