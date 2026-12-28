-- Synchro de Trivue. À coller en entier dans « SQL Editor » de Supabase, puis
-- « Run ». Peut être relancé sans rien perdre.
--
-- Un « carnet » par foyer, ouvert avec un jeton de 256 bits tiré du code de
-- l'appareil. Tout le contenu arrive déjà chiffré : ni le code, ni la clé, ni
-- un titre ne passent par ici. Les tables sont fermées; les deux fonctions du
-- bas sont la seule entrée.

create schema if not exists trivue;
revoke all on schema trivue from public;

create table if not exists trivue.carnets (
  -- Empreinte du jeton : lire cette table ne permet pas d'ouvrir un carnet.
  id bytea primary key,
  seq bigint not null default 0,
  used_at timestamptz not null default now()
);

create table if not exists trivue.notes (
  carnet bytea not null references trivue.carnets on delete cascade,
  name text not null,
  body text not null,
  -- Date du changement, en millisecondes : le plus récent gagne.
  at bigint not null,
  -- Ordre d'arrivée dans ce carnet : dit à un appareil ce qu'il n'a pas vu.
  seq bigint not null,
  primary key (carnet, name)
);
create index if not exists notes_by_seq on trivue.notes (carnet, seq);

alter table trivue.carnets enable row level security;
alter table trivue.notes enable row level security;

-- Dépose les changements de l'appareil et rend ceux qu'il n'a pas : notes
-- arrivées depuis p_since, et celles qui ont battu un changement déposé.
create or replace function public.trivue_sync(
  p_token text, p_since bigint, p_notes jsonb, p_create boolean default false
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_id bytea := sha256(convert_to(p_token, 'UTF8'));
  v_now bigint := (extract(epoch from now()) * 1000)::bigint;
  v_start bigint;
  v_seq bigint;
  v_note record;
  v_taken text[] := '{}';
  v_beaten text[] := '{}';
  v_out jsonb;
  v_last bigint;
  v_count int;
begin
  if p_token !~ '^[0-9a-f]{64}$' or jsonb_typeof(p_notes) <> 'array'
      or jsonb_array_length(p_notes) > 200 then
    raise exception 'demande invalide';
  end if;
  if p_create then
    if (select count(*) from trivue.carnets) >= 50000 then
      raise exception 'complet';
    end if;
    insert into trivue.carnets (id) values (v_id) on conflict do nothing;
  end if;
  update trivue.carnets set used_at = now() where id = v_id
    returning seq into v_seq;
  if not found then
    return jsonb_build_object('unknown', true);
  end if;
  v_start := v_seq;

  for v_note in
    select * from jsonb_to_recordset(p_notes) as n(name text, body text, at bigint)
  loop
    if v_note.name !~ '^[0-9a-f]{64}$' or v_note.at is null
        or v_note.body is null or length(v_note.body) > 6000 then
      raise exception 'note invalide';
    end if;
    -- Une horloge en avance ne doit pas gagner pour toujours.
    insert into trivue.notes as n (carnet, name, body, at, seq)
      values (v_id, v_note.name, v_note.body, least(v_note.at, v_now), v_seq + 1)
      on conflict (carnet, name) do update
        set body = excluded.body, at = excluded.at, seq = excluded.seq
        where excluded.at > n.at;
    if found then
      v_seq := v_seq + 1;
      v_taken := v_taken || v_note.name;
    else
      v_beaten := v_beaten || v_note.name;
    end if;
  end loop;
  if v_seq > v_start then
    if (select count(*) from trivue.notes where carnet = v_id) > 10000 then
      raise exception 'carnet plein';
    end if;
    update trivue.carnets set seq = v_seq where id = v_id;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object('name', p.name, 'body', p.body, 'at', p.at)
      order by p.seq), '[]'), max(p.seq), count(*)
    into v_out, v_last, v_count
    from (
      select name, body, at, seq from trivue.notes
      where carnet = v_id and seq > p_since and name <> all (v_taken)
      order by seq limit 500
    ) p;
  return jsonb_build_object(
    'notes', v_out || coalesce((
      select jsonb_agg(jsonb_build_object('name', name, 'body', body, 'at', at))
      from trivue.notes
      where carnet = v_id and seq <= p_since and name = any (v_beaten)
    ), '[]'),
    'more', v_count = 500,
    'seq', case when v_count = 500 then v_last else v_seq end
  );
end $$;

-- Efface le carnet et tout ce qu'il contient.
create or replace function public.trivue_effacer(p_token text) returns void
language sql security definer set search_path = '' as $$
  delete from trivue.carnets where id = sha256(convert_to(p_token, 'UTF8'));
$$;

revoke all on function public.trivue_sync(text, bigint, jsonb, boolean) from public;
revoke all on function public.trivue_effacer(text) from public;
grant execute on function public.trivue_sync(text, bigint, jsonb, boolean) to anon;
grant execute on function public.trivue_effacer(text) to anon;
