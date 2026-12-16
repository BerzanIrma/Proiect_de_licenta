-- Verificare în baza de date: un utilizator obișnuit și un vizitator (anon)
-- încearcă să folosească direct tabelele și funcțiile traducerilor,
-- ocolind funcția Edge.
-- Se rulează SEPARAT, după traduceri.sql: Supabase → SQL Editor → lipește
-- tot fișierul → Run. Necesită cel puțin un cont cu rolul „utilizator”.
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea, deci nu se salvează nimic, și afișează câte o
-- linie pentru fiecare încercare:
--   „OK: refuzat — …”   = încercarea a fost oprită (corect);
--   „EROARE: permis — …” = gaură de securitate.
--
-- Funcția Edge nu poate fi apelată din SQL. Verificarea că anon nu o poate
-- folosi se face din Terminal, cu cheia PUBLICĂ (publishable) a aplicației,
-- cea din lib/core/config/supabase_config.dart (nu cheia DeepL, nu o cheie
-- secretă):
--
--   curl -i -X POST https://fjnvgyxuimkjtksokape.supabase.co/functions/v1/rapid-api \
--     -H "apikey: <cheia publishable>" \
--     -H "Authorization: Bearer <cheia publishable>" \
--     -H "Content-Type: application/json" \
--     -d '{"text":"Robinetul picură","tinta":"ru"}'
--
-- Rezultat corect: „HTTP/2 401” și {"eroare":"neautentificat"}. Același
-- rezultat fără antetul Authorization.

select set_config('test.rezultate', '', false);

-- 1. Utilizator obișnuit (auth.uid() citește „sub” din request.jwt.claims).
select set_config('request.jwt.claims',
  json_build_object('sub', (select id from public.profiluri where rol = 'utilizator' limit 1),
                    'role', 'authenticated')::text, false);
set role authenticated;
do $$
begin
  if auth.uid() is null then
    perform set_config('test.rezultate',
      'ATENȚIE: nu există niciun cont cu rolul „utilizator”; partea 1 nu e valabilă.|', false);
  end if;
end $$;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['citire traduceri_cache', $q$select count(*) from public.traduceri_cache$q$],
    array['scriere traduceri_cache', $q$insert into public.traduceri_cache (amprenta, limba_tinta, traducere) values (repeat('0', 64), 'ru', 'test de securitate')$q$],
    array['modificare traduceri_cache', $q$update public.traduceri_cache set traducere = 'x'$q$],
    array['ștergere traduceri_cache', $q$delete from public.traduceri_cache$q$],
    array['citire traduceri_contor', $q$select count(*) from public.traduceri_contor$q$],
    array['modificare traduceri_contor', $q$update public.traduceri_contor set caractere_total = 0, plafon = 999999999$q$],
    array['scriere traduceri_contor', $q$insert into public.traduceri_contor (id) values (1)$q$],
    array['citire traduceri_zilnice', $q$select count(*) from public.traduceri_zilnice$q$],
    array['scriere traduceri_zilnice', $q$insert into public.traduceri_zilnice (id_utilizator, zi, caractere) values (gen_random_uuid(), current_date, 0)$q$],
    array['modificare traduceri_zilnice', $q$update public.traduceri_zilnice set caractere = 0$q$],
    array['rezerva_traducere', $q$select public.rezerva_traducere(gen_random_uuid(), 1)$q$],
    array['anuleaza_rezervare', $q$select public.anuleaza_rezervare(gen_random_uuid(), 1)$q$]
  ];
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: permis — utilizator, ' || pas[1] || '|', false);
    exception when others then
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'OK: refuzat — utilizator, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
end $$;
reset role;

-- 2. Vizitator (anon).
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, false);
set role anon;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['citire traduceri_cache', $q$select count(*) from public.traduceri_cache$q$],
    array['scriere traduceri_cache', $q$insert into public.traduceri_cache (amprenta, limba_tinta, traducere) values (repeat('0', 64), 'ru', 'test de securitate')$q$],
    array['modificare traduceri_cache', $q$update public.traduceri_cache set traducere = 'x'$q$],
    array['ștergere traduceri_cache', $q$delete from public.traduceri_cache$q$],
    array['citire traduceri_contor', $q$select count(*) from public.traduceri_contor$q$],
    array['modificare traduceri_contor', $q$update public.traduceri_contor set caractere_total = 0, plafon = 999999999$q$],
    array['scriere traduceri_contor', $q$insert into public.traduceri_contor (id) values (1)$q$],
    array['citire traduceri_zilnice', $q$select count(*) from public.traduceri_zilnice$q$],
    array['scriere traduceri_zilnice', $q$insert into public.traduceri_zilnice (id_utilizator, zi, caractere) values (gen_random_uuid(), current_date, 0)$q$],
    array['modificare traduceri_zilnice', $q$update public.traduceri_zilnice set caractere = 0$q$],
    array['rezerva_traducere', $q$select public.rezerva_traducere(gen_random_uuid(), 1)$q$],
    array['anuleaza_rezervare', $q$select public.anuleaza_rezervare(gen_random_uuid(), 1)$q$]
  ];
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: permis — anon, ' || pas[1] || '|', false);
    exception when others then
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'OK: refuzat — anon, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
end $$;
reset role;

-- 3. Nimeni nu are TRUNCATE, REFERENCES sau TRIGGER pe aceste tabele
--    (în afara proprietarului lor).
do $$
declare r record;
begin
  for r in
    select c.relname as table_name,
           coalesce(ro.rolname, 'PUBLIC') as grantee,
           d.privilege_type
    from pg_class c
    cross join lateral aclexplode(c.relacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.relnamespace = 'public'::regnamespace
      and c.relname in ('traduceri_cache', 'traduceri_contor', 'traduceri_zilnice')
      and d.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER')
      and d.grantee <> c.relowner
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe ' || r.table_name || '|', false);
  end loop;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || 'Verificat: TRUNCATE / REFERENCES / TRIGGER pentru alții decât proprietarul|', false);
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
