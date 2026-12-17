-- Verificare în baza de date pentru gestionarea categoriilor
-- (categorii_administrare.sql):
--   A. administratorul: adaugă, redenumește, ascunde, reactivează, setează
--      cuvinte; validările refuză nume și cuvinte invalide; fiecare
--      modificare intră în jurnal_admin; categoria ascunsă nu poate fi
--      aleasă la o problemă nouă, dar problema veche o păstrează;
--   B. un utilizator obișnuit și un vizitator (anon) încearcă să scrie
--      categorii și cuvinte (prin funcții și direct) și să vadă categorii
--      ascunse;
--   C. drepturile: nimeni în afara proprietarului nu are TRUNCATE /
--      REFERENCES / TRIGGER; anon și authenticated doar SELECT; funcțiile
--      sunt security definer, cu search_path gol.
-- Se rulează SEPARAT, după categorii_administrare.sql: Supabase → SQL Editor
-- → lipește tot fișierul → Run. Necesită cel puțin un cont „administrator”
-- și un cont „utilizator”.
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea, deci nu se salvează nimic.
--   „OK: …”      = comportament corect;
--   „EROARE: …”  = greșeală sau gaură de securitate;
--   „INFO: …”    = verificare sărită (lipsesc date).

select set_config('test.rezultate', '', false);
select set_config('test.admin',
  coalesce((select id::text from public.profiluri where rol = 'administrator' order by data_inregistrare limit 1), ''), false);
select set_config('test.u1',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare limit 1), ''), false);
select set_config('test.ascunsa', '', false);
select set_config('test.ascunsa_nefolosita', '', false);

-- A. Administratorul (prin request.jwt.claims, ca din aplicație).
do $$
declare
  v_admin uuid;
  v_u1 uuid;
  v_id integer;
  v_id2 integer;
  v_problema bigint;
  v_jurnal integer;
  n integer;
  c record;
  v_ro text[];
  v_ru text[];
  pas text[];
  invalide text[] := array[
    array['nume RO prea scurt', $q$select public.adauga_categorie('A', 'Сад и огород')$q$],
    array['nume RU gol', $q$select public.adauga_categorie('Grădină test', '  ')$q$],
    array['nume RO peste 60 de caractere', $q$select public.adauga_categorie(repeat('x', 61), 'Сад тест')$q$],
    array['nume RO duplicat (alte litere mari)', $q$select public.adauga_categorie('ELECTRICITATE', 'Электрика тест')$q$],
    array['nume RU duplicat', $q$select public.adauga_categorie('Electricitate test', 'электрика')$q$],
    array['cuvânt de un caracter', $q$select public.adauga_categorie('Grădină test', 'Сад тест', array['a'])$q$],
    array['cuvânt peste 30 de caractere', $q$select public.adauga_categorie('Grădină test', 'Сад тест', array[repeat('b', 31)])$q$],
    array['cuvânt cu caractere nepermise', $q$select public.adauga_categorie('Grădină test', 'Сад тест', array['iarbă!'])$q$],
    array['cuvânt cu <script>', $q$select public.adauga_categorie('Grădină test', 'Сад тест', null, array['<script>'])$q$],
    array['51 de cuvinte pe o limbă', $q$select public.adauga_categorie('Grădină test', 'Сад тест', (select array_agg('cuvant' || i) from generate_series(1, 51) i))$q$],
    array['redenumire a unei categorii inexistente', $q$select public.redenumeste_categorie(-1, 'Nu exista', 'Не существует')$q$],
    array['ascunderea unei categorii inexistente', $q$select public.seteaza_categorie_activa(-1, false)$q$]
  ];
