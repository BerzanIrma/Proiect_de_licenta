-- Verificare în baza de date pentru destinația notificărilor
-- (mesaje_destinatie.sql):
--   A. notificările noi primesc id_solutie / id_comentariu corecte, regulile
--      vechi rămân (nicio notificare pentru propria acțiune, fără nume la
--      evaluare), iar ștergerea conținutului golește doar legătura;
--   B. un utilizator obișnuit și un vizitator (anon) încearcă să scrie
--      coloanele noi ocolind aplicația;
--   C. nimeni în afara proprietarului nu are TRUNCATE / REFERENCES /
--      TRIGGER pe mesaje; funcțiile nu pot fi executate de utilizatori.
-- Se rulează SEPARAT, după mesaje_destinatie.sql: Supabase → SQL Editor →
-- lipește tot fișierul → Run. Necesită cel puțin TREI conturi cu rolul
-- „utilizator” (în ordinea înregistrării: u1 = „Biani”, autorul problemei;
-- u2 = „Ana”, autoarea soluției; u3 = „Ion”, care comentează și evaluează).
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea (problema, soluțiile, comentariile, evaluările,
-- punctele și notificările de test), deci nu se salvează nimic.
--   „OK: …”      = comportament corect;
--   „EROARE: …”  = greșeală sau gaură de securitate;
--   „INFO: …”    = verificare sărită (lipsesc date).

select set_config('test.rezultate', '', false);

select set_config('test.u1',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare limit 1), ''), false);
select set_config('test.u2',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare offset 1 limit 1), ''), false);
select set_config('test.u3',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare offset 2 limit 1), ''), false);

-- A. Scenariile (rulat ca proprietar al bazei; se anulează la final).
do $$
declare
  biani uuid;  -- u1: autorul problemei
  ana uuid;    -- u2: autoarea soluției
  ion uuid;    -- u3: comentează și evaluează
  v_problema bigint;
  s_ana bigint;
  s_biani bigint;
  c_ion bigint;
  c_ion2 bigint;
  n integer;
  inainte integer;
  m record;
