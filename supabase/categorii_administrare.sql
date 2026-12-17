-- Pasul 11c: administratorul gestionează categoriile (nume în română și
-- rusă, ascundere / reactivare) și cuvintele-cheie pentru sugestia automată.
-- Se rulează manual în Supabase → SQL Editor, după schema.sql,
-- probleme_acces.sql și administrare.sql. Poate fi rulat de mai multe ori.
--
-- Reguli:
-- - categoriile NU se șterg; o categorie ascunsă nu mai poate fi aleasă la
--   o problemă nouă (sau mutată), dar problemele vechi o păstrează;
-- - utilizatorii și vizitatorii citesc categoriile active și pe cele ale
--   problemelor pe care le pot vedea deja; administratorul le vede pe toate;
-- - cuvintele-cheie le poate citi oricine (sugestia are nevoie de ele);
-- - scrierea (categorii și cuvinte) merge DOAR prin funcțiile de mai jos
--   (security definer, search_path gol, public.este_admin()); fiecare
--   modificare se scrie în jurnal_admin;
-- - anon și authenticated nu au INSERT / UPDATE / DELETE / TRUNCATE /
--   REFERENCES / TRIGGER pe categorii și categorie_cuvinte.

-- 1. Coloanele noi ale categoriilor.
--    - cod: id-ul stabil al aplicației pentru cele 6 categorii inițiale (de
--      el depind iconița și lista de rezervă a sugestiei); rămâne și după
--      o redenumire; categoriile noi nu au cod;
--    - denumire_ru: numele în rusă (denumire rămâne numele în română);
--    - activa: false = ascunsă.
alter table public.categorii
  add column if not exists cod text unique,
  add column if not exists denumire_ru text,
  add column if not exists activa boolean not null default true;

update public.categorii c
   set cod = v.cod
  from (values
    ('Electrocasnice', 'electrocasnice'),
    ('Instalații sanitare', 'instalatii_sanitare'),
    ('Electricitate', 'electricitate'),
    ('Încălzire și climatizare', 'incalzire_climatizare'),
    ('Reparații și întreținere', 'reparatii_intretinere'),
    ('Curățenie și igienă', 'curatenie_igiena')
  ) as v(denumire, cod)
 where c.denumire = v.denumire and c.cod is null
   and not exists (select 1 from public.categorii x where x.cod = v.cod);

update public.categorii c
   set denumire_ru = v.ru
  from (values
    ('electrocasnice', 'Бытовая техника'),
    ('instalatii_sanitare', 'Сантехника'),
    ('electricitate', 'Электрика'),
    ('incalzire_climatizare', 'Отопление и кондиционирование'),
    ('reparatii_intretinere', 'Ремонт и обслуживание'),
    ('curatenie_igiena', 'Уборка и гигиена')
  ) as v(cod, ru)
 where c.cod = v.cod and c.denumire_ru is null;

--    Același nume (fără să conteze literele mari) o singură dată pe limbă.
create unique index if not exists categorii_denumire_unica
  on public.categorii (lower(denumire));
create unique index if not exists categorii_denumire_ru_unica
  on public.categorii (lower(denumire_ru)) where denumire_ru is not null;

-- 2. Cuvintele-cheie: tabelul existent categorie_cuvinte primește limba
--    (ro / ru). Prima rulare (când coloana limba nu există încă) înlocuiește
--    cuvintele celor 6 categorii inițiale cu lista folosită până acum de
--    aplicație (română) și cu o listă de pornire în rusă. O nouă rulare NU
--    mai atinge cuvintele (administratorul le poate schimba între timp).
--    Cuvintele se scriu cu litere mici; aplicația ignoră diacriticele și
--    potrivește începutul cuvântului (vezi sugestie_categorie.dart).
do $$
declare
  v_constr text;
begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'categorie_cuvinte'
               and column_name = 'limba') then
    return;
  end if;

  alter table public.categorie_cuvinte
    add column limba text not null default 'ro' check (limba in ('ro', 'ru'));

  -- Unicitatea veche (categorie, cuvânt) devine (categorie, limbă, cuvânt).
  for v_constr in
    select c.conname from pg_constraint c
     where c.conrelid = 'public.categorie_cuvinte'::regclass and c.contype = 'u'
  loop
    execute format('alter table public.categorie_cuvinte drop constraint %I', v_constr);
  end loop;
  alter table public.categorie_cuvinte
    add constraint categorie_cuvinte_unic unique (categorie_id, limba, cuvant);

  delete from public.categorie_cuvinte k
   using public.categorii c
   where k.categorie_id = c.id and c.cod is not null;

  insert into public.categorie_cuvinte (categorie_id, limba, cuvant)
  select c.id, 'ro', w
    from (values
      ('electrocasnice', array[
        'masina de spalat', 'spalator', 'frigider', 'congelator', 'cuptor', 'microunde',
        'aragaz', 'plita', 'aspirator', 'uscator', 'fier de calcat', 'hota', 'centrifug',
        'stoarce', 'tambur', 'televizor', 'mixer', 'blender', 'fierbator', 'cafetier',
        'espressor', 'electrocasnic'
      ]::text[]),
      ('instalatii_sanitare', array[
        'chiuvet', 'robinet', 'sifon', 'scurge', 'scurgere', 'teava', 'tevi', 'tevil', 'picur',
        'toalet', 'rezervor', 'cada', 'cazi', 'dus', 'dusul', 'cabina de dus', 'canalizar',
        'infund', 'apa', 'apei', 'garnitur', 'inunda', 'hidrofor', 'wc', 'lavoar',
        'baterie de apa'
      ]::text[]),
      ('electricitate', array[
        'priza', 'prize', 'intrerupator', 'siguranta', 'sigurante', 'tablou electric',
        'scantei', 'scurtcircuit', 'bec', 'becul', 'becuri', 'lustra', 'curent', 'cablu',
        'cabluri', 'firele', 'firul', 'electric', 'impamantare', 'lumina', 'luminile',
        'contor'
      ]::text[]),
      ('incalzire_climatizare', array[
        'calorifer', 'radiator', 'centrala', 'aer conditionat', 'climatiz', 'incalz',
        'termostat', 'boiler', 'caldura', 'pompa de caldura', 'ventilat', 'soba', 'sobei',
        'semineu', 'horn', 'gaz', 'gazul', 'termic', 'racire'
      ]::text[]),
      ('reparatii_intretinere', array[
        'usa', 'usi', 'usii', 'usile', 'geam', 'fereastr', 'perete', 'pereti', 'parchet',
        'gresie', 'faianta', 'balama', 'yala', 'broasca', 'clanta', 'tavan', 'tencuial',
        'fisur', 'crapat', 'zugrav', 'vopsea', 'mobila', 'sertar', 'dulap', 'acoperis',
        'jgheab', 'scartai', 'podea', 'repara'
      ]::text[]),
      ('curatenie_igiena', array[
        'mucegai', 'igrasie', 'miros', 'mirose', 'pata', 'pete', 'gandac', 'soareci',
        'soarece', 'furnic', 'molii', 'insecte', 'plosnit', 'curat', 'dezinfect', 'calcar',
        'murdar', 'praf', 'igien'
      ]::text[])
    ) as l(cod, cuvinte)
    join public.categorii c on c.cod = l.cod
    cross join lateral unnest(l.cuvinte) as w
  on conflict do nothing;

  insert into public.categorie_cuvinte (categorie_id, limba, cuvant)
  select c.id, 'ru', w
    from (values
      ('electrocasnice', array[
        'холодильник', 'морозильник', 'стиральн', 'посудомоечн', 'духовк', 'микроволновк',
        'электроплит', 'варочн', 'пылесос', 'сушилк', 'утюг', 'утюга', 'вытяжк', 'телевизор',
        'блендер', 'миксер', 'чайник', 'кофеварк', 'кофемашин', 'отжим', 'барабан', 'стирк',
        'бытовая техника'
      ]::text[]),
      ('instalatii_sanitare', array[
        'кран', 'крана', 'смесител', 'раковин', 'мойк', 'сифон', 'слив', 'засор', 'труба',
        'протечк', 'течь', 'капает', 'унитаз', 'бачок', 'бачк', 'ванна', 'душ', 'душев',
        'канализац', 'прокладк', 'водопровод', 'вода', 'воды', 'затоп', 'сантехник', 'потоп'
      ]::text[]),
      ('electricitate', array[
        'розетк', 'выключател', 'щиток', 'щитк', 'искр', 'искрит', 'замыкан',
        'короткое замыкание', 'лампочк', 'люстр', 'свет', 'света', 'провод', 'кабел',
        'электрич', 'электрик', 'заземлен', 'счетчик', 'напряжен', 'ток', 'пробки'
      ]::text[]),
      ('incalzire_climatizare', array[
        'батарея', 'радиатор', 'котел', 'котла', 'отоплен', 'кондиционер', 'термостат',
        'бойлер', 'водонагревател', 'тепло', 'холодно', 'обогрев', 'вентиляц', 'вентилятор',
        'печь', 'печк', 'камин', 'дымоход', 'газ', 'газа', 'газов', 'теплый пол'
      ]::text[]),
      ('reparatii_intretinere', array[
        'дверь', 'окно', 'окна', 'стекл', 'стена', 'пол', 'паркет', 'ламинат', 'плитк',
        'кафел', 'петля', 'замок', 'замка', 'ручка', 'потолок', 'потолк', 'штукатурк',
        'трещин', 'покрас', 'краск', 'мебел', 'шкаф', 'ящик', 'крыша', 'водосток', 'скрип',
        'ремонт', 'обои'
      ]::text[]),
      ('curatenie_igiena', array[
        'плесен', 'грибок', 'сырост', 'запах', 'вонь', 'пятно', 'таракан', 'мыши', 'мышь',
        'крыса', 'муравь', 'моль', 'клоп', 'насеком', 'уборк', 'чистк', 'дезинфекц', 'накип',
        'грязь', 'грязн', 'пыль'
      ]::text[])
    ) as l(cod, cuvinte)
    join public.categorii c on c.cod = l.cod
    cross join lateral unnest(l.cuvinte) as w
  on conflict do nothing;
