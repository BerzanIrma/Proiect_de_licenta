-- Destinația exactă a notificărilor: soluția și comentariul la care se
-- referă (apăsarea notificării derulează la ele și le evidențiază).
-- Se rulează manual în Supabase → SQL Editor, DUPĂ mesaje_notificari.sql.
-- Poate fi rulat de mai multe ori.
--
-- Reguli (aceleași ca în mesaje_notificari.sql):
-- - notificările le creează DOAR triggerele (security definer), niciodată
--   aplicația; utilizatorii nu au INSERT pe „mesaje” și nu pot scrie
--   coloanele noi;
-- - nimeni nu primește notificare pentru propria acțiune sau pentru o
--   acțiune asupra propriului conținut;
-- - la evaluare și la raportare nu se salvează niciun nume;
-- - triggerele NU se recreează: z_mesaj_evaluare_noua rămâne după
--   t_puncte_solutie.
--
-- Notificările deja existente rămân fără id_solutie / id_comentariu;
-- pentru ele aplicația deschide doar problema, ca înainte.

-- 1. Coloanele noi (opționale). Dacă soluția sau comentariul se șterg
--    definitiv, devin null, iar notificarea rămâne.
alter table public.mesaje
  add column if not exists id_solutie bigint
    references public.solutii (id) on delete set null,
  add column if not exists id_comentariu bigint
    references public.comentarii (id) on delete set null;

create index if not exists mesaje_solutie on public.mesaje (id_solutie);
create index if not exists mesaje_comentariu on public.mesaje (id_comentariu);

--    Ce tipuri pot avea destinația:
--    - id_comentariu: doar comentariu_nou și comentariu_la_problema;
--    - id_solutie: doar solutie_noua, cele două tipuri de comentariu și
--      evaluare_noua;
--    - null e permis mereu (notificări vechi sau conținut șters).
--    Nu cerem „id_comentariu ⇒ id_solutie”: la ștergerea definitivă a unei
--    soluții, coloanele se golesc în pași separați, iar o astfel de regulă
--    ar bloca ștergerea.
alter table public.mesaje drop constraint if exists destinatie_dupa_tip;
alter table public.mesaje add constraint destinatie_dupa_tip check (
  (id_comentariu is null
   or tip::text in ('comentariu_nou', 'comentariu_la_problema'))
  and
  (id_solutie is null
   or tip::text in ('solutie_noua', 'comentariu_nou',
                    'comentariu_la_problema', 'evaluare_noua'))
);

-- 2. Drepturi: authenticated poate doar CITI coloanele noi (RLS: doar
--    mesajele lui). Fără INSERT / UPDATE / DELETE.
grant select (id_solutie, id_comentariu) on public.mesaje to authenticated;

-- 3. Soluție nouă → autorul problemei (dacă soluția e a altcuiva), cu
--    soluția nouă ca destinație.
create or replace function public.notifica_solutie_noua()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_autor uuid;
  v_titlu text;
begin
  select p.id_autor, p.titlu into v_autor, v_titlu
    from public.probleme p where p.id = new.id_problema;
  if v_autor is null or v_autor = new.id_autor then
    return new;
  end if;
  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema,
                             nume_autor, id_solutie)
  values (v_autor, 'solutie_noua'::public.tip_mesaj, 'solutie', v_titlu, new.id_problema,
          (select pr.nume from public.profiluri pr where pr.id = new.id_autor), new.id);
  return new;
end $$;

-- 4. Comentariu nou → autorul soluției (comentariu_nou) și autorul
--    problemei (comentariu_la_problema, doar dacă nu e și autorul
--    soluției); autorul comentariului nu primește nimic. Destinația:
--    soluția comentată și comentariul nou.
create or replace function public.notifica_comentariu_nou()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_autor_solutie uuid;
  v_autor_problema uuid;
  v_problema bigint;
  v_titlu text;
  v_nume text;
begin
  select s.id_autor, p.id_autor, p.id, p.titlu
    into v_autor_solutie, v_autor_problema, v_problema, v_titlu
    from public.solutii s join public.probleme p on p.id = s.id_problema
   where s.id = new.id_solutie;
  if v_titlu is null then
    return new;
  end if;
  select pr.nume into v_nume from public.profiluri pr where pr.id = new.id_autor;

  if v_autor_solutie <> new.id_autor then
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema,
                               nume_autor, id_solutie, id_comentariu)
    values (v_autor_solutie, 'comentariu_nou'::public.tip_mesaj, 'solutie', v_titlu, v_problema,
            v_nume, new.id_solutie, new.id);
  end if;

  if v_autor_problema <> new.id_autor and v_autor_problema <> v_autor_solutie then
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema,
                               nume_autor, id_solutie, id_comentariu)
    values (v_autor_problema, 'comentariu_la_problema'::public.tip_mesaj, 'solutie', v_titlu,
            v_problema, v_nume, new.id_solutie, new.id);
  end if;
  return new;
end $$;

-- 5. Evaluare nouă → autorul soluției, cu stelele, punctele și totalul (ca
--    în mesaje_notificari.sql) și soluția evaluată ca destinație. Fără
--    cine a evaluat. Trigger-ul rămâne „z_mesaj_evaluare_noua” (după
--    t_puncte_solutie), deci totalul include punctele noi.
create or replace function public.notifica_evaluare_noua()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_autor uuid;
  v_problema bigint;
  v_titlu text;
  v_regula integer;
  v_puncte integer;
  v_total integer;
begin
  select s.id_autor, p.id, p.titlu into v_autor, v_problema, v_titlu
    from public.solutii s join public.probleme p on p.id = s.id_problema
   where s.id = new.id_solutie;
  if v_autor is null or v_autor = new.id_utilizator then
    return new;
  end if;

  if new.valoare >= 4 then
    select r.puncte into v_regula from public.reguli_puncte r where r.tip = 'solutie_utila';
    if coalesce(v_regula, 0) > 0 then
      v_puncte := v_regula;
      select pr.puncte into v_total from public.profiluri pr where pr.id = v_autor;
    end if;
  end if;

  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema,
                             stele, puncte, total_puncte, id_solutie)
  values (v_autor, 'evaluare_noua'::public.tip_mesaj, 'solutie', v_titlu, v_problema,
          new.valoare, v_puncte, v_total, new.id_solutie);
  return new;
end $$;

-- 6. Funcțiile triggerelor rămân neexecutabile pentru utilizatori
--    (create or replace păstrează drepturile; le repetăm din prudență).
revoke execute on function public.notifica_solutie_noua()   from public, anon, authenticated;
revoke execute on function public.notifica_comentariu_nou() from public, anon, authenticated;
revoke execute on function public.notifica_evaluare_noua()  from public, anon, authenticated;

-- 7. Control.
--    a) Funcțiile: authenticated = false, anon = false; security definer
--       = true.
select p.proname,
       p.prosecdef as security_definer,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('notifica_solutie_noua', 'notifica_comentariu_nou',
                    'notifica_evaluare_noua')
order by p.proname;

--    b) Ordinea triggerelor pe evaluari: t_puncte_solutie înaintea lui
--       z_mesaj_evaluare_noua.
select tgname
from pg_trigger
where tgrelid = 'public.evaluari'::regclass and not tgisinternal
order by tgname;

--    c) Drepturile pe coloanele mesajelor: authenticated are SELECT (și pe
--       id_solutie, id_comentariu) și UPDATE doar pe citit_la; anon nimic.
select grantee, privilege_type, column_name
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'mesaje'
  and grantee in ('anon', 'authenticated')
order by grantee, privilege_type, column_name;