begin
  if current_setting('test.u1') = '' or current_setting('test.u2') = ''
     or current_setting('test.u3') = '' then
    raise exception 'Verificarea are nevoie de cel puțin trei conturi cu rolul „utilizator”.';
  end if;
  biani := current_setting('test.u1')::uuid;
  ana := current_setting('test.u2')::uuid;
  ion := current_setting('test.u3')::uuid;

  insert into public.probleme (titlu, descriere, stare, id_autor, data_publicare)
  values ('Test destinatie', 'Problemă de test pentru destinația notificărilor.',
          'publicata', biani, now())
  returning id into v_problema;

  -- 1. Soluția Anei → Biani: solutie_noua cu id_solutie = soluția Anei,
  --    fără id_comentariu.
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, ana, 'Soluția Anei, de test.') returning id into s_ana;
  select * into m from public.mesaje
   where id_destinatar = biani and tip = 'solutie_noua' and id_problema = v_problema;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when m.id_solutie = s_ana and m.id_comentariu is null
             then 'OK: soluție nouă → id_solutie = soluția nouă, fără id_comentariu'
             else 'EROARE: soluție nouă → id_solutie ' || coalesce(m.id_solutie::text, 'null')
                  || ' (trebuia ' || s_ana || '), id_comentariu ' || coalesce(m.id_comentariu::text, 'null') end)
    || '|', false);

  -- Soluția lui Biani la propria problemă → tot nicio notificare.
  select count(*) into inainte from public.mesaje where id_destinatar = biani;
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, biani, 'Soluția lui Biani, de test.') returning id into s_biani;
  select count(*) - inainte into n from public.mesaje where id_destinatar = biani;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: soluția la propria problemă → nicio notificare'
             else 'EROARE: soluția la propria problemă a creat ' || n || ' notificări' end) || '|', false);

  -- 2. Ion comentează soluția Anei → Ana (comentariu_nou) și Biani
  --    (comentariu_la_problema), ambele cu id_solutie = soluția Anei și
  --    id_comentariu = comentariul lui Ion; Ion nu primește nimic.
  insert into public.comentarii (id_solutie, id_autor, text)
  values (s_ana, ion, 'Comentariul lui Ion.') returning id into c_ion;
  select count(*) into n from public.mesaje
   where id_destinatar = ana and tip = 'comentariu_nou'
     and id_solutie = s_ana and id_comentariu = c_ion;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: comentariu nou → Ana: id_solutie și id_comentariu corecte'
             else 'EROARE: comentariu nou → Ana are ' || n || ' notificări cu destinația corectă (trebuia 1)' end) || '|', false);
  select count(*) into n from public.mesaje
   where id_destinatar = biani and tip = 'comentariu_la_problema'
     and id_solutie = s_ana and id_comentariu = c_ion;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: comentariu nou → Biani (autorul problemei): id_solutie și id_comentariu corecte'
             else 'EROARE: comentariu nou → Biani are ' || n || ' notificări cu destinația corectă (trebuia 1)' end) || '|', false);
  select count(*) into n from public.mesaje where id_destinatar = ion;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: Ion nu primește nimic pentru propriul comentariu'
             else 'EROARE: Ion a primit ' || n || ' notificări' end) || '|', false);

  -- Autorul problemei = autorul soluției → o singură notificare, cu
  -- destinația corectă.
  select count(*) into inainte from public.mesaje where id_destinatar = biani;
  insert into public.comentarii (id_solutie, id_autor, text)
  values (s_biani, ion, 'Alt comentariu al lui Ion.') returning id into c_ion2;
  select count(*) - inainte into n from public.mesaje where id_destinatar = biani;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 and exists (select 1 from public.mesaje
                                    where id_destinatar = biani and tip = 'comentariu_nou'
                                      and id_solutie = s_biani and id_comentariu = c_ion2)
             then 'OK: autorul problemei = autorul soluției → o singură notificare, cu destinația corectă'
             else 'EROARE: autorul problemei = autorul soluției → ' || n || ' notificări' end) || '|', false);

  -- Comentariul Anei la propria soluție → Ana nu primește nimic.
  select count(*) into inainte from public.mesaje where id_destinatar = ana;
  insert into public.comentarii (id_solutie, id_autor, text) values (s_ana, ana, 'Răspunsul Anei.');
  select count(*) - inainte into n from public.mesaje where id_destinatar = ana;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: comentariul la propria soluție → autorul ei nu primește nimic'
             else 'EROARE: comentariul la propria soluție → ' || n || ' notificări pentru autor' end) || '|', false);

  -- 3. Evaluare: Ion dă 5 stele soluției Anei → id_solutie = soluția Anei,
  --    fără id_comentariu și fără nume.
  insert into public.evaluari (id_solutie, id_utilizator, valoare) values (s_ana, ion, 5);
  select * into m from public.mesaje
   where id_destinatar = ana and tip = 'evaluare_noua' and id_problema = v_problema
   order by id desc limit 1;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when m.id_solutie = s_ana and m.id_comentariu is null and m.nume_autor is null
                  and m.stele = 5
             then 'OK: evaluare nouă → id_solutie = soluția evaluată, fără comentariu și fără nume'
             else 'EROARE: evaluare nouă → id_solutie ' || coalesce(m.id_solutie::text, 'null')
                  || ', id_comentariu ' || coalesce(m.id_comentariu::text, 'null')
                  || ', nume ' || coalesce(m.nume_autor, 'null') end) || '|', false);

  -- Ordinea triggerelor: totalul din notificare include punctele noi.
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when m.puncte is null
               then 'INFO: reguli_puncte nu dă puncte pentru solutie_utila; totalul nu a fost verificat'
             when m.total_puncte = (select puncte from public.profiluri where id = ana)
               then 'OK: totalul din evaluare include punctele noi (ordinea triggerelor e păstrată)'
             else 'EROARE: totalul din evaluare (' || coalesce(m.total_puncte::text, 'null')
                  || ') diferă de profil' end) || '|', false);

  -- Autoevaluarea e refuzată și nu creează notificare.
  select count(*) into inainte from public.mesaje where id_destinatar = ana;
  begin
    insert into public.evaluari (id_solutie, id_utilizator, valoare) values (s_ana, ana, 5);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: autoevaluarea a fost permisă|', false);
  exception when others then
    select count(*) - inainte into n from public.mesaje where id_destinatar = ana;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: autoevaluarea e refuzată, fără notificare'
               else 'EROARE: autoevaluarea a creat notificări' end) || '|', false);
  end;

  -- 4. Regula destinatie_dupa_tip: o notificare de moderare nu poate avea
  --    id_solutie, iar o soluție nouă nu poate avea id_comentariu.
  begin
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_solutie)
    values (ana, 'continut_ascuns', 'solutie', 'fals', s_ana);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: o notificare de moderare a fost salvată cu id_solutie|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: regula refuză id_solutie la notificările de moderare (' || sqlerrm || ')|', false);
  end;
  begin
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_solutie, id_comentariu)
    values (biani, 'solutie_noua', 'solutie', 'fals', s_ana, c_ion);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: o notificare solutie_noua a fost salvată cu id_comentariu|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: regula refuză id_comentariu la soluție nouă (' || sqlerrm || ')|', false);
  end;

  -- Notificările vechi (fără destinație) rămân valide.
  select count(*) into n from public.mesaje where id_solutie is null and id_comentariu is null;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || 'OK: notificări fără destinație (vechi sau de alt tip) rămase valide: ' || n || '|', false);

  -- 5. Ștergerea definitivă a comentariului → notificările rămân, cu
  --    id_comentariu = null și id_solutie neschimbat.
  select count(*) into inainte from public.mesaje where id_comentariu = c_ion;
  delete from public.comentarii where id = c_ion;
  select count(*) into n from public.mesaje
   where id_problema = v_problema and tip::text in ('comentariu_nou', 'comentariu_la_problema')
     and id_comentariu is null and id_solutie = s_ana;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when inainte = 2 and n = 2
             then 'OK: comentariul șters → notificările rămân, id_comentariu = null, id_solutie păstrat'
             else 'EROARE: comentariul șters → ' || n || ' din ' || inainte || ' notificări rămase corect' end) || '|', false);

  -- Ștergerea definitivă a soluției (cu comentariile ei, în cascadă) →
  -- notificările rămân, cu ambele coloane null. Nicio regulă nu blochează
  -- ștergerea.
  select count(*) into inainte from public.mesaje where id_solutie = s_biani;
  begin
    delete from public.solutii where id = s_biani;
    select count(*) into n from public.mesaje
     where id_problema = v_problema and id_solutie is null and id_comentariu is null
       and tip::text = 'comentariu_nou' and id_destinatar = biani;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when inainte >= 1 and n >= 1
               then 'OK: soluția ștearsă → notificările rămân, cu id_solutie și id_comentariu = null'
               else 'EROARE: soluția ștearsă → ' || n || ' notificări rămase corect (înainte ' || inainte || ')' end)
      || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ștergerea soluției a fost blocată (' || sqlerrm || ')|', false);
  end;

  -- Identitatea: tot nicio coloană cu id de utilizator în afară de
  -- destinatar.
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'mesaje'
     and data_type = 'uuid' and column_name <> 'id_destinatar';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: mesajele nu păstrează id-ul altui utilizator decât destinatarul'
             else 'EROARE: mesaje are ' || n || ' coloane cu id de utilizator în plus' end) || '|', false);
