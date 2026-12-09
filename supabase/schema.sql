-- =====================================================================
--  Workshop- & Performance-Anmeldung – Datenbank-Setup für Supabase
--  Einmalig im Supabase-Dashboard unter "SQL Editor" komplett ausführen.
-- =====================================================================

-- ---------- Tabellen ----------

create table if not exists public.angebote (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (char_length(name) between 1 and 120),
  typ           text not null check (typ in ('Workshop', 'Performance')),
  datum         date not null default ((now() at time zone 'Europe/Berlin')::date),
  start         time not null,
  ende          time,
  ort           text not null default '' check (char_length(ort) <= 120),
  kapazitaet    integer check (kapazitaet between 1 and 100000),          -- leer = ohne Begrenzung
  beschreibung  text not null default '' check (char_length(beschreibung) <= 1000),
  erstellt      timestamptz not null default now()
);

-- Für Datenbanken aus einer älteren Version (Skript darf mehrfach laufen)
alter table public.angebote
  add column if not exists datum date not null default ((now() at time zone 'Europe/Berlin')::date);
alter table public.angebote alter column kapazitaet drop not null;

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

-- ---------- Schutz gegen Missbrauch ----------

-- Einstellungen (genau eine Zeile)
create table if not exists public.einstellungen (
  id              integer primary key default 1 check (id = 1),
  max_pro_geraet  integer check (max_pro_geraet between 1 and 1000)   -- leer = unbegrenzt
);
insert into public.einstellungen (id, max_pro_geraet) values (1, 5) on conflict (id) do nothing;

alter table public.einstellungen enable row level security;
drop policy if exists "einstellungen lesen" on public.einstellungen;
create policy "einstellungen lesen" on public.einstellungen
  for select using (true);
drop policy if exists "einstellungen aendern" on public.einstellungen;
create policy "einstellungen aendern" on public.einstellungen
  for update to authenticated using (public.ist_admin()) with check (public.ist_admin());

grant select on public.einstellungen to anon, authenticated;
grant update on public.einstellungen to authenticated;

-- Protokoll der letzten Klicks (nur für die Bremse, wird nach 10 Minuten gelöscht)
create table if not exists public.klicks (
  geraet  text not null,
  zeit    timestamptz not null default now()
);
create index if not exists klicks_geraet_idx on public.klicks (geraet, zeit);
create index if not exists klicks_zeit_idx on public.klicks (zeit);
alter table public.klicks enable row level security;   -- keine Policies: kein direkter Zugriff

-- Bremse: wirft einen Fehler bei mehr als 10 Aktionen pro Minute
create or replace function public.bremse(p_geraet text)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  delete from public.klicks where zeit < now() - interval '10 minutes';
  if (select count(*) from public.klicks
      where geraet = p_geraet and zeit > now() - interval '1 minute') >= 10 then
    raise exception 'Zu viele Klicks in kurzer Zeit. Bitte eine Minute warten.';
  end if;
  insert into public.klicks (geraet) values (p_geraet);
end;
$$;

-- ---------- Funktionen für Besucher ----------

-- Zeitpunkt, ab dem ein Angebot als vorbei gilt: Endzeit, ohne Endzeit der Beginn.
-- Gerechnet wird in deutscher Zeit.
create or replace function public.ist_vorbei(p_datum date, p_start time, p_ende time)
returns boolean
language sql stable set search_path = public
as $$
  select (p_datum + coalesce(p_ende, p_start)) <= (now() at time zone 'Europe/Berlin');
$$;

-- Alte Version (ohne Datum) entfernen, da sich die Rückgabe geändert hat
drop function if exists public.angebote_mit_belegung(text);

