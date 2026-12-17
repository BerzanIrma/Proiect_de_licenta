-- Verificare în baza de date pentru panoul administratorului
-- (statistici_admin.sql):
--   A. administratorul primește cifrele corecte (comparate cu numărători
--      directe) și ele cresc exact cu 1 după o problemă, o raportare veche
--      și o soluție noi; graficul are 14 zile consecutive, până azi (ora
--      Moldovei); suma pe categorii = totalul;
--   B. un utilizator obișnuit și un vizitator (anon) sunt refuzați; nu pot
--      citi nici contorul traducerilor direct;
--   C. drepturile: security definer, search_path gol, EXECUTE doar pentru
--      authenticated;
--   D. nicio persoană identificabilă în rezultat (fără uuid, „@” sau nume
--      de profil; doar cheile text permise).
-- Se rulează SEPARAT, după statistici_admin.sql: Supabase → SQL Editor →
-- lipește tot fișierul → Run. Necesită cel puțin un cont „administrator”
-- și un cont „utilizator”.
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea, deci nu se salvează nimic.
--   „OK: …”      = comportament corect;
--   „EROARE: …”  = greșeală sau gaură de securitate;
--   „INFO: …”    = verificare sărită (lipsesc date sau tabele opționale).

select set_config('test.rezultate', '', false);
select set_config('test.admin',
  coalesce((select id::text from public.profiluri where rol = 'administrator' order by data_inregistrare limit 1), ''), false);
select set_config('test.u1',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare limit 1), ''), false);
select set_config('test.statistici', '', false);

-- A. Administratorul (prin request.jwt.claims, ca din aplicație).
do $$
declare
  v_admin uuid;
  v_u1 uuid;
  s jsonb;
  s2 jsonb;
  asteptat jsonb;
  cheie text;
  v_cat integer;
  v_problema bigint;
  v_azi date := (now() at time zone 'Europe/Chisinau')::date;
  n bigint;
  zile jsonb;
  zile_ok boolean;
  ultima_zi_inainte bigint;
  cat_inainte bigint;
