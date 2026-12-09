-- =====================================================================
--  Update: Datum für Angebote, Kapazität optional,
--  vergangene Angebote ausblenden und Anmeldung sperren
--
--  Einmalig im Supabase-Dashboard unter "SQL Editor" komplett ausführen.
--  Bestehende Angebote und Anmeldungen bleiben erhalten.
--  Bestehende Angebote bekommen das heutige Datum (im Admin-Bereich änderbar).
-- =====================================================================

alter table public.angebote
  add column if not exists datum date not null default ((now() at time zone 'Europe/Berlin')::date);
alter table public.angebote alter column kapazitaet drop not null;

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
begin
  if p_geraet is null or p_geraet !~ '^[a-f0-9]{32}$' then
    raise exception 'Ungültige Geräte-Kennung.';
  end if;
  select * into v from public.angebote where id = p_angebot;
  if not found then
    raise exception 'Dieses Angebot gibt es nicht mehr.';
  end if;
  if public.ist_vorbei(v.datum, v.start, v.ende) then
    raise exception 'Die Anmeldung für dieses Angebot ist geschlossen.';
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

revoke all on function public.angebote_mit_belegung(text, boolean) from public;
revoke all on function public.ist_vorbei(date, time, time)        from public;
grant execute on function public.angebote_mit_belegung(text, boolean) to anon, authenticated;
grant execute on function public.ist_vorbei(date, time, time)        to anon, authenticated;
revoke all on function public.anmelden(uuid, text) from public;
revoke all on function public.abmelden(uuid, text) from public;
grant execute on function public.anmelden(uuid, text) to anon, authenticated;
grant execute on function public.abmelden(uuid, text) to anon, authenticated;
