-- =====================================================================
--  Update 2: Schutz gegen Missbrauch
--   - Höchstzahl an Anmeldungen pro Gerät (im Admin-Bereich einstellbar)
--   - Bremse: höchstens 10 An-/Abmeldungen pro Gerät und Minute
--
--  Einmalig im Supabase-Dashboard unter "SQL Editor" komplett ausführen.
--  Bestehende Angebote und Anmeldungen bleiben erhalten.
--  Das Skript darf auch mehrfach ausgeführt werden.
-- =====================================================================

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

revoke all on function public.bremse(text) from public;
revoke all on function public.anmelden(uuid, text) from public;
revoke all on function public.abmelden(uuid, text) from public;
grant execute on function public.anmelden(uuid, text) to anon, authenticated;
grant execute on function public.abmelden(uuid, text) to anon, authenticated;