begin
  if current_setting('test.admin') = '' or current_setting('test.u1') = '' then
    raise exception 'Verificarea are nevoie de un cont „administrator” și de un cont „utilizator”.';
  end if;
  v_admin := current_setting('test.admin')::uuid;
  v_u1 := current_setting('test.u1')::uuid;

  perform set_config('request.jwt.claims',
    json_build_object('sub', v_admin::text, 'role', 'authenticated')::text, true);
  s := public.statistici_admin();
  perform set_config('test.statistici', s::text, false);

  -- 1. Fiecare cifră = numărătoarea directă (ca proprietar, fără RLS).
  asteptat := jsonb_build_object(
    'utilizatori_total', (select count(*) from public.profiluri where rol = 'utilizator'),
    'utilizatori_7_zile', (select count(*) from public.profiluri
                            where rol = 'utilizator' and data_inregistrare >= now() - interval '7 days'),
    'probleme_total', (select count(*) from public.probleme),
    'probleme_publicate', (select count(*) from public.probleme where stare = 'publicata' and stearsa_la is null),
    'probleme_rezolvate', (select count(*) from public.probleme where stare = 'rezolvata' and stearsa_la is null),
    'probleme_ascunse_eliminate', (select count(*) from public.probleme where stare in ('ascunsa', 'eliminata')),
    'probleme_sterse_autor', (select count(*) from public.probleme where stearsa_la is not null),
    'probleme_7_zile', (select count(*) from public.probleme where data_publicare >= now() - interval '7 days'),
    'solutii', (select count(*) from public.solutii where stearsa_la is null),
    'comentarii', (select count(*) from public.comentarii where stearsa_la is null),
    'evaluari', (select count(*) from public.evaluari),
    'raportari_nerezolvate', (select count(*) from public.raportari where stare = 'in_examinare'),
    'raportari_restante', (select count(*) from public.raportari
                            where stare = 'in_examinare' and data_raportare < now() - interval '48 hours')
  );
  for cheie in select jsonb_object_keys(asteptat) loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when s -> cheie = asteptat -> cheie
               then 'OK: ' || cheie || ' = ' || (s ->> cheie)
               else 'EROARE: ' || cheie || ' = ' || coalesce(s ->> cheie, 'lipsă')
                    || ', așteptat ' || (asteptat ->> cheie) end) || '|', false);
  end loop;

  -- 2. Graficul: 14 zile consecutive, ultima = azi (ora Moldovei); fiecare
  --    zi = numărătoarea directă.
  zile := s -> 'probleme_pe_zile';
  select bool_and((e.v ->> 'zi')::date = v_azi - (14 - e.i)::integer
                  and (e.v ->> 'numar')::bigint =
                      (select count(*) from public.probleme p
                        where p.data_publicare is not null
                          and (p.data_publicare at time zone 'Europe/Chisinau')::date = (e.v ->> 'zi')::date))
    into zile_ok
    from jsonb_array_elements(zile) with ordinality as e(v, i);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when jsonb_array_length(zile) = 14 and zile_ok
             then 'OK: graficul are 14 zile consecutive, până azi (' || v_azi || '), cu cifrele corecte'
             else 'EROARE: graficul pe zile → ' || left(zile::text, 300) end) || '|', false);

  -- 3. Categoriile: toate, iar suma = totalul.
  select coalesce(sum((e ->> 'numar')::bigint), 0) into n
    from jsonb_array_elements(s -> 'probleme_pe_categorii') e;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when jsonb_array_length(s -> 'probleme_pe_categorii') = (select count(*) from public.categorii)
                  and n = (s ->> 'probleme_total')::bigint
                  and n = (select count(*) from public.probleme where id_categorie is not null)
             then 'OK: problemele pe categorii — toate categoriile, suma = totalul (' || n || ')'
             when (select count(*) from public.probleme where id_categorie is null) > 0
             then 'INFO: există probleme fără categorie; suma pe categorii (' || n || ') e mai mică decât totalul'
             else 'EROARE: problemele pe categorii → suma ' || n || ', total ' || (s ->> 'probleme_total') end) || '|', false);

  -- 4. Traducerile: ca rândul din traduceri_contor (dacă există).
  if to_regclass('public.traduceri_contor') is null then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when s -> 'traduceri' = 'null'::jsonb
               then 'INFO: traduceri.sql nu a fost rulat; „traduceri” e null, cum trebuie'
               else 'EROARE: „traduceri” are valoare fără traduceri_contor' end) || '|', false);
  else
    execute 'select (select caractere_total from public.traduceri_contor where id = 1) = $1
                and (select plafon from public.traduceri_contor where id = 1) = $2'
      into zile_ok
      using (s -> 'traduceri' ->> 'caractere_folosite')::bigint, (s -> 'traduceri' ->> 'plafon')::bigint;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when coalesce(zile_ok, false)
               then 'OK: traducerile = traduceri_contor (' || (s -> 'traduceri')::text || ')'
               else 'EROARE: traducerile → ' || coalesce((s -> 'traduceri')::text, 'null') end) || '|', false);
  end if;

  -- 5. Diferența: o problemă publicată acum, o raportare de acum 3 zile și
  --    o soluție → fiecare cifră atinsă crește cu exact 1.
  select id into v_cat from public.categorii where activa order by id limit 1;
  select (e.v ->> 'numar')::bigint into ultima_zi_inainte
    from jsonb_array_elements(s -> 'probleme_pe_zile') e(v) where e.v ->> 'zi' = to_char(v_azi, 'YYYY-MM-DD');
  select (e ->> 'numar')::bigint into cat_inainte
    from jsonb_array_elements(s -> 'probleme_pe_categorii') e where (e ->> 'id')::integer = v_cat;

  insert into public.probleme (titlu, descriere, stare, id_autor, id_categorie, data_publicare)
  values ('Statistici de test', 'O problemă de test pentru panoul administratorului.', 'publicata',
          v_u1, v_cat, now())
  returning id into v_problema;
  insert into public.raportari (id_utilizator, tip_continut, id_problema, motiv, data_raportare)
  values (v_u1, 'problema', v_problema, 'spam', now() - interval '3 days');
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, v_u1, 'O soluție de test pentru statistici.');

  s2 := public.statistici_admin();
  for cheie in select unnest(array['probleme_total', 'probleme_publicate', 'probleme_7_zile',
                                   'raportari_nerezolvate', 'raportari_restante', 'solutii']) loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when (s2 ->> cheie)::bigint = (s ->> cheie)::bigint + 1
               then 'OK: ' || cheie || ' +1 după datele noi'
               else 'EROARE: ' || cheie || ' ' || (s ->> cheie) || ' → ' || (s2 ->> cheie) end) || '|', false);
  end loop;
  for cheie in select unnest(array['probleme_rezolvate', 'probleme_ascunse_eliminate', 'comentarii',
                                   'evaluari', 'utilizatori_total']) loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when s2 -> cheie = s -> cheie
               then 'OK: ' || cheie || ' neschimbat'
               else 'EROARE: ' || cheie || ' s-a schimbat fără motiv' end) || '|', false);
  end loop;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select (e.v ->> 'numar')::bigint from jsonb_array_elements(s2 -> 'probleme_pe_zile') e(v)
                    where e.v ->> 'zi' = to_char(v_azi, 'YYYY-MM-DD')) = ultima_zi_inainte + 1
                  and (select (e ->> 'numar')::bigint from jsonb_array_elements(s2 -> 'probleme_pe_categorii') e
                        where (e ->> 'id')::integer = v_cat) = cat_inainte + 1
             then 'OK: ziua de azi și categoria problemei noi +1'
             else 'EROARE: ziua de azi sau categoria nu au crescut cu 1' end) || '|', false);

  perform set_config('request.jwt.claims', '', true);
