create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  access_token uuid not null unique,
  items jsonb not null check (jsonb_typeof(items) = 'array'),
  total numeric(12, 2) not null check (total > 0),
  payment_method text not null check (payment_method in ('delivery', 'momo', 'whatsapp')),
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.orders
  drop constraint if exists orders_payment_method_check;
alter table public.orders
  add constraint orders_payment_method_check
  check (payment_method in ('delivery', 'momo', 'whatsapp'));

alter table public.orders enable row level security;
revoke all on table public.orders from anon, authenticated;
grant select on table public.orders to authenticated;

create or replace function public.is_store_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from auth.users as u
    where u.id = auth.uid()
      and lower(u.email) = '07omarmalik@gmail.com'
      and u.email_confirmed_at is not null
  );
$$;

revoke all on function public.is_store_owner() from public;
grant execute on function public.is_store_owner() to authenticated;

drop policy if exists "Owner can view orders" on public.orders;
create policy "Owner can view orders"
  on public.orders
  for select
  to authenticated
  using (public.is_store_owner());

create or replace function public.create_customer_order(
  p_items jsonb,
  p_total numeric,
  p_payment_method text
)
returns table(order_number text, access_token uuid, status text, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_access_token uuid;
  v_order_number text;
  v_calculated_total numeric(12, 2);
begin
  if p_payment_method not in ('delivery', 'momo', 'whatsapp') then
    raise exception 'Invalid payment method';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) < 1 or jsonb_array_length(p_items) > 20 then
    raise exception 'Invalid order items';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_items) as item(value)
    where jsonb_typeof(item.value) <> 'object'
       or coalesce(length(item.value->>'name'), 0) < 1
       or length(item.value->>'name') > 200
       or coalesce(item.value->>'qty', '') !~ '^[1-9][0-9]{0,2}$'
       or coalesce(item.value->>'price', '') !~ '^[0-9]+([.][0-9]{1,2})?$'
  ) then
    raise exception 'Invalid order item details';
  end if;

  select round(sum((item.value->>'price')::numeric * (item.value->>'qty')::integer), 2)
    into v_calculated_total
  from jsonb_array_elements(p_items) as item(value);

  if p_total is null or p_total <= 0 or abs(v_calculated_total - round(p_total, 2)) > 0.01 then
    raise exception 'Order total does not match the items';
  end if;

  v_access_token := gen_random_uuid();
  v_order_number := 'MOT-' || upper(substr(replace(v_access_token::text, '-', ''), 1, 12));

  insert into public.orders(order_number, access_token, items, total, payment_method)
  values (v_order_number, v_access_token, p_items, round(p_total, 2), p_payment_method);

  return query
    select o.order_number, o.access_token, o.status, o.created_at
    from public.orders as o
    where o.order_number = v_order_number;
end;
$$;

create or replace function public.get_customer_order_status(
  p_order_number text,
  p_access_token uuid
)
returns table(
  order_number text,
  status text,
  items jsonb,
  total numeric,
  payment_method text,
  created_at timestamptz,
  updated_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select o.order_number, o.status, o.items, o.total, o.payment_method, o.created_at, o.updated_at
  from public.orders as o
  where o.order_number = p_order_number
    and o.access_token = p_access_token;
$$;

create or replace function public.owner_update_order_status(
  p_order_number text,
  p_status text
)
returns table(order_number text, status text, updated_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_store_owner() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if p_status not in ('confirmed', 'rejected') then
    raise exception 'Invalid order status';
  end if;

  update public.orders as o
  set status = p_status, updated_at = now()
  where o.order_number = p_order_number;

  if not found then
    raise exception 'Order not found';
  end if;

  return query
    select o.order_number, o.status, o.updated_at
    from public.orders as o
    where o.order_number = p_order_number;
end;
$$;

revoke all on function public.create_customer_order(jsonb, numeric, text) from public;
revoke all on function public.get_customer_order_status(text, uuid) from public;
revoke all on function public.owner_update_order_status(text, text) from public;
grant execute on function public.create_customer_order(jsonb, numeric, text) to anon, authenticated;
grant execute on function public.get_customer_order_status(text, uuid) to anon, authenticated;
grant execute on function public.owner_update_order_status(text, text) to authenticated;