end $$;

-- B1. Utilizator obișnuit (u1). Notificările de test de mai sus există încă
--     (rularea se anulează abia la final).
select set_config('request.jwt.claims',
  json_build_object('sub', current_setting('test.u1'), 'role', 'authenticated')::text, false);
set role authenticated;

do $$
declare
  pas text[];
  incercari text[] := array[
    array['adăugare de notificare cu id_solutie', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_solutie) values (auth.uid(), 'solutie_noua', 'solutie', 'fals', (select min(id) from public.solutii))$q$],
    array['adăugare de notificare cu id_comentariu', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_comentariu) values (auth.uid(), 'comentariu_nou', 'solutie', 'fals', (select min(id) from public.comentarii))$q$],
    array['schimbarea id_solutie', $q$update public.mesaje set id_solutie = (select min(id) from public.solutii) where id_destinatar = auth.uid()$q$],
    array['ștergerea id_solutie', $q$update public.mesaje set id_solutie = null where id_destinatar = auth.uid()$q$],
    array['schimbarea id_comentariu', $q$update public.mesaje set id_comentariu = (select min(id) from public.comentarii) where id_destinatar = auth.uid()$q$],
    array['ștergerea id_comentariu', $q$update public.mesaje set id_comentariu = null where id_destinatar = auth.uid()$q$],
    array['ștergerea notificărilor', $q$delete from public.mesaje where id_destinatar = auth.uid()$q$],
    array['notifica_solutie_noua', $q$select public.notifica_solutie_noua()$q$],
    array['notifica_comentariu_nou', $q$select public.notifica_comentariu_nou()$q$],
    array['notifica_evaluare_noua', $q$select public.notifica_evaluare_noua()$q$]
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

  -- Citește coloanele noi doar la propriile notificări.
  begin
    select count(*) into n from public.mesaje
     where id_destinatar <> auth.uid()
       and (id_solutie is not null or id_comentariu is not null);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: utilizatorul nu vede destinația notificărilor altora'
               else 'EROARE: utilizatorul vede ' || n || ' notificări ale altora' end) || '|', false);
    select count(*) into n from public.mesaje
     where id_destinatar = auth.uid() and id_solutie is not null;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n > 0 then 'OK: utilizatorul își citește destinația propriilor notificări (' || n || ')'
               else 'EROARE: utilizatorul nu vede id_solutie la propriile notificări' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: utilizatorul nu poate citi coloanele noi (' || sqlerrm || ')|', false);
  end;
