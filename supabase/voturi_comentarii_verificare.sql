-- Verificare în baza de date pentru voturile la comentarii și notificările
-- lor (voturi_comentarii.sql):
--   A. votul (adăugare / retragere / schimbare) și notificările: like →
--      notificare cu numele celui care a votat, retras → dispare; dislike →
--      nimic; like schimbat în dislike → notificarea dispare; dislike
--      schimbat în like → una singură, nouă; fără vot propriu; ștergerea
--      comentariului șterge tot;
--   B. un utilizator obișnuit și un vizitator (anon) încearcă să ocolească
--      funcțiile: să citească sau să scrie voturi, să afle cine a votat;
--   C. nimeni în afara proprietarului nu are TRUNCATE / REFERENCES /
--      TRIGGER pe voturi_comentarii și pe mesaje.
-- Se rulează SEPARAT, după voturi_comentarii.sql și voturi_comentarii_fix.sql:
-- Supabase → SQL Editor →
-- lipește tot fișierul → Run. Necesită cel puțin TREI conturi cu rolul
-- „utilizator” (în ordinea înregistrării: u1 = „Biani”, autorul problemei;
-- u2 = „Ana”, autoarea comentariului; u3 = „Ion”, care votează).
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea, deci nu se salvează nimic.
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

-- A. Scenariile (rulat ca proprietar; votul se dă ca utilizatorul respectiv,
--    prin request.jwt.claims, exact cum îl apelează aplicația).
do $$
declare
  biani uuid;
  ana uuid;
  ion uuid;
  v_problema bigint;
  v_solutie bigint;
  v_comentariu bigint;
  v_rezultat boolean;
  n integer;
  inainte integer;
  m record;
  r record;
