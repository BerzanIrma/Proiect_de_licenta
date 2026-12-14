-- Pasul 15a: accesul aplicației la categorii și probleme.
-- Se rulează manual în Supabase → SQL Editor. Poate fi rulat de mai multe
-- ori: nu schimbă nimic dacă drepturile există deja.
--
-- Politicile RLS sunt deja în schema.sql (citire_categorii, citire_probleme,
-- publica_problema, modifica_problema). Aici ne asigurăm doar că rolurile
-- au și drepturile pe tabele: fără ele, RLS nici nu mai ajunge să decidă.

-- 1. Drepturi
grant usage on schema public to anon, authenticated;

-- categoriile le poate citi oricine
grant select on public.categorii to anon, authenticated;

-- problemele: citire pentru oricine (RLS arată doar ce are voie fiecare);
-- adăugare și modificare doar pentru utilizatorii conectați
grant select on public.probleme to anon, authenticated;
grant insert, update on public.probleme to authenticated;
grant usage on sequence public.probleme_id_seq to authenticated;

-- numele autorului se citește din profiluri
grant select on public.profiluri to anon, authenticated;

-- 2. Verificare (rulează după cele de mai sus)

--    a) RLS pornit pe categorii, probleme, profiluri: toate trebuie să fie true.
select relname, relrowsecurity
from pg_class
where relnamespace = 'public'::regnamespace
  and relname in ('categorii', 'probleme', 'profiluri');

--    b) Politicile: citire_categorii, citire_probleme, publica_problema,
--       modifica_problema.
select tablename, policyname, cmd
from pg_policies
where schemaname = 'public' and tablename in ('categorii', 'probleme')
order by tablename, policyname;

--    c) Drepturile rolului „authenticated”: SELECT pe categorii; SELECT,
--       INSERT, UPDATE pe probleme.
select table_name, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'authenticated'
  and table_name in ('categorii', 'probleme')
order by table_name, privilege_type;

--    d) Categoriile: trebuie să apară cele 6 din schema.sql.
select id, denumire from public.categorii order by id;
