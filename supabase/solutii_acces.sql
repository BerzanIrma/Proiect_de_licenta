-- Pasul 15b: accesul aplicației la soluții, comentarii, evaluări și puncte.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ probleme_acces.sql.
-- Poate fi rulat de mai multe ori: rezultatul e același.
--
-- Politicile de bază sunt deja în schema.sql (citire_solutii, adauga_solutie,
-- modifica_solutie, citire_comentarii, adauga_comentariu, modifica_comentariu,
-- citire_evaluari, evalueaza, recompensele_mele). Aici adăugăm drepturile pe
-- tabele, două politici de citire pentru autor și regula „autorul nu își
-- evaluează propria soluție”, care lipsea de pe server.

-- 1. Drepturi
grant usage on schema public to anon, authenticated;
grant select on public.profiluri to anon, authenticated;

-- Pornim de la zero pentru scriere, apoi dăm exact ce trebuie.
revoke insert, update, delete on public.solutii, public.comentarii,
  public.evaluari, public.recompense
  from anon, authenticated;

-- soluții: citire pentru oricine (RLS arată doar ce e vizibil); adăugare,
-- modificarea textului și ștergerea logică pentru utilizatorii conectați.
grant select on public.solutii to anon, authenticated;
grant insert (id_problema, id_autor, descriere) on public.solutii to authenticated;
grant update (descriere, stearsa_la) on public.solutii to authenticated;
grant usage on sequence public.solutii_id_seq to authenticated;

-- comentarii: la fel
grant select on public.comentarii to anon, authenticated;
grant insert (id_solutie, id_autor, text) on public.comentarii to authenticated;
grant update (text, stearsa_la) on public.comentarii to authenticated;
grant usage on sequence public.comentarii_id_seq to authenticated;

-- evaluări: citire pentru oricine; doar adăugare (nota e definitivă: fără
-- update și fără delete).
grant select on public.evaluari to anon, authenticated;
grant insert (id_solutie, id_utilizator, valoare) on public.evaluari to authenticated;
grant usage on sequence public.evaluari_id_seq to authenticated;

-- puncte: aplicația doar citește; scriu numai trigger-ele (security definer).
grant select on public.recompense to authenticated;
grant select on public.reguli_puncte to anon, authenticated;

-- 2. Autorul își vede și soluțiile/comentariile șterse de el. Fără asta,
--    ștergerea logică (stearsa_la) e respinsă: rândul modificat nu mai trece
--    de politica de citire. Aplicația filtrează oricum stearsa_la is null.
drop policy if exists solutiile_mele on public.solutii;
create policy solutiile_mele on public.solutii for select
  using (id_autor = auth.uid());

drop policy if exists comentariile_mele on public.comentarii;
create policy comentariile_mele on public.comentarii for select
  using (id_autor = auth.uid());

-- 3. Evaluarea: nu pentru propria soluție și nu pentru o soluție ștearsă.
create or replace function public.verifica_evaluare() returns trigger
language plpgsql security definer set search_path = public as $$
declare autor uuid; stearsa timestamptz;
begin
  select id_autor, stearsa_la into autor, stearsa
  from solutii where id = new.id_solutie;
  if autor is null or stearsa is not null then
    raise exception 'Soluția nu mai există.';
  end if;
  if autor = new.id_utilizator then
    raise exception 'Nu îți poți evalua propria soluție.';
  end if;
  return new;
end $$;

drop trigger if exists fara_autoevaluare on public.evaluari;
create trigger fara_autoevaluare before insert on public.evaluari
  for each row execute function public.verifica_evaluare();

-- 4. Verificare (rulează după cele de mai sus)

--    a) RLS pornit: toate trebuie să fie true.
select relname, relrowsecurity
from pg_class
where relnamespace = 'public'::regnamespace
  and relname in ('solutii', 'comentarii', 'evaluari', 'recompense');

--    b) Politicile. Trebuie să apară:
--       solutii: adauga_solutie, citire_solutii, modifica_solutie, solutiile_mele
--       comentarii: adauga_comentariu, citire_comentarii, comentariile_mele,
--                   modifica_comentariu
--       evaluari: citire_evaluari, evalueaza
--       recompense: recompensele_mele
select tablename, policyname, cmd
from pg_policies
where schemaname = 'public'
  and tablename in ('solutii', 'comentarii', 'evaluari', 'recompense')
order by tablename, policyname;

--    c) Drepturile rolului „authenticated” pe tabele: SELECT pe toate patru
--       (INSERT și UPDATE sunt pe coloane, deci apar la punctul d).
select table_name, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'authenticated'
  and table_name in ('solutii', 'comentarii', 'evaluari', 'recompense')
order by table_name, privilege_type;

--    d) Drepturile pe coloane: INSERT și UPDATE pe solutii și comentarii,
--       doar INSERT pe evaluari.
select table_name, privilege_type, string_agg(column_name, ', ' order by column_name) as coloane
from information_schema.column_privileges
where table_schema = 'public' and grantee = 'authenticated'
  and privilege_type in ('INSERT', 'UPDATE')
  and table_name in ('solutii', 'comentarii', 'evaluari')
group by table_name, privilege_type
order by table_name, privilege_type;

--    e) Trigger-ele pe evaluari: fara_autoevaluare și t_puncte_solutie.
select tgname
from pg_trigger
where tgrelid = 'public.evaluari'::regclass and not tgisinternal
order by tgname;

--    f) Regulile de puncte: solutie_utila 10, problema_rezolvata 5.
select tip, puncte from public.reguli_puncte order by tip;