end $$;

create index if not exists categorie_cuvinte_categorie
  on public.categorie_cuvinte (categorie_id);

-- 3. Citirea.
--    Categoriile: active pentru toată lumea; o categorie ascunsă se vede
--    doar prin problemele pe care utilizatorul le poate vedea deja (RLS-ul
--    tabelului probleme se aplică și aici); administratorul le vede pe
--    toate.
drop policy if exists citire_categorii on public.categorii;
create policy citire_categorii on public.categorii for select
  using (
    activa
    or public.este_admin()
    or exists (select 1 from public.probleme p where p.id_categorie = categorii.id)
  );
--    Cuvintele: oricine (politica citire_cuvinte din schema.sql, using true).
drop policy if exists citire_cuvinte on public.categorie_cuvinte;
create policy citire_cuvinte on public.categorie_cuvinte for select using (true);

-- 4. Scrierea directă: niciuna. Administratorul scrie doar prin funcții.
drop policy if exists admin_categorii on public.categorii;
drop policy if exists admin_cuvinte on public.categorie_cuvinte;
revoke all on public.categorii from public, anon, authenticated;
revoke all on public.categorie_cuvinte from public, anon, authenticated;
grant select on public.categorii to anon, authenticated;
grant select on public.categorie_cuvinte to anon, authenticated;
revoke truncate, references, trigger on public.categorii from service_role;
revoke truncate, references, trigger on public.categorie_cuvinte from service_role;
revoke all on sequence public.categorii_id_seq from public, anon, authenticated;
revoke all on sequence public.categorie_cuvinte_id_seq from public, anon, authenticated;

-- 5. Validări comune (apelate doar din funcțiile de mai jos).
--    Numele: curățat la margini, 2–60 de caractere.
create or replace function public.categorie_nume_curat(p_nume text, p_limba text)
returns text
language plpgsql immutable set search_path = '' as $$
declare
  v text := btrim(coalesce(p_nume, ''));
begin
  if char_length(v) < 2 then
    raise exception 'Numele categoriei (%) trebuie să aibă cel puțin 2 caractere.', p_limba;
  end if;
  if char_length(v) > 60 then
    raise exception 'Numele categoriei (%) poate avea cel mult 60 de caractere.', p_limba;
  end if;
  return v;
