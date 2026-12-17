-- Voturile la comentarii (like / dislike) pe server și notificările lor.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ mesaje_destinatie.sql.
-- Poate fi rulat de mai multe ori.
--
-- Până acum voturile stăteau doar pe telefonul celui care vota. De acum:
-- - votul se salvează în „voturi_comentarii”, DOAR prin funcția
--   voteaza_comentariu (adaugă / retrage / schimbă votul); nimeni nu scrie
--   și nu citește direct tabelul;
-- - numerele (like-uri, dislike-uri și votul tău) vin din funcția
--   rezumat_voturi_comentarii, care nu spune NICIODATĂ cine a votat;
-- - autorul comentariului primește like_comentariu, cu numele celui care a
--   dat like (salvat în nume_autor; îl citește doar destinatarul, ca la
--   soluție nouă); la dislike NU se creează nicio notificare;
-- - votul retras → notificarea se șterge (și dacă era citită); like
--   schimbat în dislike → notificarea de like se șterge; dislike schimbat
--   în like → apare o notificare de like, necitită;
-- - nimeni nu-și poate vota propriul comentariu, deci nu primește
--   notificare pentru propria acțiune.
--
-- Voturile vechi, de pe telefoane, nu se mută pe server.

-- 1. Tipurile noi de notificare.
--    Notă: o valoare nouă de enum nu poate fi folosită în aceeași tranzacție
--    în care a fost adăugată; de aceea regulile compară tip::text, iar
--    funcțiile folosesc valorile noi doar când rulează.
alter type public.tip_mesaj add value if not exists 'like_comentariu';

-- 2. Tabelul voturilor: cel mult un vot pe utilizator și comentariu. Se
--    șterg odată cu comentariul (ștergere definitivă) sau cu utilizatorul.
create table if not exists public.voturi_comentarii (
  id bigserial primary key,
  id_comentariu bigint not null references public.comentarii (id) on delete cascade,
  id_utilizator uuid not null references public.profiluri (id) on delete cascade,
  "like" boolean not null,
  creat_la timestamptz not null default now(),
  unique (id_comentariu, id_utilizator)
);

-- RLS pornit și fără nicio politică: fără funcțiile de mai jos, nimeni (în
-- afară de proprietar) nu vede și nu scrie nimic.
alter table public.voturi_comentarii enable row level security;
revoke all on public.voturi_comentarii from public, anon, authenticated;
revoke truncate, references, trigger on public.voturi_comentarii from service_role;
revoke all on sequence public.voturi_comentarii_id_seq from public, anon, authenticated;

-- 3. Legătura notificării cu votul: când votul dispare (retras sau șters
--    cu comentariul), dispare și notificarea. Coloana NU se dă spre citire
--    utilizatorilor (drepturile pe „mesaje” sunt pe coloane), deci
--    destinatarul nu poate afla cine a votat.
alter table public.mesaje
  add column if not exists id_vot bigint
    references public.voturi_comentarii (id) on delete cascade;

create index if not exists mesaje_vot on public.mesaje (id_vot);

--    Notificarea de like are mereu votul ei; celelalte, niciodată.
alter table public.mesaje drop constraint if exists vot_dupa_tip;
alter table public.mesaje add constraint vot_dupa_tip check (
  case
    when tip::text = 'like_comentariu' then id_vot is not null
    else id_vot is null
  end
);

--    Datele fiecărui tip (din mesaje_notificari.sql), extinse: like_comentariu
--    poate avea numele celui care a dat like, ca soluția nouă și comentariile.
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
    when tip::text in ('solutie_noua', 'comentariu_nou', 'comentariu_la_problema',
                       'like_comentariu') then
      tip_continut is not null and titlu_problema is not null
      and stele is null and puncte is null and total_puncte is null
      and nivel is null
    else
      tip_continut is not null and titlu_problema is not null
      and nume_autor is null and stele is null
      and puncte is null and total_puncte is null and nivel is null
  end
);

--    Destinația (din mesaje_destinatie.sql), extinsă: și notificările de
--    vot duc la soluție și la comentariu.
alter table public.mesaje drop constraint if exists destinatie_dupa_tip;
alter table public.mesaje add constraint destinatie_dupa_tip check (
  (id_comentariu is null
   or tip::text in ('comentariu_nou', 'comentariu_la_problema',
                    'like_comentariu'))
  and
  (id_solutie is null
   or tip::text in ('solutie_noua', 'comentariu_nou',
                    'comentariu_la_problema', 'evaluare_noua',
                    'like_comentariu'))
);

-- 4. Votul: aceeași regulă ca în aplicație.
--    - fără vot        → se adaugă;
--    - același buton   → se retrage (rezultat null);
--    - celălalt buton  → se schimbă.
--    Refuzat pentru vizitatori, pentru propriul comentariu și pentru un
--    comentariu (sau o soluție) șters. Întoarce votul de după apăsare.
create or replace function public.voteaza_comentariu(p_id_comentariu bigint, p_like boolean)
returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  v_eu uuid := auth.uid();
  v_autor uuid;
  v_id bigint;
  v_like boolean;
