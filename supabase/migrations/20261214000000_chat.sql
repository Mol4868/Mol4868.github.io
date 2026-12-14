create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);
alter table public.chat_messages enable row level security;
revoke all on public.chat_messages from anon, authenticated;
grant select on public.chat_messages to authenticated;
grant insert (body) on public.chat_messages to authenticated;
create policy chat_read on public.chat_messages for select to authenticated using (true);
create policy chat_write on public.chat_messages for insert to authenticated with check (user_id = (select auth.uid()));
create index chat_created_idx on public.chat_messages (created_at desc, id desc);
alter publication supabase_realtime add table public.chat_messages;