begin
  if current_setting('test.u1') = '' or current_setting('test.u2') = ''
     or current_setting('test.u3') = '' then
    raise exception 'Verificarea are nevoie de cel puțin trei conturi cu rolul „utilizator”.';
  end if;
  biani := current_setting('test.u1')::uuid;
  ana := current_setting('test.u2')::uuid;
  ion := current_setting('test.u3')::uuid;

  insert into public.probleme (titlu, descriere, stare, id_autor, data_publicare)
  values ('Test voturi', 'Problemă de test pentru voturile la comentarii.',
          'publicata', biani, now())
  returning id into v_problema;
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, biani, 'Soluția lui Biani, de test.') returning id into v_solutie;
  insert into public.comentarii (id_solutie, id_autor, text)
  values (v_solutie, ana, 'Comentariul Anei.') returning id into v_comentariu;
  select count(*) into inainte from public.mesaje where id_destinatar = ana;

  -- 1. Ion dă like → Ana primește like_comentariu, cu destinația corectă și
  --    cu numele lui Ion; Ion nu primește nimic.
  perform set_config('request.jwt.claims',
    json_build_object('sub', ion::text, 'role', 'authenticated')::text, true);
  v_rezultat := public.voteaza_comentariu(v_comentariu, true);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  select * into m from public.mesaje
   where id_destinatar = ana and id_comentariu = v_comentariu order by id desc limit 1;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is true and n = 1 and m.tip::text = 'like_comentariu'
                  and m.id_problema = v_problema and m.id_solutie = v_solutie
                  and m.tip_continut = 'comentariu'
                  and m.nume_autor is not distinct from (select nume from public.profiluri where id = ion)
                  and m.citit_la is null and m.id_vot is not null
             then 'OK: like → Ana primește like_comentariu, cu problema, soluția, comentariul și numele lui Ion'
             else 'EROARE: like → ' || n || ' notificări; tip ' || coalesce(m.tip::text, 'null')
                  || ', rezultat ' || coalesce(v_rezultat::text, 'null') end) || '|', false);
  select count(*) into n from public.mesaje where id_destinatar = ion;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: cel care votează nu primește nimic'
             else 'EROARE: cel care votează a primit ' || n || ' notificări' end) || '|', false);

  -- Rezumatul: numerele, fără niciun id de utilizator.
  select * into r from public.rezumat_voturi_comentarii(array[v_comentariu]);
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when r.likes = 1 and r.dislikes = 0 and r.votul_meu is true
             then 'OK: rezumatul arată 1 like și votul meu (Ion), fără cine a votat'
             else 'EROARE: rezumat ' || coalesce(r.likes::text, 'null') || ' / '
                  || coalesce(r.dislikes::text, 'null') || ' / ' || coalesce(r.votul_meu::text, 'null') end) || '|', false);

  -- 2. Ana citește notificarea, apoi Ion retrage like-ul → notificarea
  --    dispare (și cea citită).
  update public.mesaje set citit_la = now() where id_destinatar = ana and id_comentariu = v_comentariu;
  v_rezultat := public.voteaza_comentariu(v_comentariu, true);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is null and n = 0
                  and not exists (select 1 from public.voturi_comentarii where id_comentariu = v_comentariu)
             then 'OK: like retras → votul și notificarea (deși citită) dispar'
             else 'EROARE: like retras → ' || n || ' notificări rămase' end) || '|', false);

  -- 3. Dislike → nicio notificare; dislike retras → tot nimic.
  v_rezultat := public.voteaza_comentariu(v_comentariu, false);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is false and n = 0
             then 'OK: dislike → nicio notificare'
             else 'EROARE: dislike → ' || n || ' notificări (trebuia 0)' end) || '|', false);

  --    Dislike schimbat în like → o singură notificare, like, necitită, cu
  --    numele lui Ion.
  v_rezultat := public.voteaza_comentariu(v_comentariu, true);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  select * into m from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is true and n = 1 and m.tip::text = 'like_comentariu' and m.citit_la is null
                  and m.nume_autor is not distinct from (select nume from public.profiluri where id = ion)
             then 'OK: dislike schimbat în like → o singură notificare de like, necitită, cu nume'
             else 'EROARE: dislike schimbat în like → ' || n || ' notificări; tip ' || coalesce(m.tip::text, 'null') end)
    || '|', false);

  --    Like (citit) schimbat în dislike → notificarea de like dispare și nu
  --    apare alta.
  update public.mesaje set citit_la = now() where id_destinatar = ana and id_comentariu = v_comentariu;
  v_rezultat := public.voteaza_comentariu(v_comentariu, false);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is false and n = 0
             then 'OK: like schimbat în dislike → notificarea de like dispare, fără alta'
             else 'EROARE: like schimbat în dislike → ' || n || ' notificări (trebuia 0)' end) || '|', false);

  --    Dislike retras → nimic; votul dispare.
  v_rezultat := public.voteaza_comentariu(v_comentariu, false);
  select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when v_rezultat is null and n = 0
                  and not exists (select 1 from public.voturi_comentarii where id_comentariu = v_comentariu)
             then 'OK: dislike retras → votul dispare, nicio notificare'
             else 'EROARE: dislike retras → ' || n || ' notificări' end) || '|', false);

  --    Un singur vot pe persoană: după un like schimbat în dislike, Ion are
  --    un singur rând.
  v_rezultat := public.voteaza_comentariu(v_comentariu, true);
  v_rezultat := public.voteaza_comentariu(v_comentariu, false);
  select count(*) into n from public.voturi_comentarii where id_comentariu = v_comentariu;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 1 then 'OK: un singur vot pe persoană și comentariu'
             else 'EROARE: Ion are ' || n || ' voturi la același comentariu' end) || '|', false);
  v_rezultat := public.voteaza_comentariu(v_comentariu, false);  -- retras

  -- 4. Votul propriu: refuzat, fără notificare.
  perform set_config('request.jwt.claims',
    json_build_object('sub', ana::text, 'role', 'authenticated')::text, true);
  begin
    perform public.voteaza_comentariu(v_comentariu, true);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: votul la propriul comentariu a fost permis|', false);
  exception when others then
    select count(*) into n from public.mesaje where id_destinatar = ana and id_comentariu = v_comentariu;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: votul la propriul comentariu e refuzat (' || sqlerrm || ')'
               else 'EROARE: votul propriu a creat notificări' end) || '|', false);
  end;

  -- 5. Fără utilizator conectat: refuzat.
  perform set_config('request.jwt.claims', '', true);
  begin
    perform public.voteaza_comentariu(v_comentariu, true);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: votul fără utilizator conectat a fost permis|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: votul fără utilizator conectat e refuzat (' || sqlerrm || ')|', false);
  end;

  -- 6. Comentariu șters de autor (logic) → votul e refuzat.
  perform set_config('request.jwt.claims',
    json_build_object('sub', ion::text, 'role', 'authenticated')::text, true);
  v_rezultat := public.voteaza_comentariu(v_comentariu, true);
  update public.comentarii set stearsa_la = now() where id = v_comentariu;
  begin
    perform public.voteaza_comentariu(v_comentariu, false);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: votul la un comentariu șters a fost permis|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: votul la un comentariu șters e refuzat (' || sqlerrm || ')|', false);
  end;

  -- 7. Ștergerile definitive (comentariu, soluție, problemă) cu voturi și
  --    notificări create în ACEEAȘI tranzacție: cazul care dădea 23503
  --    (mesaje_id_vot_fkey) înainte de voturi_comentarii_fix.sql.
  --    Verificarea cheilor străine din mesaje e amânată până la commit;
  --    scriptul se anulează la final, deci o forțăm aici cu
  --    „set constraints all immediate”, ca să vedem exact ce ar vedea
  --    commit-ul.

  -- 7a. Comentariul șters definitiv (are like-ul lui Ion din pasul 6) →
  --     voturile și notificarea de like dispar.
  begin
    delete from public.comentarii where id = v_comentariu;
    set constraints all immediate;
    set constraints all deferred;
    select count(*) into n from public.mesaje
     where tip::text = 'like_comentariu' and titlu_problema = 'Test voturi';
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 and not exists (select 1 from public.voturi_comentarii where id_comentariu = v_comentariu)
               then 'OK: comentariul șters definitiv → voturile și notificările lor dispar'
               else 'EROARE: comentariul șters → ' || n || ' notificări de vot rămase' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ștergerea comentariului votat a eșuat (' || sqlerrm || ')|', false);
  end;

  -- 7b. Soluția întreagă ștearsă: Ana comentează soluția lui Biani (Biani
  --     primește comentariu_nou), Ion dă like comentariului (Ana primește
  --     like_comentariu); apoi soluția se șterge definitiv → voturile și
  --     notificarea de like dispar, comentariu_nou rămâne, fără soluție și
  --     comentariu, dar cu problema.
  begin
    insert into public.solutii (id_problema, id_autor, descriere)
    values (v_problema, biani, 'Altă soluție a lui Biani, de test.') returning id into v_solutie;
    insert into public.comentarii (id_solutie, id_autor, text)
    values (v_solutie, ana, 'Comentariul Anei, 7b.') returning id into v_comentariu;
    v_rezultat := public.voteaza_comentariu(v_comentariu, true);
    select count(*) into inainte from public.mesaje
     where id_destinatar = ana and tip::text = 'like_comentariu' and id_comentariu = v_comentariu;
    delete from public.solutii where id = v_solutie;
    set constraints all immediate;
    set constraints all deferred;
    select count(*) into n from public.mesaje
     where id_destinatar = ana and tip::text = 'like_comentariu' and titlu_problema = 'Test voturi';
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when inainte = 1 and n = 0
                    and not exists (select 1 from public.voturi_comentarii where id_comentariu = v_comentariu)
                    and exists (select 1 from public.mesaje
                                where id_destinatar = biani and tip::text = 'comentariu_nou'
                                  and titlu_problema = 'Test voturi' and id_problema = v_problema
                                  and id_solutie is null and id_comentariu is null)
               then 'OK: soluția ștearsă definitiv → voturile și like-ul dispar; comentariu_nou rămâne, cu legăturile golite'
               else 'EROARE: soluția ștearsă → like înainte ' || inainte || ', rămase ' || n end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ștergerea soluției cu un comentariu votat a eșuat (' || sqlerrm || ')|', false);
  end;

  -- 7c. Problema întreagă ștearsă (cu soluție, comentariu și like) →
  --     voturile și notificarea de like dispar; celelalte notificări rămân,
  --     cu id_problema, id_solutie și id_comentariu = null.
  begin
    insert into public.solutii (id_problema, id_autor, descriere)
    values (v_problema, biani, 'A treia soluție a lui Biani, de test.') returning id into v_solutie;
    insert into public.comentarii (id_solutie, id_autor, text)
    values (v_solutie, ana, 'Comentariul Anei, 7c.') returning id into v_comentariu;
    v_rezultat := public.voteaza_comentariu(v_comentariu, true);
    select count(*) into inainte from public.mesaje
     where id_destinatar = ana and tip::text = 'like_comentariu' and id_comentariu = v_comentariu;
    delete from public.probleme where id = v_problema;
    set constraints all immediate;
    set constraints all deferred;
    select count(*) into n from public.mesaje
     where tip::text = 'like_comentariu' and titlu_problema = 'Test voturi';
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when inainte = 1 and n = 0
                    and not exists (select 1 from public.voturi_comentarii where id_comentariu = v_comentariu)
                    and exists (select 1 from public.mesaje
                                where id_destinatar = biani and tip::text = 'comentariu_nou'
                                  and titlu_problema = 'Test voturi'
                                  and id_problema is null and id_solutie is null and id_comentariu is null)
               then 'OK: problema ștearsă definitiv → voturile și like-ul dispar; celelalte notificări rămân, fără legături'
               else 'EROARE: problema ștearsă → like înainte ' || inainte || ', rămase ' || n end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ștergerea problemei cu un comentariu votat a eșuat (' || sqlerrm || ')|', false);
  end;

  -- 8. Regulile pe mesaje: o notificare de vot fără vot și id_vot la alt
  --    tip sunt refuzate.
  begin
    insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema)
    values (ana, 'like_comentariu', 'comentariu', 'fals');
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: o notificare like_comentariu fără vot a fost salvată|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: regula refuză o notificare de vot fără vot (' || sqlerrm || ')|', false);
  end;

  -- Identitatea: tot nicio coloană cu id de utilizator în mesaje, în afară
  -- de destinatar.
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'mesaje'
     and data_type = 'uuid' and column_name <> 'id_destinatar';
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n = 0 then 'OK: mesajele nu păstrează id-ul altui utilizator decât destinatarul'
             else 'EROARE: mesaje are ' || n || ' coloane cu id de utilizator în plus' end) || '|', false);
  perform set_config('request.jwt.claims', '', true);
