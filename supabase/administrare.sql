-- Interfața de administrator: raportări în baza de date, deciziile de
-- moderare, restaurarea și jurnalul acțiunilor.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ probleme_acces.sql și
-- solutii_acces.sql. Poate fi rulat de mai multe ori.
--
-- Regula: un utilizator obișnuit nu poate face nimic din ce face
-- administratorul, nici ocolind aplicația. Deciziile trec doar prin
-- funcțiile de mai jos, care verifică rolul în baza de date (este_admin()).

-- 1. Raportări: utilizatorii conectați raportează și își văd raportările
--    (politicile raporteaza și citire_raportari din schema.sql). Nimeni nu
--    le modifică direct: deciziile trec prin modereaza_raportare.
revoke all on public.raportari from anon;
revoke insert, update, delete on public.raportari from authenticated;
grant select on public.raportari to authenticated;
grant insert (id_utilizator, tip_continut, id_problema, id_solutie,
              id_comentariu, motiv)
  on public.raportari to authenticated;
grant usage on sequence public.raportari_id_seq to authenticated;

-- 2. Jurnalul: doar citire, și doar pentru administrator (politica
--    admin_jurnal). Se scrie numai din funcțiile de mai jos.
revoke all on public.jurnal_admin from anon;
revoke insert, update, delete on public.jurnal_admin from authenticated;
grant select on public.jurnal_admin to authenticated;

-- 3. Decizia pentru o raportare: păstrează, ascunde sau elimină conținutul,
--    închide toate raportările în examinare ale aceluiași conținut și scrie
--    în jurnal. Totul într-o singură tranzacție.
--    Problemă: ascunsa → stare „ascunsa”, eliminata → stare „eliminata”.
--    Soluție sau comentariu: ascunsa și eliminata → stearsa_la (schema nu
--    are altă stare); diferența rămâne în raportari.decizie.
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

-- 4. Restaurarea unei probleme ascunse, eliminate sau șterse de autor:
--    redevine publicată (o problemă rezolvată rămâne rezolvată).
create or replace function public.restaureaza_problema(
  p_problema bigint,
  p_motiv text
) returns void
language plpgsql security definer set search_path = public as $$
declare
  admin uuid := auth.uid();
  m text := nullif(btrim(p_motiv), '');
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
   where id = p_problema;
  if not found then
    raise exception 'Problema nu există.';
  end if;
  insert into jurnal_admin (id_admin, actiune, detalii)
  values (admin, 'restaurare', format('problema #%s: %s', p_problema, m));
end $$;

-- 5. Cine poate apela funcțiile: implicit, Postgres le dă tuturor
--    (PUBLIC). Le retragem și le dăm doar utilizatorilor conectați; rolul
--    îl verifică apoi funcția însăși.
revoke execute on function public.modereaza_raportare(bigint, decizie_moderare, text) from public, anon;
revoke execute on function public.restaureaza_problema(bigint, text) from public, anon;
grant execute on function public.modereaza_raportare(bigint, decizie_moderare, text) to authenticated;
grant execute on function public.restaureaza_problema(bigint, text) to authenticated;
-- curata_ciorne e doar pentru programarea zilnică (pg_cron), nu pentru aplicație.
revoke execute on function public.curata_ciorne() from public, anon, authenticated;

-- 6. Verificare: drepturile
--    a) Funcțiile: authenticated = true, anon = false.
select p.proname,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('modereaza_raportare', 'restaureaza_problema', 'curata_ciorne')
order by p.proname;

--    b) Drepturile pe raportari și jurnal_admin: authenticated are doar
--       SELECT (INSERT pe raportari e pe coloane); anon nu are nimic.
select table_name, grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and grantee in ('anon', 'authenticated')
  and table_name in ('raportari', 'jurnal_admin')
order by table_name, grantee, privilege_type;

-- 7. Verificarea că un utilizator obișnuit nu poate face nimic din toate
--    acestea este în administrare_verificare.sql (se rulează separat).
