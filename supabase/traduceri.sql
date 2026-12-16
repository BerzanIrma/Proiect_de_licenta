-- Traducerea la cerere a conținutului scris de utilizatori (DeepL), prin
-- funcția Edge „traduce” (adresa: /functions/v1/rapid-api).
-- Se rulează manual în Supabase → SQL Editor, DUPĂ schema.sql. Poate fi
-- rulat de mai multe ori.
--
-- Regula: aceste tabele le folosește DOAR funcția Edge, cu rolul
-- service_role. Utilizatorii (authenticated) și vizitatorii (anon) nu le pot
-- citi și nu pot scrie în ele, nici ocolind aplicația.
--
-- Limite (verificate și numărate în baza de date, într-o singură
-- tranzacție, de rezerva_traducere):
--   - plafon global: 800.000 de caractere trimise către DeepL, în total;
--   - pe utilizator: 10.000 de caractere pe zi (ziua după ora Moldovei).
-- O traducere găsită în cache nu consumă din nicio limită.

-- 1. Cache: traducerea unui text într-o limbă. Textul nu se păstrează, doar
--    amprenta lui SHA-256 (hex), calculată de funcția Edge.
create table if not exists public.traduceri_cache (
  amprenta    text        not null check (amprenta ~ '^[0-9a-f]{64}$'),
  limba_tinta text        not null check (limba_tinta in ('ro', 'ru')),
  traducere   text        not null,
  creat_la    timestamptz not null default now(),
  primary key (amprenta, limba_tinta)
);

-- 2. Contorul total al caracterelor trimise către DeepL (un singur rând).
create table if not exists public.traduceri_contor (
  id              smallint    primary key default 1 check (id = 1),
  caractere_total bigint      not null default 0 check (caractere_total >= 0),
  plafon          bigint      not null default 800000 check (plafon >= 0),
  actualizat_la   timestamptz not null default now()
);
insert into public.traduceri_contor (id) values (1) on conflict (id) do nothing;

-- 3. Caracterele trimise către DeepL de fiecare utilizator, pe zile.
create table if not exists public.traduceri_zilnice (
  id_utilizator uuid    not null references auth.users (id) on delete cascade,
  zi            date    not null,
  caractere     integer not null default 0 check (caractere >= 0),
  primary key (id_utilizator, zi)
);

-- 4. Drepturi: RLS activat, fără politici, și niciun drept pentru public,
--    anon sau authenticated. service_role primește doar ce îi trebuie
--    funcției (fără delete, truncate, references, trigger).
alter table public.traduceri_cache   enable row level security;
alter table public.traduceri_contor  enable row level security;
alter table public.traduceri_zilnice enable row level security;

revoke all on public.traduceri_cache   from public, anon, authenticated, service_role;
revoke all on public.traduceri_contor  from public, anon, authenticated, service_role;
revoke all on public.traduceri_zilnice from public, anon, authenticated, service_role;

grant select, insert, update on public.traduceri_cache   to service_role;
grant select                 on public.traduceri_contor  to service_role;
grant select                 on public.traduceri_zilnice to service_role;

-- 5. Rezervă [p_caractere] înainte de apelul către DeepL. Întoarce:
--    'ok'             — rezervat (contoarele au crescut);
--    'plafon'         — s-ar depăși plafonul global;
--    'limita_zilnica' — s-ar depăși cele 10.000 de caractere de azi.
--    Blochează rândurile, ca două cereri simultane să nu treacă amândouă
--    peste limită.
create or replace function public.rezerva_traducere(p_utilizator uuid, p_caractere integer)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_zi     date := (now() at time zone 'Europe/Chisinau')::date;
  v_total  bigint;
  v_plafon bigint;
  v_azi    integer;
begin
  if p_utilizator is null or p_caractere is null
     or p_caractere < 1 or p_caractere > 1000 then
    raise exception 'Cerere de traducere invalidă.';
  end if;

  select caractere_total, plafon into v_total, v_plafon
  from public.traduceri_contor where id = 1 for update;
  if v_total is null then
    raise exception 'Contorul traducerilor lipsește.';
  end if;
  if v_total + p_caractere > v_plafon then
    return 'plafon';
  end if;

  insert into public.traduceri_zilnice (id_utilizator, zi)
  values (p_utilizator, v_zi) on conflict (id_utilizator, zi) do nothing;
  select caractere into v_azi
  from public.traduceri_zilnice
  where id_utilizator = p_utilizator and zi = v_zi for update;
  if v_azi + p_caractere > 10000 then
    return 'limita_zilnica';
  end if;

  update public.traduceri_zilnice set caractere = caractere + p_caractere
  where id_utilizator = p_utilizator and zi = v_zi;
  update public.traduceri_contor
  set caractere_total = caractere_total + p_caractere, actualizat_la = now()
  where id = 1;
  return 'ok';
end;
$$;

-- 6. Dă înapoi o rezervare când DeepL nu a tradus (eroare, timp depășit):
--    caracterele nu au fost consumate.
create or replace function public.anuleaza_rezervare(p_utilizator uuid, p_caractere integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_zi date := (now() at time zone 'Europe/Chisinau')::date;
begin
  if p_utilizator is null or p_caractere is null
     or p_caractere < 1 or p_caractere > 1000 then
    raise exception 'Cerere invalidă.';
  end if;
  update public.traduceri_contor
  set caractere_total = greatest(0, caractere_total - p_caractere), actualizat_la = now()
  where id = 1;
  update public.traduceri_zilnice
  set caractere = greatest(0, caractere - p_caractere)
  where id_utilizator = p_utilizator and zi = v_zi;
end;
$$;

revoke execute on function public.rezerva_traducere(uuid, integer)  from public, anon, authenticated;
revoke execute on function public.anuleaza_rezervare(uuid, integer) from public, anon, authenticated;
grant  execute on function public.rezerva_traducere(uuid, integer)  to service_role;
grant  execute on function public.anuleaza_rezervare(uuid, integer) to service_role;

-- 7. Control: drepturile rămase pe tabelele traducerilor. Trebuie să apară
--    doar service_role (select/insert/update pe cache, select pe celelalte)
--    și proprietarul tabelelor; niciun rând pentru anon sau authenticated.
select c.relname as tabel,
       coalesce(ro.rolname, 'PUBLIC') as cine,
       d.privilege_type as drept,
       d.grantee = c.relowner as proprietar
from pg_class c
cross join lateral aclexplode(c.relacl) d
left join pg_roles ro on ro.oid = d.grantee
where c.relnamespace = 'public'::regnamespace
  and c.relname in ('traduceri_cache', 'traduceri_contor', 'traduceri_zilnice')
order by 1, 2, 3;
