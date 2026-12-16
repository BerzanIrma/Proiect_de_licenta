-- Mesajele de sistem: notificări în aplicație când administratorul decide o
-- raportare sau restaurează o problemă.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ administrare.sql. Poate
-- fi rulat de mai multe ori.
--
-- Mesajele NU se salvează traduse: se salvează tipul și datele, iar
-- aplicația afișează textul în limba destinatarului (app_ro.arb /
-- app_ru.arb). Motivul administratorului rămâne în limba în care a fost
-- scris.
--
-- Regula: utilizatorul își citește doar mesajele lui și poate schimba doar
-- data citirii. Mesajele le scriu numai modereaza_raportare și
-- restaureaza_problema, în aceeași tranzacție cu decizia. Autorul nu află
-- cine a raportat; raportorul nu află cine e autorul (mesajul nu păstrează
-- nici id-ul conținutului, nici al altui utilizator).

-- 1. Tipul mesajului.
do $$
begin
  create type tip_mesaj as enum (
    'continut_ascuns',              -- autorului: conținutul lui a fost ascuns
    'continut_eliminat',            -- autorului: conținutul lui a fost eliminat
    'continut_restaurat',           -- autorului: problema lui a fost restaurată
    'raportare_rezolvata_actiune',  -- raportorului: conținutul a fost ascuns/eliminat
    'raportare_rezolvata_pastrata'  -- raportorului: conținutul a fost păstrat
  );
exception when duplicate_object then null;
end $$;

-- 2. Tabelul.
create table if not exists public.mesaje (
  id             bigint generated always as identity primary key,
  id_destinatar  uuid not null references public.profiluri (id) on delete cascade,
  tip            tip_mesaj not null,
  tip_continut   tip_continut not null,
  titlu_problema text not null,
  motiv          text,
  creat_la       timestamptz not null default now(),
  citit_la       timestamptz,
  -- Motivul administratorului merge doar la autor, niciodată la raportor.
  constraint motiv_doar_pentru_autor check (
    motiv is null
    or tip in ('continut_ascuns', 'continut_eliminat', 'continut_restaurat')
  ),
  -- Restaurarea privește doar probleme.
  constraint restaurare_doar_problema check (
    tip <> 'continut_restaurat' or tip_continut = 'problema'
  ),
  constraint citit_dupa_creare check (citit_la is null or citit_la >= creat_la)
);

create index if not exists mesaje_destinatar_data
  on public.mesaje (id_destinatar, creat_la desc);
create index if not exists mesaje_necitite
  on public.mesaje (id_destinatar) where citit_la is null;

-- 3. Data citirii o pune serverul, nu telefonul (ceasul telefonului poate
--    fi greșit) și, odată pusă, nu se mai schimbă: utilizatorul doar
--    marchează mesajul ca citit.
create or replace function public.mesaje_data_citirii()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.citit_la is not null then
    new.citit_la := old.citit_la;
  elsif new.citit_la is not null then
    new.citit_la := greatest(now(), old.creat_la);
  end if;
  return new;
end;
$$;
revoke execute on function public.mesaje_data_citirii() from public, anon, authenticated;

drop trigger if exists mesaje_data_citirii on public.mesaje;
create trigger mesaje_data_citirii
  before update on public.mesaje
  for each row execute function public.mesaje_data_citirii();

-- 4. Drepturi: RLS strict, citire doar a propriilor mesaje, modificare doar
--    a coloanei citit_la, pe propriile mesaje. Fără insert, delete,
--    truncate, references sau trigger pentru nimeni dintre utilizatori.
alter table public.mesaje enable row level security;

revoke all on public.mesaje from public, anon, authenticated;
-- Supabase dă implicit toate drepturile și rolului service_role: îi
-- retragem pe cele interzise (truncate, references, trigger).
revoke truncate, references, trigger on public.mesaje from service_role;
grant select (id, id_destinatar, tip, tip_continut, titlu_problema, motiv,
              creat_la, citit_la)
  on public.mesaje to authenticated;
grant update (citit_la) on public.mesaje to authenticated;

drop policy if exists mesajele_mele on public.mesaje;
create policy mesajele_mele on public.mesaje
  for select to authenticated
  using (id_destinatar = auth.uid());

