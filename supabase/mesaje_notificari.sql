-- Notificări noi în aplicație (clopoțelul): raportare nouă (pentru
-- administratori), soluție nouă, comentariu nou (la autorul soluției și la
-- autorul problemei), evaluare nouă (stele, puncte, total) și nivel nou.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ mesaje_sistem.sql. Poate
-- fi rulat de mai multe ori.
--
-- Reguli:
-- - notificările le creează DOAR triggerele de mai jos (security definer),
--   niciodată aplicația; utilizatorii nu au INSERT pe „mesaje”;
-- - nimeni nu primește notificare pentru o acțiune asupra propriului
--   conținut și nici pentru propria acțiune;
-- - numele: doar la soluție nouă și comentariu nou (aplicația arată deja
--   public numele autorului lângă fiecare soluție și comentariu); se
--   salvează în rând, cum era în momentul acțiunii. La evaluare și la
--   raportare NU se salvează niciun nume și niciun id al altui utilizator;
-- - id_problema leagă notificarea de problemă (apăsarea o deschide); dacă
--   problema e ștearsă definitiv, devine null, iar notificarea rămâne;
-- - stelele, punctele și totalul se salvează în rând, nu se recalculează
--   la afișare;
-- - textul se afișează din app_ro.arb / app_ru.arb, în limba destinatarului.
--
-- Fără notificare la +5 pentru problemă rezolvată: autorul își marchează
-- singur problema (acțiune asupra propriului conținut).

-- 1. Tipurile noi.
--    Notă: o valoare nouă de enum nu poate fi folosită în aceeași tranzacție
--    în care a fost adăugată. De aceea, mai jos, regula compară tip::text,
--    iar funcțiile folosesc valorile noi doar când rulează (după ce scriptul
--    s-a terminat).
alter type public.tip_mesaj add value if not exists 'raportare_noua';
alter type public.tip_mesaj add value if not exists 'solutie_noua';
alter type public.tip_mesaj add value if not exists 'comentariu_nou';
alter type public.tip_mesaj add value if not exists 'comentariu_la_problema';
alter type public.tip_mesaj add value if not exists 'evaluare_noua';
alter type public.tip_mesaj add value if not exists 'nivel_nou';

-- 2. Coloanele noi (toate opționale) și relaxarea celor două coloane care
--    nu au sens pentru nivel_nou.
alter table public.mesaje
  add column if not exists id_problema bigint
    references public.probleme (id) on delete set null,
  add column if not exists nume_autor text,
  add column if not exists stele smallint,
  add column if not exists puncte integer,
  add column if not exists total_puncte integer,
  add column if not exists nivel text;

alter table public.mesaje alter column tip_continut drop not null;
alter table public.mesaje alter column titlu_problema drop not null;

create index if not exists mesaje_problema on public.mesaje (id_problema);

--    Ce date are fiecare tip:
--    - nivel_nou: doar nivelul (Silver / Gold);
--    - evaluare_noua: stelele (1–5); la 4–5 stele, punctele (> 0) și
--      totalul de după acordare; fără nume;
--    - solutie_noua, comentariu_nou, comentariu_la_problema: numele
--      autorului acțiunii (poate lipsi), fără stele, puncte, nivel;
--    - restul (pasul 13 și raportare_noua): fără nume, stele, puncte, nivel.
--    Toate, în afară de nivel_nou, au tipul conținutului și titlul.
alter table public.mesaje drop constraint if exists date_dupa_tip;
alter table public.mesaje add constraint date_dupa_tip check (
  case
    when tip::text = 'nivel_nou' then
      nivel in ('Silver', 'Gold')
      and tip_continut is null and titlu_problema is null
      and nume_autor is null and stele is null
      and puncte is null and total_puncte is null
    when tip::text = 'evaluare_noua' then
      stele between 1 and 5
      and tip_continut is not null and titlu_problema is not null
      and nume_autor is null and nivel is null
      and ((puncte is null and total_puncte is null)
           or (stele >= 4 and puncte > 0 and total_puncte >= puncte))
    when tip::text in ('solutie_noua', 'comentariu_nou', 'comentariu_la_problema') then
      tip_continut is not null and titlu_problema is not null
      and stele is null and puncte is null and total_puncte is null
      and nivel is null
    else
      tip_continut is not null and titlu_problema is not null
      and nume_autor is null and stele is null
      and puncte is null and total_puncte is null and nivel is null
  end
);