-- Angebote inkl. Belegung. Vergangene Angebote nur mit p_alle = true (Admin-Bereich).
-- "ich" = dieses Gerät ist angemeldet; belegung ist leer bei Angeboten ohne Begrenzung.
create or replace function public.angebote_mit_belegung(p_geraet text default null, p_alle boolean default false)
returns table (
  id uuid, name text, typ text, datum text, start text, ende text, ort text,
  kapazitaet integer, beschreibung text,
  angemeldet integer, belegung integer, ich boolean,
  laeuft boolean, vorbei boolean
)
language sql stable security definer set search_path = public
as $$
  select a.id, a.name, a.typ,
         to_char(a.datum, 'YYYY-MM-DD'),
         to_char(a.start, 'HH24:MI'),
         coalesce(to_char(a.ende, 'HH24:MI'), ''),
         a.ort, a.kapazitaet, a.beschreibung,
         count(r.id)::int,
         case when a.kapazitaet is null then null
              else round(count(r.id) * 100.0 / a.kapazitaet)::int end,
         coalesce(bool_or(r.geraet = p_geraet), false),
         (a.datum + a.start) <= (now() at time zone 'Europe/Berlin')
           and not public.ist_vorbei(a.datum, a.start, a.ende),
         public.ist_vorbei(a.datum, a.start, a.ende)
  from public.angebote a
  left join public.anmeldungen r on r.angebot_id = a.id
  where p_alle or not public.ist_vorbei(a.datum, a.start, a.ende)
  group by a.id
  order by a.datum, a.start, a.name;
$$;

create or replace function public.anmelden(p_angebot uuid, p_geraet text)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v public.angebote;
  v_max integer;
begin
  if p_geraet is null or p_geraet !~ '^[a-f0-9]{32}$' then
    raise exception 'Ungültige Geräte-Kennung.';
  end if;
  -- Gleichzeitige Anfragen desselben Geräts nacheinander abarbeiten
  perform pg_advisory_xact_lock(hashtext(p_geraet));
  perform public.bremse(p_geraet);
  select * into v from public.angebote where id = p_angebot;
  if not found then
    raise exception 'Dieses Angebot gibt es nicht mehr.';
  end if;
  if public.ist_vorbei(v.datum, v.start, v.ende) then
    raise exception 'Die Anmeldung für dieses Angebot ist geschlossen.';
  end if;
  -- Höchstzahl: gezählt werden nur Anmeldungen für Angebote, die noch nicht vorbei sind
  select max_pro_geraet into v_max from public.einstellungen where id = 1;
  if v_max is not null and (
      select count(*) from public.anmeldungen r
      join public.angebote a on a.id = r.angebot_id
      where r.geraet = p_geraet and not public.ist_vorbei(a.datum, a.start, a.ende)
    ) >= v_max then
    raise exception 'Du kannst dich höchstens für % Angebote anmelden. Melde dich zuerst woanders ab.', v_max;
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
language plpgsql security definer set search_path = public
as $$
begin
  if p_geraet is null or p_geraet !~ '^[a-f0-9]{32}$' then
    raise exception 'Ungültige Geräte-Kennung.';
  end if;
  perform pg_advisory_xact_lock(hashtext(p_geraet));
  perform public.bremse(p_geraet);
  delete from public.anmeldungen where angebot_id = p_angebot and geraet = p_geraet;
end;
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

revoke all on function public.angebote_mit_belegung(text, boolean) from public;
revoke all on function public.ist_vorbei(date, time, time)        from public;
revoke all on function public.anmelden(uuid, text)        from public;
revoke all on function public.bremse(text)                from public;
revoke all on function public.abmelden(uuid, text)        from public;
revoke all on function public.zuruecksetzen(boolean)      from public;
revoke all on function public.ist_admin()                 from public;

grant execute on function public.angebote_mit_belegung(text, boolean) to anon, authenticated;
grant execute on function public.ist_vorbei(date, time, time)        to anon, authenticated;
grant execute on function public.anmelden(uuid, text)        to anon, authenticated;
grant execute on function public.abmelden(uuid, text)        to anon, authenticated;
grant execute on function public.zuruecksetzen(boolean)      to authenticated;
grant execute on function public.ist_admin()                 to anon, authenticated;

grant select on public.angebote to anon, authenticated;
grant insert, update, delete on public.angebote to authenticated;
grant select, delete on public.anmeldungen to authenticated;
grant select on public.admins to authenticated;