begin
  if current_setting('test.admin') = '' or current_setting('test.u1') = '' then
    raise exception 'Verificarea are nevoie de un cont „administrator” și de un cont „utilizator”.';
  end if;
  v_admin := current_setting('test.admin')::uuid;
  v_u1 := current_setting('test.u1')::uuid;

  -- lower() pe diacritice și chirilice depinde de setarea de litere a bazei
  -- de date (aplicația trimite oricum cuvintele deja cu litere mici).
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when lower('ĂÎȘȚ ЖЁ') = 'ăîșț жё'
             then 'OK: lower() transformă diacriticele și chirilicele (' || (select datctype from pg_database where datname = current_database()) || ')'
             else 'INFO: lower() nu transformă diacriticele / chirilicele (' || (select datctype from pg_database where datname = current_database())
                  || '); două nume care diferă doar prin litere mari cu diacritice sau chirilice pot trece de verificarea de unicitate' end) || '|', false);

  -- Seed-ul: cele 6 categorii au cod, nume RU și cuvinte în ambele limbi.
  select count(*) into n from public.categorii cat
   where cat.cod is not null and cat.denumire_ru is not null
     and exists (select 1 from public.categorie_cuvinte k where k.categorie_id = cat.id and k.limba = 'ro')
     and exists (select 1 from public.categorie_cuvinte k where k.categorie_id = cat.id and k.limba = 'ru');
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 6 then 'OK: cele 6 categorii inițiale au cod, nume RU și cuvinte RO și RU'
             else 'EROARE: doar ' || n || ' din 6 categorii inițiale au cod, nume RU și cuvinte' end) || '|', false);

  perform set_config('request.jwt.claims',
    json_build_object('sub', v_admin::text, 'role', 'authenticated')::text, true);
  select count(*) into v_jurnal from public.jurnal_admin;

  -- 1. Adăugare, cu cuvinte normalizate: litere mici, tăiate, fără dubluri,
  --    fără cele goale.
  v_id := public.adauga_categorie('  Grădină test  ', 'Сад тест',
            array[' Gazon ', 'gazon', 'IARBĂ', '', 'motocoasa'], array['Газон', 'трава']);
  select * into c from public.categorii where id = v_id;
  select array_agg(cuvant order by cuvant) into v_ro from public.categorie_cuvinte where categorie_id = v_id and limba = 'ro';
  select array_agg(cuvant order by cuvant) into v_ru from public.categorie_cuvinte where categorie_id = v_id and limba = 'ru';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when c.denumire = 'Grădină test' and c.denumire_ru = 'Сад тест' and c.activa and c.cod is null
                  and v_ro = array['gazon', 'iarbă', 'motocoasa'] and v_ru = array['газон', 'трава']
             then 'OK: adăugare → categorie activă, nume curățate, cuvinte normalizate fără dubluri'
             else 'EROARE: adăugare → ' || coalesce(c.denumire, 'null') || ' / ' || coalesce(v_ro::text, 'null')
                  || ' / ' || coalesce(v_ru::text, 'null') end) || '|', false);
  select count(*) into n from public.jurnal_admin
   where actiune = 'categorie: adaugata' and id_admin = v_admin and detalii like '#' || v_id || ' %';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: adăugarea e în jurnal_admin'
             else 'EROARE: adăugarea apare de ' || n || ' ori în jurnal' end) || '|', false);

  -- 2. Validările refuză tot ce e invalid, fără să scrie ceva.
  select count(*) into n from public.categorii;
  foreach pas slice 1 in array invalide loop
    begin
      execute pas[2];
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'EROARE: permis — administrator, ' || pas[1] || '|', false);
    exception when others then
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'OK: refuzat — ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select count(*) from public.categorii) = n
             then 'OK: încercările invalide nu au creat categorii'
             else 'EROARE: încercările invalide au creat categorii' end) || '|', false);

  -- 3. Redenumire și cuvinte noi → două intrări în jurnal; aceleași valori
  --    din nou → nicio intrare.
  select count(*) into n from public.jurnal_admin where detalii like '#' || v_id || ' %';
  perform public.redenumeste_categorie(v_id, 'Grădină și curte', 'Сад и двор',
            array['gazon', 'gard'], array['забор']);
  select * into c from public.categorii where id = v_id;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when c.denumire = 'Grădină și curte' and c.denumire_ru = 'Сад и двор'
                  and (select count(*) from public.categorie_cuvinte where categorie_id = v_id) = 3
                  and (select count(*) from public.jurnal_admin where detalii like '#' || v_id || ' %') = n + 2
                  and exists (select 1 from public.jurnal_admin where actiune = 'categorie: redenumita'
                              and detalii like '#' || v_id || ' %Grădină test%Grădină și curte%')
                  and exists (select 1 from public.jurnal_admin where actiune = 'categorie: cuvinte'
                              and detalii like '#' || v_id || ' %')
             then 'OK: redenumire + cuvinte → nume și cuvinte noi, câte o intrare în jurnal (vechi → nou)'
             else 'EROARE: redenumire → ' || c.denumire || ' / ' || c.denumire_ru end) || '|', false);
  select count(*) into n from public.jurnal_admin;
  perform public.redenumeste_categorie(v_id, 'Grădină și curte', 'Сад и двор', array['gard', 'gazon'], null);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select count(*) from public.jurnal_admin) = n
                  and (select count(*) from public.categorie_cuvinte where categorie_id = v_id and limba = 'ru') = 1
             then 'OK: fără schimbări reale → nimic în jurnal; cuvintele RU (null) rămân neschimbate'
             else 'EROARE: o salvare fără schimbări a scris în jurnal sau a șters cuvinte' end) || '|', false);

  -- 4. seteaza_cuvinte_categorie: golirea cuvintelor RO, în jurnal.
  perform public.seteaza_cuvinte_categorie(v_id, '{}', null);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select count(*) from public.categorie_cuvinte where categorie_id = v_id and limba = 'ro') = 0
                  and (select count(*) from public.categorie_cuvinte where categorie_id = v_id and limba = 'ru') = 1
                  and (select count(*) from public.jurnal_admin) = n + 1
             then 'OK: seteaza_cuvinte_categorie golește RO, păstrează RU, scrie în jurnal'
             else 'EROARE: seteaza_cuvinte_categorie' end) || '|', false);

  -- 5. Ascundere: o problemă publicată înainte o păstrează și poate fi
  --    modificată; o problemă nouă în ea e refuzată; reactivarea o permite
  --    din nou. Ascunderea și reactivarea intră în jurnal.
  insert into public.probleme (titlu, descriere, stare, id_autor, id_categorie, data_publicare)
  values ('Gazonul s-a uscat', 'Gazonul din curte s-a uscat complet după vară.', 'publicata',
          v_u1, v_id, now())
  returning id into v_problema;
  perform public.seteaza_categorie_activa(v_id, false);
  perform set_config('test.ascunsa', v_id::text, false);
  perform set_config('test.problema', v_problema::text, false);
  select count(*) into n from public.jurnal_admin
   where actiune = 'categorie: ascunsa' and detalii like '#' || v_id || ' %';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 and not (select activa from public.categorii where id = v_id)
             then 'OK: ascunderea → activa = false, în jurnal'
             else 'EROARE: ascunderea → ' || n || ' intrări în jurnal' end) || '|', false);
  select count(*) into n from public.jurnal_admin;
  perform public.seteaza_categorie_activa(v_id, false);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select count(*) from public.jurnal_admin) = n
             then 'OK: a doua ascundere nu mai scrie în jurnal'
             else 'EROARE: a doua ascundere a scris în jurnal' end) || '|', false);

  perform set_config('request.jwt.claims',
    json_build_object('sub', v_u1::text, 'role', 'authenticated')::text, true);
  begin
    insert into public.probleme (titlu, descriere, stare, id_autor, id_categorie, data_publicare)
    values ('Altă problemă', 'O problemă nouă în categoria ascunsă, de test.', 'publicata',
            v_u1, v_id, now());
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: o problemă nouă într-o categorie ascunsă a fost permisă|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: problemă nouă în categoria ascunsă → refuzată (' || sqlerrm || ')|', false);
  end;
  begin
    update public.probleme set titlu = 'Gazonul s-a uscat tot' where id = v_problema;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when (select id_categorie from public.probleme where id = v_problema) = v_id
               then 'OK: problema veche își păstrează categoria ascunsă și poate fi modificată'
               else 'EROARE: problema veche și-a pierdut categoria' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: problema veche nu mai poate fi modificată (' || sqlerrm || ')|', false);
  end;
  -- O altă problemă, într-o categorie activă, nu poate fi mutată în cea
  -- ascunsă.
  select id into v_id2 from public.categorii where activa and id <> v_id order by id limit 1;
  insert into public.probleme (titlu, descriere, stare, id_autor, id_categorie, data_publicare)
  values ('Problemă de mutat', 'O problemă de test care încearcă să schimbe categoria.', 'publicata',
          v_u1, v_id2, now())
  returning id into v_problema;
  begin
    update public.probleme set id_categorie = v_id where id = v_problema;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: mutarea unei probleme într-o categorie ascunsă a fost permisă|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: mutarea într-o categorie ascunsă → refuzată (' || sqlerrm || ')|', false);
  end;

  -- Reactivarea, în jurnal.
  perform set_config('request.jwt.claims',
    json_build_object('sub', v_admin::text, 'role', 'authenticated')::text, true);
  v_id2 := public.adauga_categorie('Piscină test', 'Бассейн тест');
  perform public.seteaza_categorie_activa(v_id2, false);
  perform public.seteaza_categorie_activa(v_id2, true);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select activa from public.categorii where id = v_id2)
                  and exists (select 1 from public.jurnal_admin where actiune = 'categorie: reactivata'
                              and detalii like '#' || v_id2 || ' %')
             then 'OK: reactivarea → activa = true, în jurnal'
             else 'EROARE: reactivarea' end) || '|', false);
  -- O a doua categorie ascunsă, fără probleme (pentru partea B).
  perform public.seteaza_categorie_activa(v_id2, false);
  perform set_config('test.ascunsa_nefolosita', v_id2::text, false);

  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when (select count(*) from public.jurnal_admin) > v_jurnal
                  and not exists (select 1 from public.jurnal_admin j
                                  where j.data_actiunii >= now() and j.actiune like 'categorie:%'
                                    and j.id_admin <> v_admin)
             then 'OK: toate modificările de categorii au ca autor administratorul'
             else 'EROARE: intrări de categorii fără autorul corect' end) || '|', false);
  perform set_config('request.jwt.claims', '', true);