end $$;
reset role;

-- B2. Vizitator (anon).
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, false);
set role anon;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['citirea coloanelor noi', $q$select id_solutie, id_comentariu from public.mesaje$q$],
    array['adăugare de notificare cu destinație', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, id_solutie) values (current_setting('test.u1')::uuid, 'solutie_noua', 'solutie', 'fals', 1)$q$],
    array['modificarea id_solutie', $q$update public.mesaje set id_solutie = null$q$],
    array['modificarea id_comentariu', $q$update public.mesaje set id_comentariu = null$q$],
    array['notifica_solutie_noua', $q$select public.notifica_solutie_noua()$q$],
    array['notifica_comentariu_nou', $q$select public.notifica_comentariu_nou()$q$],
    array['notifica_evaluare_noua', $q$select public.notifica_evaluare_noua()$q$]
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

-- C. Drepturi: nimeni în afara proprietarului nu are TRUNCATE, REFERENCES
--    sau TRIGGER pe mesaje; PUBLIC, anon și authenticated nu au INSERT,
--    DELETE sau UPDATE la nivel de tabel; pe coloane, UPDATE doar pe
--    citit_la (deci nimic pe id_solutie / id_comentariu); funcțiile nu pot
--    fi executate de anon / authenticated și rămân security definer.
do $$
declare
  r record;
  gasite integer := 0;
begin
  for r in
    select coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type
    from pg_class c
    cross join lateral aclexplode(c.relacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.oid = 'public.mesaje'::regclass
      and d.grantee <> c.relowner
      and (d.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER')
           or (d.privilege_type in ('INSERT', 'DELETE', 'UPDATE')
               and coalesce(ro.rolname, 'PUBLIC') in ('PUBLIC', 'anon', 'authenticated')))
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe mesaje|', false);
  end loop;
  for r in
    select coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type, a.attname
    from pg_attribute a
    join pg_class c on c.oid = a.attrelid
    cross join lateral aclexplode(a.attacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.oid = 'public.mesaje'::regclass
      and a.attacl is not null
      and d.grantee <> c.relowner
      and (d.privilege_type in ('REFERENCES', 'INSERT')
           or (d.privilege_type = 'UPDATE' and a.attname <> 'citit_la'))
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe mesaje.' || r.attname || '|', false);
  end loop;
  if gasite = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: niciun neproprietar nu are TRUNCATE / REFERENCES / TRIGGER; nici INSERT / DELETE / UPDATE pentru PUBLIC, anon, authenticated (în afară de citit_la)|', false);
  end if;

  -- Coloanele noi: authenticated are doar SELECT.
  select count(*) into gasite
    from information_schema.column_privileges
   where table_schema = 'public' and table_name = 'mesaje'
     and column_name in ('id_solutie', 'id_comentariu')
     and grantee = 'authenticated' and privilege_type = 'SELECT';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when gasite = 2 then 'OK: authenticated are SELECT pe id_solutie și id_comentariu'
             else 'EROARE: authenticated are SELECT pe ' || gasite || ' din cele 2 coloane noi' end) || '|', false);

  for r in
    select p.proname, p.prosecdef,
           has_function_privilege('anon', p.oid, 'execute') as anon,
           has_function_privilege('authenticated', p.oid, 'execute') as auth
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('notifica_solutie_noua', 'notifica_comentariu_nou',
                        'notifica_evaluare_noua')
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when not r.anon and not r.auth and r.prosecdef
               then 'OK: ' || r.proname || ' e security definer și nu poate fi executată de anon / authenticated'
               else 'EROARE: ' || r.proname || ': security definer ' || r.prosecdef
                    || ', anon ' || r.anon || ', authenticated ' || r.auth end) || '|', false);
  end loop;

  -- Ordinea triggerelor pe evaluari.
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when exists (select 1 from pg_trigger
                          where tgrelid = 'public.evaluari'::regclass and tgname = 'z_mesaj_evaluare_noua')
               and exists (select 1 from pg_trigger
                           where tgrelid = 'public.evaluari'::regclass and tgname = 't_puncte_solutie')
             then 'OK: triggerele t_puncte_solutie și z_mesaj_evaluare_noua există (ordinea alfabetică e păstrată)'
             else 'EROARE: lipsește t_puncte_solutie sau z_mesaj_evaluare_noua pe evaluari' end) || '|', false);
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
