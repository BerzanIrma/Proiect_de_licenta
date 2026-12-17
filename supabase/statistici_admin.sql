-- Panoul administratorului: cifre agregate, fără persoane identificabile.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ schema.sql,
-- administrare.sql și categorii_administrare.sql (folosește coloanele cod,
-- denumire_ru, activa). traduceri.sql e opțional: fără el, „traduceri” e
-- null. Poate fi rulat de mai multe ori.
--
-- Regula: o singură funcție, statistici_admin(), security definer, cu
-- search_path gol, care verifică public.este_admin() și întoarce DOAR
-- numere (plus zilele graficului și numele categoriilor). Fără nume de
-- persoane, emailuri sau id-uri de utilizatori. EXECUTE doar pentru
-- authenticated; anon și PUBLIC nu o pot apela. Nu se acordă niciun drept
-- pe tabele.

-- 0. Condiția: categorii_administrare.sql a fost rulat.
do $$
begin
  if not exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'categorii'
                   and column_name = 'activa') then
    raise exception 'Rulează întâi categorii_administrare.sql (lipsește categorii.activa).';
  end if;
end $$;

-- 1. Funcția. Rezultatul (jsonb):
--    utilizatori_total, utilizatori_7_zile   — rolul „utilizator”, fără
--                                               administratori;
--    probleme_total                           — toate, în orice stare;
--    probleme_publicate, probleme_rezolvate   — neșterse de autor;
--    probleme_ascunse_eliminate               — ascunse sau eliminate;
--    probleme_sterse_autor                    — șterse de autor;
--    probleme_7_zile                          — publicate în ultimele 7 zile;
--    solutii, comentarii                      — neșterse;
--    evaluari                                 — toate;
--    raportari_nerezolvate                    — stare „in_examinare”;
--    raportari_restante                       — dintre ele, peste 48 h;
--    probleme_pe_zile   — 14 × {zi, numar}, după data publicării, pe zilele
--                         Moldovei (Europe/Chisinau), inclusiv zilele cu 0;
--    probleme_pe_categorii — {id, cod, denumire, denumire_ru, activa, numar}
--                         pentru toate categoriile, descrescător;
--    traduceri          — {caractere_folosite, plafon} sau null;
--    calculat_la        — momentul calculului.
create or replace function public.statistici_admin()
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_azi date := (now() at time zone 'Europe/Chisinau')::date;
  v_traduceri jsonb;
begin
  if not coalesce(public.este_admin(), false) then
    raise exception 'Doar administratorul poate vedea statisticile.';
  end if;

  -- Contorul DeepL există doar după traduceri.sql.
  if to_regclass('public.traduceri_contor') is not null then
    execute 'select jsonb_build_object(''caractere_folosite'', caractere_total, '
            '''plafon'', plafon) from public.traduceri_contor where id = 1'
      into v_traduceri;
  end if;

  return jsonb_build_object(
    'utilizatori_total',
      (select count(*) from public.profiluri where rol = 'utilizator'),
    'utilizatori_7_zile',
      (select count(*) from public.profiluri
        where rol = 'utilizator' and data_inregistrare >= now() - interval '7 days'),
    'probleme_total',
      (select count(*) from public.probleme),
    'probleme_publicate',
      (select count(*) from public.probleme where stare = 'publicata' and stearsa_la is null),
    'probleme_rezolvate',
      (select count(*) from public.probleme where stare = 'rezolvata' and stearsa_la is null),
    'probleme_ascunse_eliminate',
      (select count(*) from public.probleme where stare in ('ascunsa', 'eliminata')),
    'probleme_sterse_autor',
      (select count(*) from public.probleme where stearsa_la is not null),
    'probleme_7_zile',
      (select count(*) from public.probleme where data_publicare >= now() - interval '7 days'),
    'solutii',
      (select count(*) from public.solutii where stearsa_la is null),
    'comentarii',
      (select count(*) from public.comentarii where stearsa_la is null),
    'evaluari',
      (select count(*) from public.evaluari),
    'raportari_nerezolvate',
      (select count(*) from public.raportari where stare = 'in_examinare'),
    'raportari_restante',
      (select count(*) from public.raportari
        where stare = 'in_examinare' and data_raportare < now() - interval '48 hours'),
    'probleme_pe_zile',
      (select jsonb_agg(jsonb_build_object(
                'zi', to_char(z.zi, 'YYYY-MM-DD'),
                'numar', (select count(*) from public.probleme p
                           where p.data_publicare is not null
                             and (p.data_publicare at time zone 'Europe/Chisinau')::date = z.zi))
              order by z.zi)
         from (select (v_azi - k) as zi from generate_series(0, 13) k) z),
    'probleme_pe_categorii',
      (select coalesce(jsonb_agg(jsonb_build_object(
                'id', c.id, 'cod', c.cod, 'denumire', c.denumire,
                'denumire_ru', c.denumire_ru, 'activa', c.activa, 'numar', c.numar)
              order by c.numar desc, c.id), '[]'::jsonb)
         from (select cat.id, cat.cod, cat.denumire, cat.denumire_ru, cat.activa,
                      (select count(*) from public.probleme p where p.id_categorie = cat.id) as numar
                 from public.categorii cat) c),
    'traduceri', v_traduceri,
    'calculat_la', now()
  );
end $$;

-- 2. Drepturi: doar utilizatorii autentificați o pot apela (funcția
--    refuză pe oricine nu e administrator); anon și PUBLIC nu.
revoke execute on function public.statistici_admin() from public, anon;
grant execute on function public.statistici_admin() to authenticated;

-- 3. Control: proprietățile funcției și drepturile.
select p.proname as functie,
       p.prosecdef as security_definer,
       p.proconfig as setari,
       has_function_privilege('anon', p.oid, 'execute') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated_execute
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace and p.proname = 'statistici_admin';