end $$;

-- B1. Utilizator obișnuit (u1, autorul problemei din categoria ascunsă).
select set_config('request.jwt.claims',
  json_build_object('sub', current_setting('test.u1'), 'role', 'authenticated')::text, false);
set role authenticated;

do $$
declare
  pas text[];
  v_ascunsa integer := current_setting('test.ascunsa')::integer;
  v_nefolosita integer := current_setting('test.ascunsa_nefolosita')::integer;
  incercari text[] := array[
    array['adauga_categorie', $q$select public.adauga_categorie('Hack', 'Хак')$q$],
    array['redenumeste_categorie', $q$select public.redenumeste_categorie((select min(id) from public.categorii), 'Hack', 'Хак')$q$],
    array['seteaza_cuvinte_categorie', $q$select public.seteaza_cuvinte_categorie((select min(id) from public.categorii), array['hack'], null)$q$],
    array['seteaza_categorie_activa', $q$select public.seteaza_categorie_activa((select min(id) from public.categorii), false)$q$],
    array['funcția ajutătoare categorie_inlocuieste_cuvinte', $q$select public.categorie_inlocuieste_cuvinte((select min(id) from public.categorii), 'ro', array['hack'])$q$],
    array['funcția ajutătoare categorie_cuvinte_curate', $q$select public.categorie_cuvinte_curate(array['x1'], 'ro')$q$],
    array['adăugare directă de categorie', $q$insert into public.categorii (denumire, denumire_ru) values ('Hack', 'Хак')$q$],
    array['redenumire directă', $q$update public.categorii set denumire = 'Hack'$q$],
    array['ascundere directă', $q$update public.categorii set activa = false$q$],
    array['ștergere directă de categorii', $q$delete from public.categorii$q$],
    array['adăugare directă de cuvânt', $q$insert into public.categorie_cuvinte (categorie_id, limba, cuvant) values ((select min(id) from public.categorii), 'ro', 'hack')$q$],
    array['modificare directă de cuvinte', $q$update public.categorie_cuvinte set cuvant = 'hack'$q$],
    array['ștergere directă de cuvinte', $q$delete from public.categorie_cuvinte$q$],
    array['scriere în jurnal_admin', $q$insert into public.jurnal_admin (id_admin, actiune) values (auth.uid(), 'categorie: adaugata')$q$]
  ];
  n integer;
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      get diagnostics n = row_count;
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || (case when n = 0 and (pas[2] like 'update%' or pas[2] like 'delete%')
                 then 'OK: refuzat — utilizator, ' || pas[1] || ' (0 rânduri)'
                 else 'EROARE: permis — utilizator, ' || pas[1] end) || '|', false);
    exception when others then
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'OK: refuzat — utilizator, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;

  -- Citirea: categoriile active da; cea ascunsă doar prin problema lui
  -- (vizibilă); cea ascunsă fără probleme nu; cuvintele da; jurnalul nu.
  select count(*) into n from public.categorii where id = v_ascunsa;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: utilizatorul vede categoria ascunsă a unei probleme vizibile'
             else 'EROARE: utilizatorul nu vede categoria problemei lui' end) || '|', false);
  select count(*) into n from public.categorii where id = v_nefolosita;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: utilizatorul nu vede o categorie ascunsă fără probleme'
             else 'EROARE: utilizatorul vede o categorie ascunsă fără probleme' end) || '|', false);
  select count(*) into n from public.categorii where activa;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n >= 6 then 'OK: utilizatorul vede categoriile active (' || n || ')'
             else 'EROARE: utilizatorul vede doar ' || n || ' categorii active' end) || '|', false);
  select count(*) into n from public.categorie_cuvinte;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n > 0 then 'OK: utilizatorul citește cuvintele-cheie (' || n || ')'
             else 'EROARE: utilizatorul nu poate citi cuvintele-cheie' end) || '|', false);
  select count(*) into n from public.jurnal_admin;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: utilizatorul nu vede jurnalul'
             else 'EROARE: utilizatorul vede ' || n || ' intrări din jurnal' end) || '|', false);