end $$;

-- Pregătire pentru B: un comentariu al Anei cu like-ul lui Ion (rămân până
-- la anularea de la final).
do $$
declare
  v_problema bigint;
  v_solutie bigint;
  v_comentariu bigint;
begin
  insert into public.probleme (titlu, descriere, stare, id_autor, data_publicare)
  values ('Test voturi B', 'Problemă de test pentru voturile la comentarii.',
          'publicata', current_setting('test.u1')::uuid, now())
  returning id into v_problema;
  insert into public.solutii (id_problema, id_autor, descriere)
  values (v_problema, current_setting('test.u1')::uuid, 'Soluția de test, partea B.')
  returning id into v_solutie;
  insert into public.comentarii (id_solutie, id_autor, text)
  values (v_solutie, current_setting('test.u2')::uuid, 'Comentariul Anei, B.')
  returning id into v_comentariu;
  insert into public.voturi_comentarii (id_comentariu, id_utilizator, "like")
  values (v_comentariu, current_setting('test.u3')::uuid, true);
  perform set_config('test.comentariu', v_comentariu::text, false);
end $$;

-- B1. Utilizator obișnuit: Ana (u2), autoarea comentariului votat de Ion.
select set_config('request.jwt.claims',
  json_build_object('sub', current_setting('test.u2'), 'role', 'authenticated')::text, false);