end $$;

-- B1. Utilizator obișnuit (u1).
select set_config('request.jwt.claims',
  json_build_object('sub', current_setting('test.u1'), 'role', 'authenticated')::text, false);
set role authenticated;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['statistici_admin()', $q$select public.statistici_admin()$q$],
    array['citire directă traduceri_contor', $q$select * from public.traduceri_contor$q$]
  ];
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: permis — utilizator, ' || pas[1] || '|', false);
    exception
      when undefined_table then
        perform set_config('test.rezultate', current_setting('test.rezultate')
          || 'INFO: ' || pas[1] || ' — tabelul nu există (traduceri.sql nerulat)|', false);
      when others then
        perform set_config('test.rezultate', current_setting('test.rezultate')
          || 'OK: refuzat — utilizator, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
end $$;
reset role;

-- B2. Vizitator (anon).
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, false);
set role anon;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['statistici_admin()', $q$select public.statistici_admin()$q$],
    array['citire directă traduceri_contor', $q$select * from public.traduceri_contor$q$]
  ];
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: permis — anon, ' || pas[1] || '|', false);
    exception
      when undefined_table then
        perform set_config('test.rezultate', current_setting('test.rezultate')
          || 'INFO: ' || pas[1] || ' — tabelul nu există (traduceri.sql nerulat)|', false);
      when others then
        perform set_config('test.rezultate', current_setting('test.rezultate')
          || 'OK: refuzat — anon, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
end $$;
reset role;

-- C. Drepturi și proprietăți.
do $$
declare
  r record;
begin
  select p.prosecdef, p.proconfig,
         has_function_privilege('anon', p.oid, 'execute') as anon,
         has_function_privilege('authenticated', p.oid, 'execute') as auth,
         exists (select 1 from aclexplode(p.proacl) d where d.grantee = 0) as public_are
    into r
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'statistici_admin';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when r.prosecdef and r.proconfig @> array['search_path=""']
             then 'OK: statistici_admin — security definer, search_path gol'
             else 'EROARE: statistici_admin — definer ' || r.prosecdef || ', setări '
                  || coalesce(r.proconfig::text, 'null') end) || '|', false);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when r.auth and not r.anon and not r.public_are
             then 'OK: EXECUTE doar pentru authenticated (nu anon, nu PUBLIC)'
             else 'EROARE: EXECUTE — authenticated ' || r.auth || ', anon ' || r.anon
                  || ', PUBLIC ' || r.public_are end) || '|', false);
end $$;

-- D. Nicio persoană identificabilă în rezultatul administratorului (cel
--    calculat la pasul A, înainte de datele de test).
do $$
declare
  s jsonb := current_setting('test.statistici')::jsonb;
  r record;
  gasite integer := 0;
begin
  for r in
    with recursive noduri(cheie, valoare) as (
      select k, v from jsonb_each(s) as t(k, v)
      union all
      select coalesce(c.k, n.cheie), c.v
        from noduri n
        cross join lateral (
          select e.k, e.v from jsonb_each(case when jsonb_typeof(n.valoare) = 'object'
                                               then n.valoare else '{}'::jsonb end) as e(k, v)
          union all
          select null, a.v from jsonb_array_elements(case when jsonb_typeof(n.valoare) = 'array'
                                                          then n.valoare else '[]'::jsonb end) as a(v)
        ) c
    )
    select cheie, valoare #>> '{}' as text
      from noduri
     where jsonb_typeof(valoare) = 'string'
  loop
    if r.cheie not in ('zi', 'cod', 'denumire', 'denumire_ru', 'calculat_la')
       or r.text ~* '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
       or r.text like '%@%'
       or exists (select 1 from public.profiluri p where p.nume = r.text) then
      gasite := gasite + 1;
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: text nepermis în rezultat — ' || r.cheie || ' = ' || left(r.text, 60) || '|', false);
    end if;
  end loop;
  if gasite = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: rezultatul conține doar cifre, zile și nume de categorii (fără uuid, email sau nume de persoane)|', false);
  end if;
  if exists (select 1 from jsonb_object_keys(s) k
              where k ~* '(email|nume_|id_utilizator|id_autor|id_admin)') then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: rezultatul are chei despre persoane|', false);
  end if;
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