end $$;
reset role;

-- B2. Vizitator (anon).
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, false);
set role anon;
do $$
declare
  pas text[];
  v_nefolosita integer := current_setting('test.ascunsa_nefolosita')::integer;
  incercari text[] := array[
    array['adauga_categorie', $q$select public.adauga_categorie('Hack', 'Хак')$q$],
    array['redenumeste_categorie', $q$select public.redenumeste_categorie(1, 'Hack', 'Хак')$q$],
    array['seteaza_cuvinte_categorie', $q$select public.seteaza_cuvinte_categorie(1, array['hack'], null)$q$],
    array['seteaza_categorie_activa', $q$select public.seteaza_categorie_activa(1, false)$q$],
    array['adăugare directă de categorie', $q$insert into public.categorii (denumire) values ('Hack')$q$],
    array['modificare directă de categorii', $q$update public.categorii set activa = false$q$],
    array['adăugare directă de cuvânt', $q$insert into public.categorie_cuvinte (categorie_id, cuvant) values (1, 'hack')$q$],
    array['ștergere directă de cuvinte', $q$delete from public.categorie_cuvinte$q$]
  ];
  n integer;
begin
  foreach pas slice 1 in array incercari loop
    begin
      execute pas[2];
      get diagnostics n = row_count;
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || (case when n = 0 and (pas[2] like 'update%' or pas[2] like 'delete%')
                 then 'OK: refuzat — anon, ' || pas[1] || ' (0 rânduri)'
                 else 'EROARE: permis — anon, ' || pas[1] end) || '|', false);
    exception when others then
      perform set_config('test.rezultate', current_setting('test.rezultate')
        || 'OK: refuzat — anon, ' || pas[1] || ' (' || sqlerrm || ')|', false);
    end;
  end loop;
  select count(*) into n from public.categorii where id = v_nefolosita;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: vizitatorul nu vede o categorie ascunsă fără probleme'
             else 'EROARE: vizitatorul vede o categorie ascunsă fără probleme' end) || '|', false);
  select count(*) into n from public.categorii where activa;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n >= 6 then 'OK: vizitatorul vede categoriile active'
             else 'EROARE: vizitatorul vede doar ' || n || ' categorii active' end) || '|', false);
  select count(*) into n from public.categorie_cuvinte;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n > 0 then 'OK: vizitatorul citește cuvintele-cheie'
             else 'EROARE: vizitatorul nu poate citi cuvintele-cheie' end) || '|', false);
