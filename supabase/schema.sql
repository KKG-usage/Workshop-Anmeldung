-- =====================================================================
--  Workshop- & Performance-Anmeldung – Datenbank-Setup für Supabase
--  Einmalig im Supabase-Dashboard unter "SQL Editor" komplett ausführen.
-- =====================================================================

-- ---------- Tabellen ----------

create table if not exists public.angebote (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (char_length(name) between 1 and 120),
  typ           text not null check (typ in ('Workshop', 'Performance')),
  start         time not null,
  ende          time,
  ort           text not null default '' check (char_length(ort) <= 120),
  kapazitaet    integer not null check (kapazitaet between 1 and 100000),
  beschreibung  text not null default '' check (char_length(beschreibung) <= 1000),
  erstellt      timestamptz not null default now()
);

create table if not exists public.anmeldungen (
  id          uuid primary key default gen_random_uuid(),
  angebot_id  uuid not null references public.angebote(id) on delete cascade,
  geraet      text not null check (geraet ~ '^[a-f0-9]{32}$'),  -- anonyme Geräte-Kennung
  zeit        timestamptz not null default now(),
  unique (angebot_id, geraet)                                    -- keine Doppel-Anmeldung
);
create index if not exists anmeldungen_angebot_idx on public.anmeldungen (angebot_id);

-- Wer Admin ist (Benutzer aus Supabase Auth)
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);

-- ---------- Zugriffsschutz (Row Level Security) ----------

alter table public.angebote    enable row level security;
alter table public.anmeldungen enable row level security;
alter table public.admins      enable row level security;

create or replace function public.ist_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- Angebote: alle dürfen lesen, nur Admins ändern
drop policy if exists "angebote lesen" on public.angebote;
create policy "angebote lesen" on public.angebote
  for select using (true);
drop policy if exists "angebote verwalten" on public.angebote;
create policy "angebote verwalten" on public.angebote
  for all to authenticated using (public.ist_admin()) with check (public.ist_admin());

-- Anmeldungen: direkt nur für Admins sichtbar/löschbar.
-- Besucher nutzen ausschließlich die Funktionen unten, damit sie die
-- Geräte-Kennungen anderer nie zu sehen bekommen.
drop policy if exists "anmeldungen admin lesen" on public.anmeldungen;
create policy "anmeldungen admin lesen" on public.anmeldungen
  for select to authenticated using (public.ist_admin());
drop policy if exists "anmeldungen admin loeschen" on public.anmeldungen;
create policy "anmeldungen admin loeschen" on public.anmeldungen
  for delete to authenticated using (public.ist_admin());

drop policy if exists "admins sich selbst sehen" on public.admins;
create policy "admins sich selbst sehen" on public.admins
  for select to authenticated using (user_id = auth.uid());

-- ---------- Funktionen für Besucher ----------

-- Alle Angebote inkl. Belegung; "ich" = dieses Gerät ist angemeldet
create or replace function public.angebote_mit_belegung(p_geraet text default null)
returns table (
  id uuid, name text, typ text, start text, ende text, ort text,
  kapazitaet integer, beschreibung text,
  angemeldet integer, belegung integer, ich boolean
)
language sql stable security definer set search_path = public
as $$
  select a.id, a.name, a.typ,
         to_char(a.start, 'HH24:MI'),
         coalesce(to_char(a.ende, 'HH24:MI'), ''),
         a.ort, a.kapazitaet, a.beschreibung,
         count(r.id)::int,
         round(count(r.id) * 100.0 / a.kapazitaet)::int,
         coalesce(bool_or(r.geraet = p_geraet), false)
  from public.angebote a
  left join public.anmeldungen r on r.angebot_id = a.id
  group by a.id
  order by a.start, a.name;
$$;

create or replace function public.anmelden(p_angebot uuid, p_geraet text)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  if p_geraet is null or p_geraet !~ '^[a-f0-9]{32}$' then
    raise exception 'Ungültige Geräte-Kennung.';
  end if;
  if not exists (select 1 from public.angebote where id = p_angebot) then
    raise exception 'Dieses Angebot gibt es nicht mehr.';
  end if;
  -- Überbuchung ist erlaubt: keine Kapazitätsprüfung
  insert into public.anmeldungen (angebot_id, geraet) values (p_angebot, p_geraet);
exception
  when unique_violation then
    raise exception 'Dieses Gerät ist hier bereits angemeldet.';
end;
$$;

create or replace function public.abmelden(p_angebot uuid, p_geraet text)
returns void
language sql security definer set search_path = public
as $$
  delete from public.anmeldungen where angebot_id = p_angebot and geraet = p_geraet;
$$;

-- ---------- Funktion für Admins ----------

create or replace function public.zuruecksetzen(p_alles boolean)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  if not public.ist_admin() then
    raise exception 'Nur für Admins.';
  end if;
  delete from public.anmeldungen where true;
  if p_alles then
    delete from public.angebote where true;
  end if;
end;
$$;

-- ---------- Rechte ----------

revoke all on function public.angebote_mit_belegung(text) from public;
revoke all on function public.anmelden(uuid, text)        from public;
revoke all on function public.abmelden(uuid, text)        from public;
revoke all on function public.zuruecksetzen(boolean)      from public;
revoke all on function public.ist_admin()                 from public;

grant execute on function public.angebote_mit_belegung(text) to anon, authenticated;
grant execute on function public.anmelden(uuid, text)        to anon, authenticated;
grant execute on function public.abmelden(uuid, text)        to anon, authenticated;
grant execute on function public.zuruecksetzen(boolean)      to authenticated;
grant execute on function public.ist_admin()                 to anon, authenticated;

grant select on public.angebote to anon, authenticated;
grant insert, update, delete on public.angebote to authenticated;
grant select, delete on public.anmeldungen to authenticated;
grant select on public.admins to authenticated;