set role authenticated;

do $$
declare
  pas text[];
  incercari text[] := array[
    array['citirea voturilor (cine a votat)', $q$select count(*) from public.voturi_comentarii$q$],
    array['citirea id_vot din notificare', $q$select id_vot from public.mesaje$q$],
    array['adăugare directă de vot', $q$insert into public.voturi_comentarii (id_comentariu, id_utilizator, "like") values (current_setting('test.comentariu')::bigint, auth.uid(), true)$q$],
    array['schimbarea directă a unui vot', $q$update public.voturi_comentarii set "like" = false$q$],
    array['ștergerea directă a voturilor', $q$delete from public.voturi_comentarii$q$],
    array['adăugare de notificare like_comentariu', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (auth.uid(), 'like_comentariu', 'comentariu', 'fals')$q$],
    array['ștergerea notificării de vot', $q$delete from public.mesaje where id_destinatar = auth.uid()$q$],
    array['schimbarea id_vot', $q$update public.mesaje set id_vot = null where id_destinatar = auth.uid()$q$],
    array['schimbarea numelui din notificarea de like', $q$update public.mesaje set nume_autor = 'Altcineva' where id_destinatar = auth.uid()$q$],
    array['adăugare de notificare dislike_comentariu', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (auth.uid(), 'dislike_comentariu', 'comentariu', 'fals')$q$],
    array['votul la propriul comentariu', $q$select public.voteaza_comentariu(current_setting('test.comentariu')::bigint, true)$q$],
    array['notifica_vot_comentariu', $q$select public.notifica_vot_comentariu()$q$]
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

  -- Ana își vede notificarea și numerele, dar nu și cine a votat.
  begin
    select count(*) into n from public.mesaje
     where id_destinatar = auth.uid() and tip::text = 'like_comentariu'
       and id_comentariu = current_setting('test.comentariu')::bigint
       and nume_autor is not distinct from
           (select nume from public.profiluri where id = current_setting('test.u3')::uuid);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 1 then 'OK: autoarea își vede notificarea like_comentariu, cu numele celui care a dat like'
               else 'EROARE: autoarea are ' || n || ' notificări like_comentariu cu nume (trebuia 1)' end) || '|', false);
    select likes into n from public.rezumat_voturi_comentarii(array[current_setting('test.comentariu')::bigint]);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 1 then 'OK: autoarea vede numărul de like-uri (1), fără cine a votat'
               else 'EROARE: rezumatul arată ' || coalesce(n::text, 'null') || ' like-uri' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: autoarea nu-și poate citi notificarea sau numerele (' || sqlerrm || ')|', false);
  end;