-- 3. Drepturi: utilizatorul poate citi și coloanele noi ale mesajelor lui
--    (RLS: doar ale lui). Nimic altceva nu se schimbă: tot doar UPDATE pe
--    citit_la, fără INSERT / DELETE.
grant select (id_problema, nume_autor, stele, puncte, total_puncte, nivel)
  on public.mesaje to authenticated;

-- 4. Raportare nouă → fiecare administrator (în afară de cel care a
--    raportat), câte o notificare pentru fiecare raportare. Mesajul conține
--    doar tipul conținutului, titlul și problema: nici raportorul, nici
--    autorul conținutului. Autorul raportat nu primește nimic aici (află
--    doar decizia administratorului, prin mesajele din mesaje_sistem.sql).
create or replace function public.notifica_raportare_noua()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_problema bigint;
  v_titlu text;
begin
  if new.tip_continut = 'problema' then
    select p.id, p.titlu into v_problema, v_titlu
      from public.probleme p where p.id = new.id_problema;
  elsif new.tip_continut = 'solutie' then
    select p.id, p.titlu into v_problema, v_titlu
      from public.solutii s join public.probleme p on p.id = s.id_problema
     where s.id = new.id_solutie;
  else
    select p.id, p.titlu into v_problema, v_titlu
      from public.comentarii c
      join public.solutii s on s.id = c.id_solutie
      join public.probleme p on p.id = s.id_problema
     where c.id = new.id_comentariu;
  end if;
  if v_titlu is null then
    return new;
  end if;

  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema)
  select a.id, 'raportare_noua'::public.tip_mesaj, new.tip_continut, v_titlu, v_problema
    from public.profiluri a
   where a.rol = 'administrator'
     and a.id <> new.id_utilizator;
  return new;
end $$;

-- 5. Soluție nouă → autorul problemei, dacă soluția e a altcuiva; cu
--    numele autorului soluției (public lângă soluție în aplicație).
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
  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema, nume_autor)
  values (v_autor, 'solutie_noua'::public.tip_mesaj, 'solutie', v_titlu, new.id_problema,
          (select pr.nume from public.profiluri pr where pr.id = new.id_autor));
  return new;
end $$;

-- 6. Comentariu nou (comentariile există doar la soluții), cu numele
--    autorului comentariului (public lângă comentariu în aplicație):
--    - autorul soluției primește comentariu_nou;
--    - autorul problemei primește comentariu_la_problema, doar dacă nu e el
--      autorul soluției (atunci are deja comentariu_nou: o singură
--      notificare);
--    - autorul comentariului nu primește nimic.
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
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema, nume_autor)
    values (v_autor_solutie, 'comentariu_nou'::public.tip_mesaj, 'solutie', v_titlu, v_problema, v_nume);
  end if;

  if v_autor_problema <> new.id_autor and v_autor_problema <> v_autor_solutie then
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema, nume_autor)
    values (v_autor_problema, 'comentariu_la_problema'::public.tip_mesaj, 'solutie', v_titlu, v_problema, v_nume);
  end if;
  return new;
end $$;