drop policy if exists citeste_mesajele_mele on public.mesaje;
create policy citeste_mesajele_mele on public.mesaje
  for update to authenticated
  using (id_destinatar = auth.uid())
  with check (id_destinatar = auth.uid());

-- 5. Decizia pentru o raportare (din administrare.sql), plus mesajele.
--    Tot ce făcea înainte rămâne neschimbat. În plus, în aceeași tranzacție:
--    - autorul primește continut_ascuns / continut_eliminat, cu titlul
--      problemei și motivul (la „păstrat” nu primește nimic);
--    - fiecare utilizator cu raportare în examinare pentru același conținut
--      primește raportare_rezolvata_actiune / _pastrata, fără motiv și fără
--      date despre autor. Dacă autorul și-a raportat singur conținutul,
--      primește doar mesajul de autor.
create or replace function public.modereaza_raportare(
  p_raportare bigint,
  p_decizie decizie_moderare,
  p_motiv text
) returns void
language plpgsql security definer set search_path = public as $$
declare
  r raportari%rowtype;
  admin uuid := auth.uid();
  m text := nullif(btrim(p_motiv), '');
  v_autor uuid;
  v_titlu text;
begin
  if not coalesce(este_admin(), false) then
    raise exception 'Doar administratorul poate face această acțiune.'
      using errcode = '42501';
  end if;
  if m is null or char_length(m) < 3 then
    raise exception 'Scrie motivul deciziei (cel puțin 3 caractere).';
  end if;
  select * into r from raportari where id = p_raportare for update;
  if not found then
    raise exception 'Raportarea nu există.';
  end if;
  if r.stare <> 'in_examinare' then
    raise exception 'Raportarea a fost deja rezolvată.';
  end if;

  -- Autorul conținutului și titlul problemei (copie pentru mesaje).
  if r.tip_continut = 'problema' then
    select p.id_autor, p.titlu into v_autor, v_titlu
      from probleme p where p.id = r.id_problema;
  elsif r.tip_continut = 'solutie' then
    select s.id_autor, p.titlu into v_autor, v_titlu
      from solutii s join probleme p on p.id = s.id_problema
     where s.id = r.id_solutie;
  else
    select c.id_autor, p.titlu into v_autor, v_titlu
      from comentarii c
      join solutii s on s.id = c.id_solutie
      join probleme p on p.id = s.id_problema
     where c.id = r.id_comentariu;
  end if;

  if p_decizie <> 'pastrata' then
    if r.tip_continut = 'problema' then
      update probleme
         set stare = (case p_decizie when 'ascunsa' then 'ascunsa' else 'eliminata' end)::stare_problema
       where id = r.id_problema;
    elsif r.tip_continut = 'solutie' then
      update solutii set stearsa_la = coalesce(stearsa_la, now())
       where id = r.id_solutie;
    else
      update comentarii set stearsa_la = coalesce(stearsa_la, now())
       where id = r.id_comentariu;
    end if;
  end if;

  -- Mesajele pentru raportori: înainte de închiderea raportărilor, cât timp
  -- sunt încă „în examinare”.
  if v_titlu is not null then
    insert into mesaje (id_destinatar, tip, tip_continut, titlu_problema)
    select distinct ra.id_utilizator,
           (case when p_decizie = 'pastrata'
                 then 'raportare_rezolvata_pastrata'
                 else 'raportare_rezolvata_actiune' end)::tip_mesaj,
           r.tip_continut,
           v_titlu
      from raportari ra
     where ra.stare = 'in_examinare'
       and ra.tip_continut = r.tip_continut
       and ra.id_problema is not distinct from r.id_problema
       and ra.id_solutie is not distinct from r.id_solutie
       and ra.id_comentariu is not distinct from r.id_comentariu
       and ra.id_utilizator is distinct from v_autor;

    -- Mesajul pentru autor, doar dacă i s-a întâmplat ceva.
    if p_decizie <> 'pastrata' and v_autor is not null then
      insert into mesaje (id_destinatar, tip, tip_continut, titlu_problema, motiv)
      values (v_autor,
              (case p_decizie when 'ascunsa' then 'continut_ascuns'
                              else 'continut_eliminat' end)::tip_mesaj,
              r.tip_continut, v_titlu, m);
    end if;
  end if;

  update raportari
     set stare = (case when p_decizie = 'pastrata' then 'respinsa' else 'acceptata' end)::stare_raportare,
         decizie = p_decizie,
         motiv_decizie = m,
         data_decizie = now(),
         id_admin = admin
   where stare = 'in_examinare'
     and tip_continut = r.tip_continut
     and id_problema is not distinct from r.id_problema
     and id_solutie is not distinct from r.id_solutie
     and id_comentariu is not distinct from r.id_comentariu;

  insert into jurnal_admin (id_admin, actiune, detalii)
  values (admin, 'moderare: ' || p_decizie,
          format('%s #%s: %s', r.tip_continut,
                 coalesce(r.id_problema, r.id_solutie, r.id_comentariu), m));