end $$;
reset role;

-- B2. Vizitator (anon): vede numerele, dar nu poate vota și nu vede voturi.
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, false);
set role anon;
do $$
declare
  pas text[];
  incercari text[] := array[
    array['citirea voturilor', $q$select count(*) from public.voturi_comentarii$q$],
    array['votul', $q$select public.voteaza_comentariu(current_setting('test.comentariu')::bigint, true)$q$],
    array['adăugare directă de vot', $q$insert into public.voturi_comentarii (id_comentariu, id_utilizator, "like") values (current_setting('test.comentariu')::bigint, current_setting('test.u1')::uuid, true)$q$],
    array['citirea notificărilor', $q$select count(*) from public.mesaje$q$],
    array['notifica_vot_comentariu', $q$select public.notifica_vot_comentariu()$q$]
  ];
  n integer;
  v boolean;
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
  begin
    select likes, votul_meu into n, v
      from public.rezumat_voturi_comentarii(array[current_setting('test.comentariu')::bigint]);
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 1 and v is null then 'OK: vizitatorul vede numerele, fără vot propriu'
               else 'EROARE: vizitatorul vede ' || coalesce(n::text, 'null') || ' like-uri' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: vizitatorul nu vede numerele (' || sqlerrm || ')|', false);
  end;
