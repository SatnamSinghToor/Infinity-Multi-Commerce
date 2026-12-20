-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for protect order money.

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

begin;
insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'customer@test'),
  ('22222222-2222-2222-2222-222222222222', 'seller@test');
update public.profiles set role = 'seller' where id = '22222222-2222-2222-2222-222222222222';
insert into public.orders (id, customer_id, seller_id, status, total_amount, tip) values
  ('bbbbbbbb-0000-0000-0000-000000000001',
   '11111111-1111-1111-1111-111111111111',
   '22222222-2222-2222-2222-222222222222', 'pending', 100, 10);


select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set tip = 0 where id = 'bbbbbbbb-0000-0000-0000-000000000001'$q$,
  'Order amounts cannot be changed');

select pg_temp.expect_error('11111111-1111-1111-1111-111111111111',
  $q$update public.orders set total_amount = 1 where id = 'bbbbbbbb-0000-0000-0000-000000000001'$q$,
  'Order amounts cannot be changed');

select pg_temp.expect_error('22222222-2222-2222-2222-222222222222',
  $q$update public.orders set tip = 500 where id = 'bbbbbbbb-0000-0000-0000-000000000001'$q$,
  'Order amounts cannot be changed');



create or replace function public._money_test_srv() returns void
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('duggu.server_side', 'on', true);
  update public.orders set tip = 0, status = 'cancelled'
   where id = 'bbbbbbbb-0000-0000-0000-000000000001';
end $$;
select pg_temp.as_user('11111111-1111-1111-1111-111111111111');
select public._money_test_srv();
do $$ begin
  if (select tip from public.orders where id = 'bbbbbbbb-0000-0000-0000-000000000001') <> 0 then
    raise exception 'server-side tip change did not pass through protect_order_money';
  end if;
end $$;
rollback;
