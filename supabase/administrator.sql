-- Face un cont administrator. Contul trebuie creat întâi din aplicație.
-- Se rulează manual în Supabase → SQL Editor: înlocuiește emailul, apoi Run.
update public.profiluri set rol = 'administrator'
where id = (select id from auth.users where email = 'emailul-tau@exemplu.md');

-- Verificare: administratorii existenți.
select u.email, p.nume, p.rol
from public.profiluri p join auth.users u on u.id = p.id
where p.rol = 'administrator';
