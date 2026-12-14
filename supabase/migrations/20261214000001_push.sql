create schema if not exists private;
create table if not exists private.web_push_keys (
  id boolean primary key default true check (id),
  public_key text not null,
  private_key text not null
);
create table if not exists private.web_push_limits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  sent_at timestamptz not null
);
revoke all on schema private from public, anon, authenticated;
create or replace function public.web_push_keys(p_public text, p_private text)
returns table(public_key text, private_key text)
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.web_push_keys values (true, p_public, p_private)
  on conflict (id) do nothing;
  return query select k.public_key, k.private_key from private.web_push_keys k where k.id;
end;
$$;
revoke all on function public.web_push_keys(text,text) from public, anon, authenticated;
grant execute on function public.web_push_keys(text,text) to service_role;
create or replace function public.web_push_allow_test(p_user uuid)
returns boolean
language plpgsql security definer set search_path = '' as $$
declare accepted boolean;
begin
  insert into private.web_push_limits as limits values (p_user, now())
  on conflict (user_id) do update set sent_at = now()
  where limits.sent_at < now() - interval '30 seconds'
  returning true into accepted;
  return coalesce(accepted, false);
end;
$$;
revoke all on function public.web_push_allow_test(uuid) from public, anon, authenticated;
grant execute on function public.web_push_allow_test(uuid) to service_role;
