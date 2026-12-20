-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for order status guard.

create or replace function pg_temp.as_user(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', p_uid::text, false);
  perform set_config('request.jwt.claim.role', 'authenticated', false);
end $$;


create or replace function pg_temp.expect_error(p_uid uuid, stmt text, code text) returns void
language plpgsql as $$
begin
  perform pg_temp.as_user(p_uid);
  begin
    execute 'set local role authenticated';
    execute stmt;
    execute 'reset role';
    raise exception 'EXPECTED % BUT SUCCEEDED: %', code, stmt;
  exception when others then
    execute 'reset role';
    if sqlerrm not like code || '%' then
      raise exception 'EXPECTED % BUT GOT %: %', code, sqlerrm, stmt;
    end if;
  end;
end $$;

create or replace function pg_temp.expect_ok(p_uid uuid, stmt text) returns void
language plpgsql as $$
begin
  perform pg_temp.as_user(p_uid);
  execute 'set local role authenticated';
  execute stmt;
  execute 'reset role';
end $$;

begin;
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'customer@test'),
  ('22222222-2222-2222-2222-222222222222', 'seller@test'),
  ('33333333-3333-3333-3333-333333333333', 'rider@test');
update public.profiles set role = 'seller'   where id = '22222222-2222-2222-2222-222222222222';
update public.profiles set role = 'delivery' where id = '33333333-3333-3333-3333-333333333333';
insert into public.orders (id, customer_id, seller_id, status, total_amount) values
  ('aaaaaaaa-0000-0000-0000-000000000001',
   '11111111-1111-1111-1111-111111111111',
   '22222222-2222-2222-2222-222222222222', 'pending', 100);


select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set status = 'delivered' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'ORDER_STATUS_NOT_ALLOWED');
select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set status = 'confirmed' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'ORDER_STATUS_NOT_ALLOWED');
select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set delivery_id = '11111111-1111-1111-1111-111111111111' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'DELIVERY_ASSIGNMENT_LOCKED');
select pg_temp.expect_ok('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set status = 'cancelled' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
update public.orders set status = 'pending' where id = 'aaaaaaaa-0000-0000-0000-000000000001';


select pg_temp.expect_error('22222222-2222-2222-2222-222222222222',
  $q$update public.orders set status = 'delivered' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'ORDER_STATUS_NOT_ALLOWED');
select pg_temp.expect_ok('22222222-2222-2222-2222-222222222222',
  $q$update public.orders set status = 'confirmed' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
select pg_temp.expect_ok('22222222-2222-2222-2222-222222222222',
  $q$update public.orders set status = 'preparing' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
select pg_temp.expect_ok('22222222-2222-2222-2222-222222222222',
  $q$update public.orders set status = 'ready_for_pickup' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set status = 'cancelled' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'ORDER_STATUS_NOT_ALLOWED');


select pg_temp.expect_ok('33333333-3333-3333-3333-333333333333',
  $q$update public.orders set delivery_id = '33333333-3333-3333-3333-333333333333' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
select pg_temp.expect_ok('33333333-3333-3333-3333-333333333333',
  $q$update public.orders set status = 'out_for_delivery' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$);
select pg_temp.expect_error('33333333-3333-3333-3333-333333333333',
  $q$update public.orders set status = 'cancelled' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'ORDER_STATUS_NOT_ALLOWED');
select pg_temp.expect_error('33333333-3333-3333-3333-333333333333',
  $q$update public.orders set status = 'delivered' where id = 'aaaaaaaa-0000-0000-0000-000000000001'$q$,
  'Delivery requires customer code and photo proof');


create or replace function public._guard_test_srv() returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.orders set status = 'pending', delivery_id = null
   where id = 'aaaaaaaa-0000-0000-0000-000000000001';
end $$;
select pg_temp.expect_ok('11111111-1111-1111-1111-111111111111', 'select public._guard_test_srv()');
do $$ begin
  if (select status from public.orders where id = 'aaaaaaaa-0000-0000-0000-000000000001') <> 'pending' then
    raise exception 'server-side reset did not pass through the guard';
  end if;
end $$;
rollback;