end $$;

--    Cuvintele: tăiate la margini, cu litere mici, 2–30 de caractere
--    (litere latine sau chirilice, cifre, spații, cratimă), fără dubluri,
--    cel mult 50. Cuvintele goale (ex. o virgulă în plus) se ignoră.
create or replace function public.categorie_cuvinte_curate(p_cuvinte text[], p_limba text)
returns text[]
language plpgsql stable set search_path = '' as $$
declare
  v_brut text;
  v text;
  v_rezultat text[] := '{}';
begin
  foreach v_brut in array coalesce(p_cuvinte, '{}') loop
    v := lower(btrim(coalesce(v_brut, '')));
    continue when v = '';
    if char_length(v) < 2 or char_length(v) > 30 then
      raise exception 'Cuvântul „%” (%) trebuie să aibă 2–30 de caractere.', v, p_limba;
    end if;
    if v !~ '^[a-z0-9ăâîșşțţа-яё]([a-z0-9ăâîșşțţа-яё -]*[a-z0-9ăâîșşțţа-яё])?$' then
      raise exception 'Cuvântul „%” (%) poate conține doar litere, cifre, spații și cratimă.', v, p_limba;
    end if;
    if not v = any (v_rezultat) then
      v_rezultat := v_rezultat || v;
    end if;
  end loop;
  if cardinality(v_rezultat) > 50 then
    raise exception 'Cel mult 50 de cuvinte-cheie pe limbă (%: %).', p_limba, cardinality(v_rezultat);
  end if;
  return v_rezultat;
end $$;

--    Înlocuiește cuvintele unei limbi (null = neschimbate) și întoarce un
--    rezumat pentru jurnal, sau null dacă nu s-a schimbat nimic.
create or replace function public.categorie_inlocuieste_cuvinte(
  p_categorie integer, p_limba text, p_cuvinte text[]
) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v_noi text[];
  v_vechi text[];
begin
  if p_cuvinte is null then
    return null;
  end if;
  v_noi := public.categorie_cuvinte_curate(p_cuvinte, p_limba);
  select coalesce(array_agg(k.cuvant order by k.cuvant), '{}') into v_vechi
    from public.categorie_cuvinte k
   where k.categorie_id = p_categorie and k.limba = p_limba;
  if (select coalesce(array_agg(x order by x), '{}') from unnest(v_noi) x) = v_vechi then
    return null;
  end if;
  delete from public.categorie_cuvinte where categorie_id = p_categorie and limba = p_limba;
  insert into public.categorie_cuvinte (categorie_id, limba, cuvant)
  select p_categorie, p_limba, x from unnest(v_noi) x;
  return format('%s: %s → %s cuvinte', upper(p_limba), cardinality(v_vechi), cardinality(v_noi));
end $$;

-- 6. Funcțiile administratorului.
--    a) Categorie nouă (activă), cu numele RO și RU și, opțional, cuvintele.
--       Întoarce id-ul.
create or replace function public.adauga_categorie(
  p_ro text,
  p_ru text,
  p_cuvinte_ro text[] default null,
  p_cuvinte_ru text[] default null
) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v_ro text;
  v_ru text;
  v_id integer;
  v_ro_cuv text;
  v_ru_cuv text;
begin
  if not public.este_admin() then
    raise exception 'Doar administratorul poate gestiona categoriile.';
  end if;
  v_ro := public.categorie_nume_curat(p_ro, 'RO');
  v_ru := public.categorie_nume_curat(p_ru, 'RU');
  if exists (select 1 from public.categorii where lower(denumire) = lower(v_ro)) then
    raise exception 'Există deja o categorie cu numele „%”.', v_ro;
  end if;
  if exists (select 1 from public.categorii where lower(denumire_ru) = lower(v_ru)) then
    raise exception 'Există deja o categorie cu numele „%”.', v_ru;
  end if;

  insert into public.categorii (denumire, denumire_ru, activa)
  values (v_ro, v_ru, true)
  returning id into v_id;
  v_ro_cuv := public.categorie_inlocuieste_cuvinte(v_id, 'ro', p_cuvinte_ro);
  v_ru_cuv := public.categorie_inlocuieste_cuvinte(v_id, 'ru', p_cuvinte_ru);

  insert into public.jurnal_admin (id_admin, actiune, detalii)
  values (auth.uid(), 'categorie: adaugata',
          concat_ws('; ', format('#%s „%s” / „%s”', v_id, v_ro, v_ru), v_ro_cuv, v_ru_cuv));
  return v_id;
