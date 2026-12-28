-- Comptes et essais de Trivue. À coller en entier dans « SQL Editor » de
-- Supabase après synchro.sql, puis « Run ». Peut être relancé sans rien perdre.

create schema if not exists trivue;
revoke all on schema trivue from public;

-- Le code de synchro du compte : se connecter suffit alors à retrouver Ma liste.
create table if not exists trivue.comptes (
  id uuid primary key references auth.users on delete cascade,
  code text not null
);
alter table trivue.comptes enable row level security;

-- Début de l'essai de chaque appareil Android. Une empreinte, rien d'autre.
create table if not exists trivue.essais (
  appareil bytea primary key,
  debut timestamptz not null default now()
);
alter table trivue.essais enable row level security;

-- Rend le code du compte connecté; le premier appareil y dépose le sien.
create or replace function public.trivue_compte(p_code text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := auth.uid();
  v_code text;
begin
  if v_id is null or p_code !~ '^([0-9A-HJKMNP-TV-Z]{4}-){4}[0-9A-HJKMNP-TV-Z]{4}$' then
    raise exception 'demande invalide';
  end if;
  insert into trivue.comptes (id, code) values (v_id, p_code)
    on conflict do nothing;
  select code into v_code from trivue.comptes where id = v_id;
  return v_code;
end $$;

-- Efface le compte connecté et tout ce qui en dépend.
create or replace function public.trivue_supprimer_compte() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'demande invalide';
  end if;
  delete from auth.users where id = auth.uid();
end $$;

-- Début de l'essai, en millisecondes, ou rien s'il n'a pas commencé.
create or replace function public.trivue_essai(
  p_appareil text, p_commencer boolean default false
) returns bigint
language plpgsql security definer set search_path = '' as $$
declare
  v_id bytea;
  v_debut timestamptz;
begin
  if p_appareil !~ '^[0-9a-f]{64}$' then
    raise exception 'demande invalide';
  end if;
  v_id := sha256(convert_to(p_appareil, 'UTF8'));
  if p_commencer then
    insert into trivue.essais (appareil) values (v_id) on conflict do nothing;
  end if;
  select debut into v_debut from trivue.essais where appareil = v_id;
  return (extract(epoch from v_debut) * 1000)::bigint;
end $$;

revoke all on function public.trivue_compte(text) from public, anon;
revoke all on function public.trivue_supprimer_compte() from public, anon;
revoke all on function public.trivue_essai(text, boolean) from public;
grant execute on function public.trivue_compte(text) to authenticated;
grant execute on function public.trivue_supprimer_compte() to authenticated;
grant execute on function public.trivue_essai(text, boolean) to anon, authenticated;
