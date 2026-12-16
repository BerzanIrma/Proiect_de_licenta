-- Verificare în baza de date pentru notificările noi (mesaje_notificari.sql):
--   A. scenariile 1–6: triggerele creează exact notificările așteptate și
--      NICIUNA pentru propria acțiune sau propriul conținut;
--   B. un utilizator obișnuit și un vizitator (anon) încearcă să creeze sau
--      să modifice notificări ocolind aplicația;
--   C. nimeni în afara proprietarului nu are TRUNCATE / REFERENCES /
--      TRIGGER pe mesaje.
-- Se rulează SEPARAT, după mesaje_notificari.sql: Supabase → SQL Editor →
-- lipește tot fișierul → Run. Necesită cel puțin TREI conturi cu rolul
-- „utilizator” (în ordinea înregistrării, în test: u1 = „Biani”, autorul
-- problemei; u2 = „Ana”, autoarea soluției; u3 = „Ion”, care comentează și
-- evaluează) și, pentru raportare_noua, cel puțin un „administrator”.
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea (problema, soluțiile, comentariile, evaluările,
-- raportările, punctele și notificările de test), deci nu se salvează nimic.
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
  s_biani bigint;  -- soluția lui Biani la propria problemă
  s_ana bigint;    -- soluția Anei la problema lui Biani
  n integer;
  n_admini integer;
  admin1 uuid;
  v_regula integer;
  v_total integer;
  inainte integer;
  inainte_admin integer;
  m record;
