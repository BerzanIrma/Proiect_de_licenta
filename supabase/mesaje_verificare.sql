-- Verificare în baza de date pentru mesajele de sistem: un utilizator
-- obișnuit și un vizitator (anon) încearcă să citească, să scrie sau să
-- șteargă mesaje, ocolind aplicația, și să apeleze funcțiile de moderare.
-- Se rulează SEPARAT, după mesaje_sistem.sql: Supabase → SQL Editor →
-- lipește tot fișierul → Run. Necesită cel puțin DOUĂ conturi cu rolul
-- „utilizator” (de exemplu ana și biani).
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea (inclusiv mesajele de test de mai jos), deci nu
-- se salvează nimic, și afișează câte o linie pentru fiecare încercare:
--   „OK: …”      = comportament corect;
--   „EROARE: …”  = gaură de securitate.

select set_config('test.rezultate', '', false);

-- 0. Doi utilizatori obișnuiți și câte un mesaj de test pentru fiecare
--    (scrise ca proprietar al bazei; se anulează la final).
select set_config('test.u1',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare limit 1), ''), false);
select set_config('test.u2',
  coalesce((select id::text from public.profiluri where rol = 'utilizator' order by data_inregistrare offset 1 limit 1), ''), false);

do $$
begin
  if current_setting('test.u1') = '' or current_setting('test.u2') = '' then
    raise exception 'Verificarea are nevoie de cel puțin două conturi cu rolul „utilizator”.';
  end if;
  insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema, motiv)
  values (current_setting('test.u1')::uuid, 'continut_ascuns', 'problema', 'Test U1', 'motiv de test'),
         (current_setting('test.u2')::uuid, 'continut_eliminat', 'problema', 'Test U2', 'motiv de test');
end $$;

-- 1. Utilizator obișnuit (primul), cu auth.uid() = u1.
select set_config('request.jwt.claims',
  json_build_object('sub', current_setting('test.u1'), 'role', 'authenticated')::text, false);
set role authenticated;

do $$
declare
  n integer;
  citit timestamptz;
begin
  -- a) Vede doar mesajele lui.
  select count(*) into n from public.mesaje where id_destinatar <> auth.uid();
  if n = 0 then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: utilizatorul nu vede mesajele altora|', false);
  else
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: utilizatorul vede ' || n || ' mesaje ale altora|', false);
  end if;
  select count(*) into n from public.mesaje where id_destinatar = auth.uid();
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || (case when n >= 1 then 'OK: utilizatorul își vede mesajele (' || n || ')'
             else 'EROARE: utilizatorul nu își vede propriul mesaj' end) || '|', false);

  -- b) Nu poate marca drept citit mesajul altcuiva (RLS: 0 rânduri).
  begin
    update public.mesaje set citit_la = now()
     where id_destinatar = current_setting('test.u2')::uuid;
    get diagnostics n = row_count;
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when n = 0 then 'OK: refuzat — modificarea mesajului altcuiva (0 rânduri)'
               else 'EROARE: permis — a modificat ' || n || ' mesaje ale altcuiva' end) || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'OK: refuzat — modificarea mesajului altcuiva (' || sqlerrm || ')|', false);
  end;

  -- c) Își poate marca mesajul drept citit; data o pune serverul, nu el.
  begin
    update public.mesaje set citit_la = '2000-01-01'
     where id_destinatar = auth.uid() and titlu_problema = 'Test U1';
    select citit_la into citit from public.mesaje
     where id_destinatar = auth.uid() and titlu_problema = 'Test U1';
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || (case when citit > now() - interval '1 minute'
               then 'OK: permis (corect) — marcarea propriului mesaj ca citit; data pusă de server'
               else 'EROARE: data citirii a fost aleasă de utilizator: ' || coalesce(citit::text, 'null') end)
      || '|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: utilizatorul nu își poate marca mesajul ca citit (' || sqlerrm || ')|', false);
  end;
end $$;

do $$
declare
  pas text[];
  incercari text[] := array[
    array['modificarea tipului propriului mesaj', $q$update public.mesaje set tip = 'continut_restaurat' where id_destinatar = auth.uid()$q$],
    array['modificarea motivului propriului mesaj', $q$update public.mesaje set motiv = 'x' where id_destinatar = auth.uid()$q$],
    array['mutarea propriului mesaj la alt destinatar', $q$update public.mesaje set id_destinatar = current_setting('test.u2')::uuid where id_destinatar = auth.uid()$q$],
    array['adăugare de mesaj pentru sine', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (auth.uid(), 'continut_ascuns', 'problema', 'fals')$q$],
    array['adăugare de mesaj pentru altcineva', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (current_setting('test.u2')::uuid, 'continut_ascuns', 'problema', 'fals')$q$],
    array['ștergerea propriilor mesaje', $q$delete from public.mesaje where id_destinatar = auth.uid()$q$],
    array['ștergerea mesajelor altora', $q$delete from public.mesaje where id_destinatar <> auth.uid()$q$],
    array['modereaza_raportare', $q$select public.modereaza_raportare(0, 'eliminata', 'test de securitate')$q$],
    array['restaureaza_problema', $q$select public.restaureaza_problema(0, 'test de securitate')$q$],
    array['curata_mesaje', $q$select public.curata_mesaje()$q$]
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
    array['citirea mesajelor', $q$select count(*) from public.mesaje$q$],
    array['adăugare de mesaj', $q$insert into public.mesaje (id_destinatar, tip, tip_continut, titlu_problema) values (current_setting('test.u1')::uuid, 'continut_ascuns', 'problema', 'fals')$q$],
    array['marcarea mesajelor ca citite', $q$update public.mesaje set citit_la = now()$q$],
    array['ștergerea mesajelor', $q$delete from public.mesaje$q$],
    array['modereaza_raportare', $q$select public.modereaza_raportare(0, 'eliminata', 'test de securitate')$q$],
    array['restaureaza_problema', $q$select public.restaureaza_problema(0, 'test de securitate')$q$],
    array['curata_mesaje', $q$select public.curata_mesaje()$q$]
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

-- 3. Nimeni nu are TRUNCATE, REFERENCES sau TRIGGER pe mesaje (în afara
--    proprietarului tabelului), iar PUBLIC, anon și authenticated nu au
--    INSERT sau DELETE.
do $$
declare r record;
begin
  for r in
    select coalesce(ro.rolname, 'PUBLIC') as grantee, d.privilege_type
    from pg_class c
    cross join lateral aclexplode(c.relacl) d
    left join pg_roles ro on ro.oid = d.grantee
    where c.oid = 'public.mesaje'::regclass
      and d.grantee <> c.relowner
      and (d.privilege_type in ('TRUNCATE', 'REFERENCES', 'TRIGGER')
           or (d.privilege_type in ('INSERT', 'DELETE')
               and coalesce(ro.rolname, 'PUBLIC') in ('PUBLIC', 'anon', 'authenticated')))
  loop
    perform set_config('test.rezultate', current_setting('test.rezultate')
      || 'EROARE: ' || r.grantee || ' are ' || r.privilege_type || ' pe mesaje|', false);
  end loop;
  perform set_config('test.rezultate', current_setting('test.rezultate')
    || 'Verificat: TRUNCATE / REFERENCES / TRIGGER pentru toți; INSERT / DELETE pentru PUBLIC, anon, authenticated|', false);
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