end $$;
reset role;

-- C. Drepturi: nimeni în afara proprietarului nu are TRUNCATE, REFERENCES
--    sau TRIGGER pe voturi_comentarii și pe mesaje; pe voturi_comentarii
--    PUBLIC / anon / authenticated nu au niciun drept; id_vot nu e dat spre
--    citire; funcțiile au drepturile corecte.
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
    where c.oid in ('public.voturi_comentarii'::regclass, 'public.mesaje'::regclass)
      and d.grantee <> c.relowner
      and (d.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER')
           or (c.relname = 'voturi_comentarii'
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
    where c.oid in ('public.voturi_comentarii'::regclass, 'public.mesaje'::regclass)
      and a.attacl is not null
      and d.grantee <> c.relowner
      and (c.relname = 'voturi_comentarii'
           or a.attname = 'id_vot'
           or d.privilege_type in ('REFERENCES', 'INSERT')
           or (d.privilege_type = 'UPDATE' and a.attname <> 'citit_la'))
  loop
    gasite := gasite + 1;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe ' || r.relname || '.' || r.attname || '|', false);
  end loop;
  -- Cheile străine din mesaje (id_vot, id_comentariu, id_solutie,
  -- id_problema) trebuie să fie amânate până la commit
  -- (voturi_comentarii_fix.sql).
  for r in
    select c.conname, a.attname, c.condeferrable, c.condeferred
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey)
    where c.conrelid = 'public.mesaje'::regclass
      and c.contype = 'f'
      and a.attname in ('id_vot', 'id_comentariu', 'id_solutie', 'id_problema')
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when r.condeferrable and r.condeferred
               then 'OK: cheia străină mesaje.' || r.attname || ' e verificată la commit (deferred)'
               else 'EROARE: cheia străină mesaje.' || r.attname || ' nu e deferrable initially deferred '
                    || '(rulează voturi_comentarii_fix.sql)' end) || '|', false);
  end loop;

  if gasite = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: fără TRUNCATE / REFERENCES / TRIGGER pentru neproprietari; niciun drept pe voturi_comentarii; id_vot nu se poate citi|', false);
  end if;

  for r in
    select p.proname, p.prosecdef,
           has_function_privilege('anon', p.oid, 'execute') as anon,
           has_function_privilege('authenticated', p.oid, 'execute') as auth
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in ('voteaza_comentariu', 'rezumat_voturi_comentarii', 'notifica_vot_comentariu')
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case
            when not r.prosecdef
              then 'EROARE: ' || r.proname || ' nu e security definer'
            when r.proname = 'voteaza_comentariu' and r.auth and not r.anon
              then 'OK: voteaza_comentariu — doar authenticated'
            when r.proname = 'rezumat_voturi_comentarii' and r.auth and r.anon
              then 'OK: rezumat_voturi_comentarii — anon și authenticated (doar numere)'
            when r.proname = 'notifica_vot_comentariu' and not r.auth and not r.anon
              then 'OK: notifica_vot_comentariu nu poate fi executată de anon / authenticated'
            else 'EROARE: ' || r.proname || ': anon ' || r.anon || ', authenticated ' || r.auth
          end) || '|', false);
  end loop;
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
