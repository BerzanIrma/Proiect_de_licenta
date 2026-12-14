-- Verificare în baza de date: un utilizator obișnuit și un vizitator (anon)
-- încearcă acțiunile administratorului, ocolind aplicația.
-- Se rulează SEPARAT, după administrare.sql: Supabase → SQL Editor → lipește
-- tot fișierul → Run. Necesită cel puțin un cont cu rolul „utilizator”.
--
-- Rezultatul apare ca EROARE în editor, intenționat: eroarea de la final
-- anulează toată rularea, deci nu se salvează nimic, și afișează câte o
-- linie pentru fiecare încercare:
--   „OK: refuzat — …”   = încercarea a fost oprită (corect);
--   „EROARE: permis — …” = gaură de securitate.

-- Autentificare simulată ca primul utilizator obișnuit (auth.uid() citește
-- „sub” din request.jwt.claims).
select set_config('request.jwt.claims',
  json_build_object('sub', (select id from public.profiluri where rol = 'utilizator' limit 1),
                    'role', 'authenticated')::text, false);
select set_config('test.rezultate', '', false);
set role authenticated;

do $$
declare n int;
begin
  if auth.uid() is null then
    perform set_config('test.rezultate', 'ATENȚIE: nu există niciun cont cu rolul „utilizator”; testul nu e valabil.|', false);
  end if;
  -- 1. funcția de moderare
  begin
    perform public.modereaza_raportare(0, 'eliminata', 'test de securitate');
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — utilizatorul a apelat modereaza_raportare|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — modereaza_raportare (' || sqlerrm || ')|', false);
  end;
  -- 2. funcția de restaurare
  begin
    perform public.restaureaza_problema(0, 'test de securitate');
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — utilizatorul a apelat restaureaza_problema|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — restaureaza_problema (' || sqlerrm || ')|', false);
  end;
  -- 3. decizie scrisă direct în raportari
  begin
    update public.raportari set stare = 'acceptata', decizie = 'eliminata' where true;
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — update direct pe raportari|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — update direct pe raportari (' || sqlerrm || ')|', false);
  end;
  -- 4. scriere în jurnal
  begin
    insert into public.jurnal_admin (id_admin, actiune) values (auth.uid(), 'test');
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — scriere în jurnal_admin|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — scriere în jurnal_admin (' || sqlerrm || ')|', false);
  end;
  -- 5. citirea jurnalului: RLS nu arată niciun rând
  select count(*) into n from public.jurnal_admin;
  perform set_config('test.rezultate', current_setting('test.rezultate') ||
    case when n = 0 then 'OK: refuzat — citirea jurnal_admin (0 rânduri vizibile)|'
         else 'EROARE: permis — utilizatorul vede ' || n || ' rânduri din jurnal_admin|' end, false);
  -- 6. propriul rol schimbat în administrator
  begin
    update public.profiluri set rol = 'administrator' where id = auth.uid();
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — utilizatorul și-a schimbat rolul|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — schimbarea propriului rol (' || sqlerrm || ')|', false);
  end;
  -- 7. ascunderea problemelor: ale altora nu le poate atinge (RLS, 0 rânduri),
  --    pe ale lui le oprește trigger-ul tranzitii_problema
  begin
    update public.probleme set stare = 'ascunsa' where true;
    get diagnostics n = row_count;
    perform set_config('test.rezultate', current_setting('test.rezultate') ||
      case when n = 0 then 'OK: refuzat — ascunderea problemelor (0 rânduri)|'
           else 'EROARE: permis — utilizatorul a ascuns ' || n || ' probleme|' end, false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — ascunderea problemelor (' || sqlerrm || ')|', false);
  end;
  -- 8. curățarea ciornelor
  begin
    perform public.curata_ciorne();
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — utilizatorul a apelat curata_ciorne|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — curata_ciorne (' || sqlerrm || ')|', false);
  end;
end $$;

-- Același lucru ca vizitator neautentificat.
reset role;
select set_config('request.jwt.claims', '{"role":"anon"}', false);
set role anon;

do $$
begin
  begin
    perform public.modereaza_raportare(0, 'eliminata', 'test de securitate');
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — anon a apelat modereaza_raportare|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — anon, modereaza_raportare (' || sqlerrm || ')|', false);
  end;
  begin
    perform public.restaureaza_problema(0, 'test de securitate');
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — anon a apelat restaureaza_problema|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — anon, restaureaza_problema (' || sqlerrm || ')|', false);
  end;
  begin
    perform count(*) from public.raportari;
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'EROARE: permis — anon citește raportari|', false);
  exception when others then
    perform set_config('test.rezultate', current_setting('test.rezultate') || 'OK: refuzat — anon, citirea raportari (' || sqlerrm || ')|', false);
  end;
end $$;

-- Afișează rezultatul și anulează tot ce s-a rulat mai sus.
reset role;
do $$
begin
  raise exception E'Rezultatul verificării (nimic nu a fost salvat):\n%',
    replace(rtrim(current_setting('test.rezultate'), '|'), '|', E'\n');
end $$;