end $$;

--    b) Redenumire (RO și RU) și, opțional, cuvintele (null = neschimbate).
--       Fiecare schimbare reală (nume, cuvinte) intră în jurnal.
create or replace function public.redenumeste_categorie(
  p_categorie integer,
  p_ro text,
  p_ru text,
  p_cuvinte_ro text[] default null,
  p_cuvinte_ru text[] default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_ro text;
  v_ru text;
  c record;
  v_ro_cuv text;
  v_ru_cuv text;
begin
  if not public.este_admin() then
    raise exception 'Doar administratorul poate gestiona categoriile.';
  end if;
  select * into c from public.categorii where id = p_categorie for update;
  if not found then
    raise exception 'Categoria nu există.';
  end if;
  v_ro := public.categorie_nume_curat(p_ro, 'RO');
  v_ru := public.categorie_nume_curat(p_ru, 'RU');
  if exists (select 1 from public.categorii
             where lower(denumire) = lower(v_ro) and id <> p_categorie) then
    raise exception 'Există deja o categorie cu numele „%”.', v_ro;
  end if;
  if exists (select 1 from public.categorii
             where lower(denumire_ru) = lower(v_ru) and id <> p_categorie) then
    raise exception 'Există deja o categorie cu numele „%”.', v_ru;
  end if;

  if v_ro is distinct from c.denumire or v_ru is distinct from c.denumire_ru then
    update public.categorii set denumire = v_ro, denumire_ru = v_ru where id = p_categorie;
    insert into public.jurnal_admin (id_admin, actiune, detalii)
    values (auth.uid(), 'categorie: redenumita',
            format('#%s „%s” / „%s” → „%s” / „%s”', p_categorie,
                   c.denumire, coalesce(c.denumire_ru, '–'), v_ro, v_ru));
  end if;

  v_ro_cuv := public.categorie_inlocuieste_cuvinte(p_categorie, 'ro', p_cuvinte_ro);
  v_ru_cuv := public.categorie_inlocuieste_cuvinte(p_categorie, 'ru', p_cuvinte_ru);
  if v_ro_cuv is not null or v_ru_cuv is not null then
    insert into public.jurnal_admin (id_admin, actiune, detalii)
    values (auth.uid(), 'categorie: cuvinte',
            concat_ws('; ', format('#%s „%s”', p_categorie, v_ro), v_ro_cuv, v_ru_cuv));
  end if;
end $$;

--    c) Doar cuvintele (null = limba neschimbată).
create or replace function public.seteaza_cuvinte_categorie(
  p_categorie integer,
  p_cuvinte_ro text[],
  p_cuvinte_ru text[]
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_nume text;
  v_ro_cuv text;
  v_ru_cuv text;
begin
  if not public.este_admin() then
    raise exception 'Doar administratorul poate gestiona categoriile.';
  end if;
  select denumire into v_nume from public.categorii where id = p_categorie for update;
  if not found then
    raise exception 'Categoria nu există.';
  end if;
  v_ro_cuv := public.categorie_inlocuieste_cuvinte(p_categorie, 'ro', p_cuvinte_ro);
  v_ru_cuv := public.categorie_inlocuieste_cuvinte(p_categorie, 'ru', p_cuvinte_ru);
  if v_ro_cuv is not null or v_ru_cuv is not null then
    insert into public.jurnal_admin (id_admin, actiune, detalii)
    values (auth.uid(), 'categorie: cuvinte',
            concat_ws('; ', format('#%s „%s”', p_categorie, v_nume), v_ro_cuv, v_ru_cuv));
  end if;
end $$;

--    d) Ascundere / reactivare. Fără efect (și fără jurnal) dacă starea e
--       deja cea cerută.
create or replace function public.seteaza_categorie_activa(
  p_categorie integer,
  p_activa boolean
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c record;
begin
  if not public.este_admin() then
    raise exception 'Doar administratorul poate gestiona categoriile.';
  end if;
  if p_activa is null then
    raise exception 'Starea categoriei lipsește.';
  end if;
  select * into c from public.categorii where id = p_categorie for update;
  if not found then
    raise exception 'Categoria nu există.';
  end if;
  if c.activa = p_activa then
    return;
  end if;
  update public.categorii set activa = p_activa where id = p_categorie;
  insert into public.jurnal_admin (id_admin, actiune, detalii)
  values (auth.uid(),
          case when p_activa then 'categorie: reactivata' else 'categorie: ascunsa' end,
          format('#%s „%s” / „%s”', p_categorie, c.denumire, coalesce(c.denumire_ru, '–')));
end $$;

-- 7. Problemele: nu se poate alege (sau muta într-o) categorie ascunsă;
--    o problemă care o avea deja o păstrează, și la modificare.
create or replace function public.verifica_categoria_problemei()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.id_categorie is not null
     and (tg_op = 'INSERT' or new.id_categorie is distinct from old.id_categorie)
     and not exists (select 1 from public.categorii c
                     where c.id = new.id_categorie and c.activa) then
    raise exception 'Categoria aleasă nu mai este disponibilă. Alege alta.';
  end if;
  return new;
end $$;

drop trigger if exists t_categorie_activa on public.probleme;
create trigger t_categorie_activa
  before insert or update of id_categorie on public.probleme
  for each row execute function public.verifica_categoria_problemei();

-- 8. Cine poate apela funcțiile: doar utilizatorii conectați pe cele 4 ale
--    administratorului (rolul îl verifică funcția); nimeni pe cele ajutătoare.
revoke execute on function public.adauga_categorie(text, text, text[], text[]) from public, anon;
revoke execute on function public.redenumeste_categorie(integer, text, text, text[], text[]) from public, anon;
revoke execute on function public.seteaza_cuvinte_categorie(integer, text[], text[]) from public, anon;
revoke execute on function public.seteaza_categorie_activa(integer, boolean) from public, anon;
grant execute on function public.adauga_categorie(text, text, text[], text[]) to authenticated;
grant execute on function public.redenumeste_categorie(integer, text, text, text[], text[]) to authenticated;
grant execute on function public.seteaza_cuvinte_categorie(integer, text[], text[]) to authenticated;
grant execute on function public.seteaza_categorie_activa(integer, boolean) to authenticated;
revoke execute on function public.categorie_nume_curat(text, text) from public, anon, authenticated;
revoke execute on function public.categorie_cuvinte_curate(text[], text) from public, anon, authenticated;
revoke execute on function public.categorie_inlocuieste_cuvinte(integer, text, text[]) from public, anon, authenticated;
revoke execute on function public.verifica_categoria_problemei() from public, anon, authenticated;

-- 9. Control.
--    a) Categoriile, cu codul, numele RU, starea și numărul de cuvinte.
select c.id, c.cod, c.denumire, c.denumire_ru, c.activa,
       count(*) filter (where k.limba = 'ro') as cuvinte_ro,
       count(*) filter (where k.limba = 'ru') as cuvinte_ru
from public.categorii c
left join public.categorie_cuvinte k on k.categorie_id = c.id
group by c.id order by c.id;

--    b) Drepturile pe tabele: anon și authenticated doar SELECT.
select table_name, grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and grantee in ('PUBLIC', 'anon', 'authenticated')
  and table_name in ('categorii', 'categorie_cuvinte')
order by table_name, grantee, privilege_type;

--    c) Funcțiile: security definer, search_path gol; cele 4 ale
--       administratorului executabile doar de authenticated.
select p.proname, p.prosecdef as security_definer, p.proconfig,
       has_function_privilege('authenticated', p.oid, 'execute') as authenticated,
       has_function_privilege('anon', p.oid, 'execute') as anon
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.proname in ('adauga_categorie', 'redenumeste_categorie', 'seteaza_cuvinte_categorie',
                    'seteaza_categorie_activa', 'categorie_nume_curat',
                    'categorie_cuvinte_curate', 'categorie_inlocuieste_cuvinte',
                    'verifica_categoria_problemei')
order by p.proname;