begin
  if v_eu is null then
    raise exception 'Trebuie să fii conectat ca să votezi.';
  end if;
  if p_like is null then
    raise exception 'Votul lipsește.';
  end if;
  select c.id_autor into v_autor
    from public.comentarii c join public.solutii s on s.id = c.id_solutie
   where c.id = p_id_comentariu and c.stearsa_la is null and s.stearsa_la is null;
  if v_autor is null then
    raise exception 'Comentariul nu mai există.';
  end if;
  if v_autor = v_eu then
    raise exception 'Nu îți poți vota propriul comentariu.';
  end if;

  select v.id, v."like" into v_id, v_like
    from public.voturi_comentarii v
   where v.id_comentariu = p_id_comentariu and v.id_utilizator = v_eu
   for update;

  if v_id is null then
    insert into public.voturi_comentarii (id_comentariu, id_utilizator, "like")
    values (p_id_comentariu, v_eu, p_like)
    on conflict (id_comentariu, id_utilizator) do nothing;
    return p_like;
  elsif v_like = p_like then
    delete from public.voturi_comentarii where id = v_id;
    return null;
  else
    update public.voturi_comentarii set "like" = p_like, creat_la = now() where id = v_id;
    return p_like;
  end if;
end $$;

-- 5. Numerele pentru comentariile cerute: like-uri, dislike-uri și votul
--    celui conectat (null pentru vizitatori). Niciun id de utilizator.
--    Cel mult 500 de comentarii pe cerere.
create or replace function public.rezumat_voturi_comentarii(p_ids bigint[])
returns table (id_comentariu bigint, likes integer, dislikes integer, votul_meu boolean)
language sql stable security definer set search_path = '' as $$
  select v.id_comentariu,
         (count(*) filter (where v."like"))::integer,
         (count(*) filter (where not v."like"))::integer,
         bool_or(v."like") filter (where v.id_utilizator = auth.uid())
    from public.voturi_comentarii v
   where v.id_comentariu = any (p_ids[1:500])
   group by v.id_comentariu
$$;

-- 6. Notificarea pentru autorul comentariului, DOAR la like: cu numele
--    celui care a dat like (din profil, cum era în momentul votului), cu
--    problema, soluția și comentariul (apăsarea duce la comentariu).
--    - like nou → notificare;
--    - vot schimbat → notificarea veche (dacă există) se șterge; dacă noul
--      vot e like, apare una nouă, necitită;
--    - dislike → nimic.
create or replace function public.notifica_vot_comentariu()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_autor uuid;
  v_solutie bigint;
  v_problema bigint;
  v_titlu text;
begin
  if tg_op = 'UPDATE' then
    if old."like" = new."like" then
      return new;
    end if;
    delete from public.mesaje where id_vot = new.id;
  end if;
  if not new."like" then
    return new;
  end if;

  select c.id_autor, s.id, p.id, p.titlu into v_autor, v_solutie, v_problema, v_titlu
    from public.comentarii c
    join public.solutii s on s.id = c.id_solutie
    join public.probleme p on p.id = s.id_problema
   where c.id = new.id_comentariu;
  -- Fără notificare pentru propria acțiune (votul propriu e refuzat oricum).
  if v_autor is null or v_autor = new.id_utilizator then
    return new;
  end if;

  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_problema,
                             id_solutie, id_comentariu, id_vot, nume_autor)
  values (v_autor, 'like_comentariu'::public.tip_mesaj, 'comentariu', v_titlu, v_problema,
          v_solutie, new.id_comentariu, new.id,
          (select pr.nume from public.profiluri pr where pr.id = new.id_utilizator));
  return new;
end $$;

drop trigger if exists mesaj_vot_comentariu on public.voturi_comentarii;
create trigger mesaj_vot_comentariu
  after insert or update of "like" on public.voturi_comentarii
  for each row execute function public.notifica_vot_comentariu();
-- Votul retras: notificarea se șterge prin „on delete cascade” pe
-- mesaje.id_vot, fără trigger.

-- 7. Cine poate apela funcțiile.
revoke execute on function public.voteaza_comentariu(bigint, boolean) from public, anon;
grant execute on function public.voteaza_comentariu(bigint, boolean) to authenticated;
revoke execute on function public.rezumat_voturi_comentarii(bigint[]) from public;
grant execute on function public.rezumat_voturi_comentarii(bigint[]) to anon, authenticated;
revoke execute on function public.notifica_vot_comentariu() from public, anon, authenticated;

-- 8. Control.
--    a) Funcțiile: voteaza_comentariu doar authenticated; rezumat pentru
--       amândoi; notifica_vot_comentariu pentru niciunul.
select p.proname,
       p.prosecdef as security_definer,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('voteaza_comentariu', 'rezumat_voturi_comentarii',
                    'notifica_vot_comentariu')
order by p.proname;

--    b) Niciun drept pe voturi_comentarii pentru anon / authenticated
--       (trebuie să nu apară niciun rând).
select grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and table_name = 'voturi_comentarii'
  and grantee in ('PUBLIC', 'anon', 'authenticated');

--    c) Drepturile pe coloanele mesajelor: id_vot NU apare.
select grantee, privilege_type, column_name
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'mesaje'
  and grantee in ('anon', 'authenticated')
order by grantee, privilege_type, column_name;