-- 7. Evaluare nouă → autorul soluției, cu stelele primite; la 4–5 stele și
--    punctele acordate (aceeași regulă ca puncte_solutie_utila din
--    schema.sql, citită în aceeași tranzacție) și totalul lui de puncte de
--    după acordare. Fără cine a evaluat. (Autoevaluarea e deja oprită de
--    trigger-ul fara_autoevaluare; o evaluare nu se poate modifica sau
--    repeta, deci nu apar dubluri.)
--
--    IMPORTANT: Postgres rulează triggerele AFTER INSERT ale aceluiași
--    tabel în ordinea alfabetică a numelor. Trigger-ul se numește
--    „z_mesaj_evaluare_noua”, ca să ruleze DUPĂ „t_puncte_solutie” (care
--    adaugă punctele) și totalul citit să le includă. Nu-l redenumi.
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
                             stele, puncte, total_puncte)
  values (v_autor, 'evaluare_noua'::public.tip_mesaj, 'solutie', v_titlu, v_problema,
          new.valoare, v_puncte, v_total);
  return new;
end $$;

-- 8. Nivel nou → utilizatorul care a urcat la Silver sau Gold (pragurile din
--    nivel_reputatie). Doar la urcare, o singură dată pe trecere.
create or replace function public.notifica_nivel_nou()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_vechi text := public.nivel_reputatie(old.puncte);
  v_nou text := public.nivel_reputatie(new.puncte);
begin
  if new.puncte > old.puncte
     and v_nou is distinct from v_vechi
     and v_nou in ('Silver', 'Gold') then
    insert into public.mesaje (id_destinatar, tip, nivel)
    values (new.id, 'nivel_nou'::public.tip_mesaj, v_nou);
  end if;
  return new;
end $$;

-- 9. Triggerele (după inserare / modificare, în aceeași tranzacție).
drop trigger if exists mesaj_raportare_noua on public.raportari;
create trigger mesaj_raportare_noua
  after insert on public.raportari
  for each row execute function public.notifica_raportare_noua();

drop trigger if exists mesaj_solutie_noua on public.solutii;
create trigger mesaj_solutie_noua
  after insert on public.solutii
  for each row execute function public.notifica_solutie_noua();

drop trigger if exists mesaj_comentariu_nou on public.comentarii;
create trigger mesaj_comentariu_nou
  after insert on public.comentarii
  for each row execute function public.notifica_comentariu_nou();

-- Numele începe cu „z_”: rulează după t_puncte_solutie (vezi punctul 7).
drop trigger if exists z_mesaj_evaluare_noua on public.evaluari;
create trigger z_mesaj_evaluare_noua
  after insert on public.evaluari
  for each row execute function public.notifica_evaluare_noua();

drop trigger if exists mesaj_nivel_nou on public.profiluri;
create trigger mesaj_nivel_nou
  after update of puncte on public.profiluri
  for each row execute function public.notifica_nivel_nou();

-- 10. Funcțiile triggerelor nu pot fi apelate direct de nimeni dintre
--     utilizatori.
revoke execute on function public.notifica_raportare_noua() from public, anon, authenticated;
revoke execute on function public.notifica_solutie_noua()   from public, anon, authenticated;
revoke execute on function public.notifica_comentariu_nou() from public, anon, authenticated;
revoke execute on function public.notifica_evaluare_noua()  from public, anon, authenticated;
revoke execute on function public.notifica_nivel_nou()      from public, anon, authenticated;

-- 11. Control.
--     a) Funcțiile noi: authenticated = false, anon = false.
select p.proname,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('notifica_raportare_noua', 'notifica_solutie_noua',
                    'notifica_comentariu_nou', 'notifica_evaluare_noua',
                    'notifica_nivel_nou')
order by p.proname;

--     b) Ordinea triggerelor pe evaluari: t_puncte_solutie înaintea lui
--        z_mesaj_evaluare_noua.
select tgname
from pg_trigger
where tgrelid = 'public.evaluari'::regclass and not tgisinternal
order by tgname;

--     c) Drepturile pe mesaje: authenticated doar SELECT (pe coloane) și
--        UPDATE (citit_la); nimic pentru anon.
select grantee, privilege_type, column_name
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'mesaje'
  and grantee in ('anon', 'authenticated')
order by grantee, privilege_type, column_name;