begin
  if current_setting('test.u1') = '' or current_setting('test.u2') = ''
     or current_setting('test.u3') = '' then
    raise exception 'Verificarea are nevoie de cel puțin trei conturi cu rolul „utilizator”.';
  end if;
  biani := current_setting('test.u1')::uuid;
  ana := current_setting('test.u2')::uuid;
  ion := current_setting('test.u3')::uuid;

  -- Problema de test a lui Biani, publicată.
  insert into public.probleme (titlu, descriere, stare, id_autor, data_publicare)
  values ('Test notificari', 'Problemă de test pentru verificarea notificărilor.',
          'publicata', biani, now())
  returning id into v_problema;

  -- Scenariul 1: Ana adaugă o soluție → Biani primește solutie_noua, cu
  -- numele Anei; Ana nu primește nimic.
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, ana, 'Soluția Anei, de test.') returning id into s_ana;
  select count(*) into n from public.mesaje
   where id_destinatar = biani and tip = 'solutie_noua' and id_problema = v_problema
     and nume_autor = (select nume from public.profiluri where id = ana);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: 1. soluția Anei → Biani primește solutie_noua, cu numele Anei'
             else 'EROARE: 1. soluția Anei → Biani are ' || n || ' notificări solutie_noua cu numele Anei (trebuia 1)' end) || '|', false);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_problema = v_problema;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: 1. Ana nu primește nimic pentru propria soluție'
             else 'EROARE: 1. Ana a primit ' || n || ' notificări pentru propria soluție' end) || '|', false);

  -- Scenariul 5: soluția lui Biani la propria problemă → nimic.
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, biani, 'Soluția lui Biani, de test.') returning id into s_biani;
  select count(*) into n from public.mesaje
   where id_destinatar = biani and tip = 'solutie_noua' and id_problema = v_problema;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: 5. soluția la propria problemă → nicio notificare'
             else 'EROARE: 5. soluția la propria problemă a creat o notificare' end) || '|', false);

  -- Scenariul 2a: Ion comentează la soluția Anei → Ana: comentariu_nou;
  -- Biani: comentariu_la_problema; ambele cu numele lui Ion; Ion: nimic.
  insert into public.comentarii (id_solutie, id_autor, text) values (s_ana, ion, 'Comentariul lui Ion.');
  select count(*) into n from public.mesaje
   where id_destinatar = ana and tip = 'comentariu_nou' and id_problema = v_problema
     and nume_autor = (select nume from public.profiluri where id = ion);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: 2. comentariul lui Ion → Ana primește comentariu_nou, cu numele lui Ion'
             else 'EROARE: 2. comentariul lui Ion → Ana are ' || n || ' notificări comentariu_nou (trebuia 1)' end) || '|', false);
  select count(*) into n from public.mesaje
   where id_destinatar = biani and tip = 'comentariu_la_problema' and id_problema = v_problema
     and nume_autor = (select nume from public.profiluri where id = ion);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: 2. comentariul lui Ion → Biani (autorul problemei) primește comentariu_la_problema'
             else 'EROARE: 2. comentariul lui Ion → Biani are ' || n || ' notificări comentariu_la_problema (trebuia 1)' end) || '|', false);
  select count(*) into n from public.mesaje where id_destinatar = ion;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: 2. Ion nu primește nimic pentru propriul comentariu'
             else 'EROARE: 2. Ion a primit ' || n || ' notificări' end) || '|', false);

  -- Scenariul 2b: Ion comentează la soluția lui Biani (autorul problemei e
  -- și autorul soluției) → Biani primește O SINGURĂ notificare.
  select count(*) into inainte from public.mesaje where id_destinatar = biani;
  insert into public.comentarii (id_solutie, id_autor, text) values (s_biani, ion, 'Alt comentariu al lui Ion.');
  select count(*) - inainte into n from public.mesaje where id_destinatar = biani;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 and exists (select 1 from public.mesaje
                                    where id_destinatar = biani and tip = 'comentariu_nou' and id_problema = v_problema)
             then 'OK: 2. autorul problemei = autorul soluției → o singură notificare (comentariu_nou)'
             else 'EROARE: 2. autorul problemei = autorul soluției → ' || n || ' notificări (trebuia 1)' end) || '|', false);

  -- Scenariul 5: comentariu la propria soluție → autorul ei nu primește
  -- nimic (Biani, autorul problemei, primește comentariu_la_problema);
  -- comentariul autorului problemei → el nu primește nimic.
  select count(*) into inainte from public.mesaje where id_destinatar = ana;
  insert into public.comentarii (id_solutie, id_autor, text) values (s_ana, ana, 'Răspunsul Anei.');
  select count(*) - inainte into n from public.mesaje where id_destinatar = ana;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: 5. comentariul la propria soluție → autorul ei nu primește nimic'
             else 'EROARE: 5. comentariul la propria soluție → ' || n || ' notificări pentru autor' end) || '|', false);
  select count(*) into inainte from public.mesaje where id_destinatar = biani;
  insert into public.comentarii (id_solutie, id_autor, text) values (s_ana, biani, 'Comentariul lui Biani.');
  select count(*) - inainte into n from public.mesaje where id_destinatar = biani;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: 5. comentariul autorului problemei → el nu primește nimic'
             else 'EROARE: 5. comentariul autorului problemei → ' || n || ' notificări pentru el' end) || '|', false);

  -- Scenariul 4: Biani dă 5 stele soluției Anei → Ana primește
  -- evaluare_noua cu 5 stele, +puncte (din reguli_puncte) și totalul ei de
  -- după acordare; fără nume.
  select puncte into v_regula from public.reguli_puncte where tip = 'solutie_utila';
  insert into public.evaluari (id_solutie, id_utilizator, valoare) values (s_ana, biani, 5);
  select puncte into v_total from public.profiluri where id = ana;
  select count(*) into n from public.mesaje
   where id_destinatar = ana and tip = 'evaluare_noua' and id_problema = v_problema;
  select * into m from public.mesaje
   where id_destinatar = ana and tip = 'evaluare_noua' and id_problema = v_problema
   order by id desc limit 1;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when coalesce(v_regula, 0) = 0
               then 'INFO: 4. reguli_puncte nu dă puncte pentru solutie_utila; notificarea are doar stelele'
             when n = 1 and m.stele = 5 and m.puncte = v_regula and m.total_puncte = v_total
               then 'OK: 4. 5 stele → Ana primește evaluare_noua: 5 stele, +' || m.puncte
                    || ' puncte, total ' || m.total_puncte || ' (egal cu profilul)'
             else 'EROARE: 4. 5 stele → ' || n || ' notificări; stele ' || coalesce(m.stele::text, 'null')
                  || ', puncte ' || coalesce(m.puncte::text, 'null') || ' (trebuia ' || v_regula
                  || '), total ' || coalesce(m.total_puncte::text, 'null') || ' (trebuia ' || v_total || ')' end)
    || '|', false);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n >= 1 and m.nume_autor is null
             then 'OK: 4. evaluarea nu conține numele celui care a dat stelele'
             else 'EROARE: 4. evaluarea conține un nume' end) || '|', false);

  -- Scenariul 4: Ion dă 3 stele → Ana primește evaluare_noua cu 3 stele,
  -- fără puncte și fără total.
  insert into public.evaluari (id_solutie, id_utilizator, valoare) values (s_ana, ion, 3);
  select * into m from public.mesaje
   where id_destinatar = ana and tip = 'evaluare_noua' and id_problema = v_problema
   order by id desc limit 1;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when m.stele = 3 and m.puncte is null and m.total_puncte is null and m.nume_autor is null
             then 'OK: 4. 3 stele → evaluare_noua cu 3 stele, fără puncte și fără total'
             else 'EROARE: 4. 3 stele → stele ' || coalesce(m.stele::text, 'null') || ', puncte '
                  || coalesce(m.puncte::text, 'null') || ', total ' || coalesce(m.total_puncte::text, 'null') end)
    || '|', false);

  -- Scenariul 5: autoevaluarea e refuzată și nu creează notificare.
  select count(*) into inainte from public.mesaje where id_destinatar = ana;
  begin
    insert into public.evaluari (id_solutie, id_utilizator, valoare) values (s_ana, ana, 5);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: 5. autoevaluarea a fost permisă|', false);
  exception when others then
    select count(*) - inainte into n from public.mesaje where id_destinatar = ana;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: 5. autoevaluarea e refuzată, fără notificare'
               else 'EROARE: 5. autoevaluarea a creat notificări' end) || '|', false);
  end;

  -- Scenariul 5: problema marcată rezolvată de autor (+5 lui însuși) →
  -- nicio notificare de evaluare sau de puncte.
  perform set_config('request.jwt.claims',
    json_build_object('sub', biani::text, 'role', 'authenticated')::text, true);
  select count(*) into inainte from public.mesaje
   where id_destinatar = biani and tip::text <> 'nivel_nou';
  update public.probleme set stare = 'rezolvata' where id = v_problema;
  select count(*) - inainte into n from public.mesaje
   where id_destinatar = biani and tip::text <> 'nivel_nou';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: 5. problema marcată rezolvată de autor → nicio notificare (în afară de un eventual nivel nou)'
             else 'EROARE: 5. problema rezolvată a creat ' || n || ' notificări' end) || '|', false);
  perform set_config('request.jwt.claims', '', true);

  -- Scenariul 6: urcarea la Silver și apoi la Gold → câte o notificare;
  -- coborârea și rămânerea pe același nivel → nimic.
  update public.profiluri set puncte = 499 where id = ana;
  select count(*) into inainte from public.mesaje where id_destinatar = ana and tip = 'nivel_nou';
  update public.profiluri set puncte = 500 where id = ana;
  update public.profiluri set puncte = 600 where id = ana;
  update public.profiluri set puncte = 1500 where id = ana;
  update public.profiluri set puncte = 100 where id = ana;
  select count(*) - inainte into n from public.mesaje where id_destinatar = ana and tip = 'nivel_nou';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 2
              and exists (select 1 from public.mesaje where id_destinatar = ana and tip = 'nivel_nou' and nivel = 'Silver')
              and exists (select 1 from public.mesaje where id_destinatar = ana and tip = 'nivel_nou' and nivel = 'Gold')
             then 'OK: 6. nivel nou → Silver și Gold, câte o dată; fără notificare la coborâre'
             else 'EROARE: 6. nivel nou → ' || n || ' notificări (trebuia 2: Silver, Gold)' end) || '|', false);

  -- Scenariul 3: raportări → fiecare administrator primește câte o
  -- notificare pentru fiecare raportare, fără nume; autorul raportat nu
  -- primește nimic; administratorul care raportează nu o primește.
  select count(*) into n_admini from public.profiluri where rol = 'administrator';
  if n_admini = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'INFO: 3. niciun cont administrator; raportare_noua nu a fost verificată|', false);
  else
    select count(*) into inainte from public.mesaje where id_destinatar = ana;
    insert into public.raportari (id_utilizator, tip_continut, id_solutie, motiv)
    values (ion, 'solutie', s_ana, 'Raportare de test');
    insert into public.raportari (id_utilizator, tip_continut, id_solutie, motiv)
    values (biani, 'solutie', s_ana, 'A doua raportare de test');
    select count(*) into n from public.mesaje
     where tip = 'raportare_noua' and id_problema = v_problema;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 2 * n_admini
               then 'OK: 3. 2 raportări → câte 2 notificări pentru fiecare dintre cei ' || n_admini || ' administratori'
               else 'EROARE: 3. 2 raportări → ' || n || ' notificări (trebuia ' || 2 * n_admini || ')' end) || '|', false);
    select count(*) into n from public.mesaje
     where tip = 'raportare_noua' and id_problema = v_problema
       and (nume_autor is not null or id_destinatar in (biani, ana, ion));
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: 3. raportarea nu conține nume și nu ajunge la utilizatori obișnuiți'
               else 'EROARE: 3. ' || n || ' notificări de raportare cu nume sau la utilizatori obișnuiți' end) || '|', false);
    select count(*) - inainte into n from public.mesaje where id_destinatar = ana;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: 3. autoarea conținutului raportat nu află nimic la raportare'
               else 'EROARE: 3. autoarea conținutului raportat a primit ' || n || ' notificări' end) || '|', false);

    select id into admin1 from public.profiluri where rol = 'administrator' order by data_inregistrare limit 1;
    select count(*) into inainte from public.mesaje where tip = 'raportare_noua' and id_problema = v_problema;
    select count(*) into inainte_admin from public.mesaje where id_destinatar = admin1;
    insert into public.raportari (id_utilizator, tip_continut, id_solutie, motiv)
    values (admin1, 'solutie', s_biani, 'Raportare a unui administrator');
    select count(*) - inainte into n from public.mesaje where tip = 'raportare_noua' and id_problema = v_problema;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = n_admini - 1
                and (select count(*) from public.mesaje where id_destinatar = admin1) = inainte_admin
               then 'OK: 3. administratorul care raportează nu primește notificarea (ceilalți: ' || n || ')'
               else 'EROARE: 3. raportarea unui administrator → ' || n || ' notificări (trebuia ' || n_admini - 1 || ')' end) || '|', false);
  end if;

  -- Identitatea: singura coloană cu id de utilizator din mesaje este
  -- destinatarul; numele apare doar la soluții și comentarii.
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'mesaje'
     and data_type = 'uuid' and column_name <> 'id_destinatar';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: mesajele nu păstrează id-ul altui utilizator decât destinatarul'
             else 'EROARE: mesaje are ' || n || ' coloane cu id de utilizator în plus' end) || '|', false);
  select count(*) into n from public.mesaje
   where nume_autor is not null
     and tip::text not in ('solutie_noua', 'comentariu_nou', 'comentariu_la_problema');
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: numele apare doar la soluție nouă și comentariu nou'
             else 'EROARE: ' || n || ' notificări de alt tip conțin un nume' end) || '|', false);

  -- Ștergerea definitivă a problemei → notificările rămân, fără legătură.
  select count(*) into inainte from public.mesaje where id_problema = v_problema;
  delete from public.probleme where id = v_problema;
  select count(*) into n from public.mesaje
   where id_problema is null and titlu_problema = 'Test notificari';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n >= inainte and inainte > 0
             then 'OK: problema ștearsă → notificările rămân, cu id_problema = null (' || n || ')'
             else 'EROARE: după ștergerea problemei au rămas ' || n || ' din ' || inainte || ' notificări' end) || '|', false);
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
    array['adăugare de notificare solutie_noua pentru sine', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (auth.uid(), 'solutie_noua', 'solutie', 'fals')$q$],
    array['adăugare de notificare evaluare_noua pentru altcineva', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, stele, puncte, total_puncte) values (current_setting('test.u2')::uuid, 'evaluare_noua', 'solutie', 'fals', 5, 999, 999)$q$],
    array['adăugare de notificare nivel_nou', $q$insert into public.mesaje (id_destinatar, tip, nivel) values (auth.uid(), 'nivel_nou', 'Gold')$q$],
    array['schimbarea stelelor dintr-o notificare', $q$update public.mesaje set stele = 5 where id_destinatar = auth.uid()$q$],
    array['schimbarea punctelor dintr-o notificare', $q$update public.mesaje set puncte = 999 where id_destinatar = auth.uid()$q$],
    array['schimbarea totalului dintr-o notificare', $q$update public.mesaje set total_puncte = 999 where id_destinatar = auth.uid()$q$],
    array['schimbarea numelui dintr-o notificare', $q$update public.mesaje set nume_autor = 'Admin' where id_destinatar = auth.uid()$q$],
    array['schimbarea nivelului dintr-o notificare', $q$update public.mesaje set nivel = 'Gold' where id_destinatar = auth.uid()$q$],
    array['schimbarea problemei legate', $q$update public.mesaje set id_problema = null where id_destinatar = auth.uid()$q$],
    array['schimbarea tipului unei notificări', $q$update public.mesaje set tip = 'raportare_noua' where id_destinatar = auth.uid()$q$],
    array['ștergerea notificărilor', $q$delete from public.mesaje where id_destinatar = auth.uid()$q$],
    array['acordarea de puncte proprii (recompense)', $q$insert into public.recompense (id_utilizator, tip, puncte) values (auth.uid(), 'solutie_utila', 1000)$q$],
    array['notifica_raportare_noua', $q$select public.notifica_raportare_noua()$q$],
    array['notifica_solutie_noua', $q$select public.notifica_solutie_noua()$q$],
    array['notifica_comentariu_nou', $q$select public.notifica_comentariu_nou()$q$],
    array['notifica_evaluare_noua', $q$select public.notifica_evaluare_noua()$q$],
    array['notifica_nivel_nou', $q$select public.notifica_nivel_nou()$q$]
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

  -- Schimbarea propriilor puncte (ar genera nivel_nou): refuzată sau fără
  -- efect.
  begin
    update public.profiluri set puncte = 5000 where id = auth.uid();
    get diagnostics n = row_count;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: refuzat — utilizator, schimbarea propriilor puncte (0 rânduri)'
               else 'EROARE: permis — utilizator, schimbarea propriilor puncte' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: refuzat — utilizator, schimbarea propriilor puncte (' || sqlerrm || ')|', false);
  end;

  -- Citește coloanele noi doar la propriile notificări.
  begin
    select count(*) into n from public.mesaje
     where id_destinatar <> auth.uid()
       and (stele is not null or puncte is not null or total_puncte is not null
            or nume_autor is not null or nivel is not null or id_problema is not null);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: utilizatorul nu vede notificările altora (nici coloanele noi)'
               else 'EROARE: utilizatorul vede ' || n || ' notificări ale altora' end) || '|', false);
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
    array['citirea notificărilor', $q$select count(*) from public.mesaje$q$],
    array['citirea coloanelor noi', $q$select nume_autor, stele, puncte, total_puncte, nivel, id_problema from public.mesaje$q$],
    array['adăugare de notificare', $q$insert into public.mesaje (id_destinatar, tip, nivel) values (current_setting('test.u1')::uuid, 'nivel_nou', 'Gold')$q$],
    array['modificarea notificărilor', $q$update public.mesaje set puncte = 1$q$],
    array['ștergerea notificărilor', $q$delete from public.mesaje$q$],
    array['notifica_raportare_noua', $q$select public.notifica_raportare_noua()$q$],
    array['notifica_solutie_noua', $q$select public.notifica_solutie_noua()$q$],
    array['notifica_comentariu_nou', $q$select public.notifica_comentariu_nou()$q$],
    array['notifica_evaluare_noua', $q$select public.notifica_evaluare_noua()$q$],
    array['notifica_nivel_nou', $q$select public.notifica_nivel_nou()$q$]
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
--    sau TRIGGER pe mesaje; PUBLIC, anon și authenticated nu au INSERT sau
--    DELETE; UPDATE doar pe citit_la; funcțiile notifica_* nu pot fi
--    executate de anon / authenticated.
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
  -- Și pe coloane (un drept dat doar pe o coloană nu apare în relacl).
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
      || 'OK: niciun neproprietar nu are TRUNCATE / REFERENCES / TRIGGER; nici INSERT / DELETE pentru PUBLIC, anon, authenticated; UPDATE doar pe citit_la|', false);
  end if;

  for r in
    select p.proname,
           has_function_privilege('anon', p.oid, 'execute') as anon,
           has_function_privilege('authenticated', p.oid, 'execute') as auth
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('notifica_raportare_noua', 'notifica_solutie_noua',
                        'notifica_comentariu_nou', 'notifica_evaluare_noua',
                        'notifica_nivel_nou')
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when not r.anon and not r.auth
               then 'OK: ' || r.proname || ' nu poate fi executată de anon / authenticated'
               else 'EROARE: ' || r.proname || ' poate fi executată de '
                    || case when r.anon then 'anon ' else '' end
                    || case when r.auth then 'authenticated' else '' end end) || '|', false);
  end loop;
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
