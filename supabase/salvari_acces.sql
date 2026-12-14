-- Pasul 15d: salvările, punctele și nivelurile din baza de date.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ probleme_acces.sql.
-- Poate fi rulat de mai multe ori: rezultatul e același.
--
-- Politicile pentru „salvari” sunt deja în schema.sql (salvarile_mele,
-- salveaza, elimina_salvare), la fel ca unique (id_utilizator, id_problema).
-- Aici adăugăm drepturile pe tabele și regula „se salvează doar o problemă
-- vizibilă”. Punctele le scriu doar trigger-ele din schema.sql; aplicația
-- doar le citește.

-- 1. Salvări: doar pentru utilizatorii conectați, fiecare cu ale lui (RLS).
grant usage on schema public to anon, authenticated;
revoke all on public.salvari from anon;
revoke insert, update, delete on public.salvari from authenticated;
grant select, delete on public.salvari to authenticated;
grant insert (id_utilizator, id_problema) on public.salvari to authenticated;
grant usage on sequence public.salvari_id_seq to authenticated;

-- Se poate salva doar o problemă pe care utilizatorul o vede (politica
-- citire_probleme se aplică și în subinterogare). Restrictivă: se adaugă la
-- politica „salveaza”, nu o înlocuiește.
drop policy if exists salveaza_doar_vizibile on public.salvari;
create policy salveaza_doar_vizibile on public.salvari as restrictive for insert
  to authenticated
  with check (exists (select 1 from public.probleme p where p.id = id_problema));

-- 2. Puncte și niveluri: citire. Scrierea rămâne doar pentru trigger-e.
grant select on public.profiluri to anon, authenticated;
revoke insert, update, delete on public.recompense from anon, authenticated;
grant select on public.recompense to authenticated;
grant select on public.reguli_puncte to anon, authenticated;

-- 3. Verificare (rulează după cele de mai sus)

--    a) RLS pornit: toate trebuie să fie true.
select relname, relrowsecurity
from pg_class
where relnamespace = 'public'::regnamespace
  and relname in ('salvari', 'recompense', 'profiluri', 'reguli_puncte');

--    b) Politicile pe „salvari”: elimina_salvare (DELETE), salvarile_mele
--       (SELECT), salveaza (INSERT), salveaza_doar_vizibile (INSERT,
--       RESTRICTIVE).
select policyname, cmd, permissive
from pg_policies
where schemaname = 'public' and tablename = 'salvari'
order by policyname;

--    c) Drepturile rolului „authenticated”: DELETE și SELECT pe salvari
--       (INSERT e pe coloane), SELECT pe profiluri, recompense, reguli_puncte.
select table_name, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and grantee = 'authenticated'
  and table_name in ('salvari', 'recompense', 'profiluri', 'reguli_puncte')
order by table_name, privilege_type;

--    d) Rolul „anon” nu are niciun drept pe salvari: rezultat gol.
select privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and table_name = 'salvari' and grantee = 'anon';

--    e) Punctele și nivelul fiecărui cont, calculate de server (aceleași
--       praguri ca în aplicație: Bronze 0–499, Silver 500–1499, Gold 1500+).
select nume, puncte, nivel_reputatie(puncte) as nivel
from public.profiluri
order by puncte desc;