end $$;

-- 6. Restaurarea unei probleme (din administrare.sql), plus mesajul pentru
--    autor: continut_restaurat, cu titlul și motivul. Raportorii nu
--    primesc mesaj la restaurare.
create or replace function public.restaureaza_problema(
  p_problema bigint,
  p_motiv text
) returns void
language plpgsql security definer set search_path = public as $$
declare
  admin uuid := auth.uid();
  m text := nullif(btrim(p_motiv), '');
  v_autor uuid;
  v_titlu text;
begin
  if not coalesce(este_admin(), false) then
    raise exception 'Doar administratorul poate face această acțiune.'
      using errcode = '42501';
  end if;
  if m is null or char_length(m) < 3 then
    raise exception 'Scrie motivul deciziei (cel puțin 3 caractere).';
  end if;
  update probleme
     set stare = (case when stare in ('ascunsa', 'eliminata') then 'publicata' else stare::text end)::stare_problema,
         stearsa_la = null
   where id = p_problema
  returning id_autor, titlu into v_autor, v_titlu;
  if not found then
    raise exception 'Problema nu există.';
  end if;

  insert into mesaje (id_destinatar, tip, tip_continut, titlu_problema, motiv)
  values (v_autor, 'continut_restaurat', 'problema', v_titlu, m);

  insert into jurnal_admin (id_admin, actiune, detalii)
  values (admin, 'restaurare', format('problema #%s: %s', p_problema, m));
end $$;

-- Aceleași drepturi ca în administrare.sql: doar utilizatorii conectați le
-- pot apela, iar rolul de administrator îl verifică funcția însăși.
revoke execute on function public.modereaza_raportare(bigint, decizie_moderare, text) from public, anon;
revoke execute on function public.restaureaza_problema(bigint, text) from public, anon;
grant execute on function public.modereaza_raportare(bigint, decizie_moderare, text) to authenticated;
grant execute on function public.restaureaza_problema(bigint, text) to authenticated;

-- 7. Curățarea mesajelor mai vechi de 90 de zile (citite sau nu). Întoarce
--    câte mesaje a șters. NU e programată: se poate rula manual din SQL
--    Editor (select public.curata_mesaje();) sau, mai târziu, cu pg_cron.
--    Utilizatorii (authenticated, anon) nu o pot apela.
create or replace function public.curata_mesaje()
returns integer
language plpgsql security definer set search_path = '' as $$
declare
  n integer;
begin
  delete from public.mesaje where creat_la < now() - interval '90 days';
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.curata_mesaje() from public, anon, authenticated;

-- 8. Control.
--    a) Funcțiile: modereaza_raportare / restaureaza_problema →
--       authenticated = true, anon = false; curata_mesaje și
--       mesaje_data_citirii → ambele false.
select p.proname,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('modereaza_raportare', 'restaureaza_problema',
                    'curata_mesaje', 'mesaje_data_citirii')
order by p.proname;

--    b) Drepturile pe mesaje: authenticated doar SELECT (pe coloane) și
--       UPDATE (citit_la); nimic pentru anon.
select grantee, privilege_type, column_name
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'mesaje'
  and grantee in ('anon', 'authenticated')
order by grantee, privilege_type, column_name;