end $$;
reset role;

-- C. Drepturi.
do $$
declare
  r record;
  gasite integer := 0;
begin
  for r in
    select c.relname, coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type
    from pg_class c
    cross join lateral aclexplode(c.relacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.oid in ('public.categorii'::regclass, 'public.categorie_cuvinte'::regclass)
      and d.grantee <> c.relowner
      and (d.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER')
           or (d.privilege_type <> 'SELECT'
               and coalesce(ro.rolname, 'PUBLIC') in ('PUBLIC', 'anon', 'authenticated')))
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe ' || r.relname || '|', false);
  end loop;
  for r in
    select c.relname, coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type, a.attname
    from pg_attribute a
    join pg_class c on c.oid = a.attrelid
    cross join lateral aclexplode(a.attacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.oid in ('public.categorii'::regclass, 'public.categorie_cuvinte'::regclass)
      and a.attacl is not null and d.grantee <> c.relowner
      and d.privilege_type <> 'SELECT'
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe ' || r.relname || '.' || r.attname || '|', false);
  end loop;
  for r in
    select s.relname, coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type
    from pg_class s
    cross join lateral aclexplode(s.relacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where s.oid in ('public.categorii_id_seq'::regclass, 'public.categorie_cuvinte_id_seq'::regclass)
      and coalesce(ro.rolname, 'PUBLIC') in ('PUBLIC', 'anon', 'authenticated')
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe ' || r.relname || '|', false);
  end loop;
  if gasite = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: categorii și categorie_cuvinte — anon / authenticated doar SELECT; fără TRUNCATE / REFERENCES / TRIGGER pentru neproprietari; secvențele închise|', false);
  end if;

  -- Politicile de scriere directă au dispărut.
  select count(*) into gasite from pg_policies
   where schemaname = 'public' and tablename in ('categorii', 'categorie_cuvinte')
     and cmd <> 'SELECT';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when gasite = 0 then 'OK: nicio politică de scriere directă pe categorii și cuvinte'
             else 'EROARE: ' || gasite || ' politici de scriere directă rămase' end) || '|', false);

  for r in
    select p.proname, p.prosecdef, p.proconfig,
           has_function_privilege('anon', p.oid, 'execute') as anon,
           has_function_privilege('authenticated', p.oid, 'execute') as auth
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('adauga_categorie', 'redenumeste_categorie', 'seteaza_cuvinte_categorie',
                        'seteaza_categorie_activa', 'categorie_inlocuieste_cuvinte',
                        'categorie_nume_curat', 'categorie_cuvinte_curate',
                        'verifica_categoria_problemei')
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case
            when not (r.proconfig @> array['search_path=""'])
              then 'EROARE: ' || r.proname || ' nu are search_path gol (' || coalesce(r.proconfig::text, 'null') || ')'
            when r.proname in ('adauga_categorie', 'redenumeste_categorie', 'seteaza_cuvinte_categorie',
                               'seteaza_categorie_activa')
              then case when r.prosecdef and r.auth and not r.anon
                        then 'OK: ' || r.proname || ' — security definer, search_path gol, doar authenticated'
                        else 'EROARE: ' || r.proname || ': definer ' || r.prosecdef || ', anon ' || r.anon
                             || ', authenticated ' || r.auth end
            else case when not r.auth and not r.anon
                      then 'OK: ' || r.proname || ' nu poate fi apelată de anon / authenticated'
                      else 'EROARE: ' || r.proname || ' poate fi apelată de anon / authenticated' end
          end) || '|', false);
  end loop;
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
