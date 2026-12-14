-- Platformă comunitară de asistență casnică — schema bazei de date (PostgreSQL / Supabase)
-- Rulare: Supabase → SQL Editor → lipește tot fișierul → Run

create extension if not exists pg_trgm;
create extension if not exists unaccent;

-- ============ TIPURI ============
create type rol_utilizator   as enum ('utilizator','administrator');
create type nivel_urgenta    as enum ('scazut','mediu','ridicat');
create type stare_problema   as enum ('in_completare','in_verificare','publicata','rezolvata','ascunsa','eliminata');
create type tip_continut     as enum ('problema','solutie','comentariu');
create type stare_raportare  as enum ('in_examinare','respinsa','acceptata');
create type decizie_moderare as enum ('pastrata','ascunsa','eliminata');
create type tip_recompensa   as enum ('solutie_utila','problema_rezolvata');

-- ============ TABELE ============
create table profiluri (
  id uuid primary key references auth.users(id) on delete cascade,
  nume text not null check (char_length(nume) between 2 and 60),
  rol rol_utilizator not null default 'utilizator',
  limba text not null default 'ro' check (limba in ('ro','ru')),
  puncte integer not null default 0 check (puncte >= 0),
  data_inregistrare timestamptz not null default now()
);

create table categorii (
  id serial primary key,
  denumire text not null unique,
  descriere text,
  pictograma text
);

-- dicționar pentru clasificarea automată (rădăcini de cuvinte, fără diacritice)
create table categorie_cuvinte (
  id serial primary key,
  categorie_id int not null references categorii(id) on delete cascade,
  cuvant text not null,
  pondere int not null default 1 check (pondere between 1 and 5),
  unique (categorie_id, cuvant)
);

-- dicționar pentru avertismente de risc
create table cuvinte_risc (
  id serial primary key,
  cuvant text not null unique,
  mesaj text not null default 'Recomandăm un specialist pentru această problemă.'
);

create table probleme (
  id bigserial primary key,
  titlu text not null check (char_length(titlu) between 5 and 100),
  descriere text not null check (char_length(descriere) between 20 and 2000),
  nivel_urgenta nivel_urgenta not null default 'mediu',
  stare stare_problema not null default 'in_completare',
  id_autor uuid not null references profiluri(id),
  id_categorie int references categorii(id),
  data_publicare timestamptz,
  data_rezolvare timestamptz,
  data_modificare timestamptz not null default now(),
  creata_la timestamptz not null default now(),
  stearsa_la timestamptz            -- ștergere logică de către autor
);
create index on probleme (stare, data_publicare desc);
create index on probleme using gin ((titlu || ' ' || descriere) gin_trgm_ops);

create table imagini (
  id bigserial primary key,
  id_problema bigint not null references probleme(id) on delete cascade,
  cale_fisier text not null,
  descriere text,
  data_incarcare timestamptz not null default now()
);

create table solutii (
  id bigserial primary key,
  id_problema bigint not null references probleme(id) on delete cascade,
  id_autor uuid not null references profiluri(id),
  descriere text not null check (char_length(btrim(descriere)) between 10 and 2000),
  data_adaugare timestamptz not null default now(),
  stearsa_la timestamptz
);

create table comentarii (
  id bigserial primary key,
  id_solutie bigint not null references solutii(id) on delete cascade,
  id_autor uuid not null references profiluri(id),
  text text not null check (char_length(btrim(text)) between 1 and 1000),
  data_adaugare timestamptz not null default now(),
  stearsa_la timestamptz
);

create table evaluari (
  id bigserial primary key,
  id_solutie bigint not null references solutii(id) on delete cascade,
  id_utilizator uuid not null references profiluri(id),
  valoare smallint not null check (valoare between 1 and 5),
  data_evaluare timestamptz not null default now(),
  unique (id_utilizator, id_solutie)
);

create table salvari (
  id bigserial primary key,
  id_utilizator uuid not null references profiluri(id) on delete cascade,
  id_problema bigint not null references probleme(id) on delete cascade,
  data_salvare timestamptz not null default now(),
  unique (id_utilizator, id_problema)
);

create table raportari (
  id bigserial primary key,
  id_utilizator uuid not null references profiluri(id),
  tip_continut tip_continut not null,
  id_problema bigint references probleme(id) on delete cascade,
  id_solutie bigint references solutii(id) on delete cascade,
  id_comentariu bigint references comentarii(id) on delete cascade,
  motiv text not null,
  stare stare_raportare not null default 'in_examinare',
  data_raportare timestamptz not null default now(),
  decizie decizie_moderare,
  motiv_decizie text,
  data_decizie timestamptz,
  id_admin uuid references profiluri(id),
  -- exact un singur conținut raportat, conform tipului
  check (num_nonnulls(id_problema, id_solutie, id_comentariu) = 1),
  check ((tip_continut='problema'   and id_problema   is not null) or
         (tip_continut='solutie'    and id_solutie    is not null) or
         (tip_continut='comentariu' and id_comentariu is not null))
);
create unique index on raportari (id_utilizator, tip_continut,
  coalesce(id_problema,0), coalesce(id_solutie,0), coalesce(id_comentariu,0));

create table reguli_puncte (
  tip tip_recompensa primary key,
  puncte int not null check (puncte >= 0)
);

create table recompense (
  id bigserial primary key,
  id_utilizator uuid not null references profiluri(id) on delete cascade,
  tip tip_recompensa not null,
  puncte int not null,
  id_problema bigint references probleme(id) on delete set null,
  id_solutie bigint references solutii(id) on delete set null,
  data_acordare timestamptz not null default now()
);

create table jurnal_admin (
  id bigserial primary key,
  id_admin uuid not null references profiluri(id),
  actiune text not null,
  detalii text,
  data_actiunii timestamptz not null default now()
);

-- ============ FUNCȚII AJUTĂTOARE ============
create function este_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiluri where id = auth.uid() and rol = 'administrator');
$$;

create function nivel_reputatie(p int) returns text
language sql immutable as $$
  select case when p >= 1500 then 'Gold' when p >= 500 then 'Silver' else 'Bronze' end;
$$;

create function normalizeaza(t text) returns text
language sql immutable as $$
  select regexp_replace(lower(unaccent(coalesce(t,''))), '[^a-z0-9 ]+', ' ', 'g');
$$;

-- profil creat automat la înregistrare
create function profil_nou() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiluri (id, nume, limba)
  values (new.id,
          coalesce(nullif(btrim(new.raw_user_meta_data->>'nume'),''), split_part(new.email,'@',1)),
          coalesce(new.raw_user_meta_data->>'limba','ro'));
  return new;
end $$;
create trigger la_inregistrare after insert on auth.users
  for each row execute function profil_nou();

-- ============ CLASIFICARE AUTOMATĂ ============
-- întoarce categoria sugerată doar dacă scorul depășește pragul și are avans clar
create function sugereaza_categorie(p_text text, p_prag int default 3, p_avans int default 2)
returns table (id_categorie int, denumire text, scor int)
language plpgsql stable as $$
declare t text := ' ' || normalizeaza(p_text) || ' ';
begin
  return query
  with s as (
    select c.id, c.denumire,
           sum(k.pondere)::int as scor,
           row_number() over (order by sum(k.pondere) desc) as loc
    from categorii c join categorie_cuvinte k on k.categorie_id = c.id
    where t like '% ' || k.cuvant || '%'
    group by c.id, c.denumire
  )
  select s1.id, s1.denumire, s1.scor
  from s s1
  where s1.loc = 1 and s1.scor >= p_prag
    and s1.scor - coalesce((select s2.scor from s s2 where s2.loc = 2), 0) >= p_avans;
end $$;

-- ============ PROBLEME SIMILARE ============
create function probleme_similare(p_text text, p_limita int default 5)
returns table (id bigint, titlu text, id_categorie int, stare stare_problema, nr_solutii bigint, similaritate real)
language sql stable as $$
  select p.id, p.titlu, p.id_categorie, p.stare,
         (select count(*) from solutii s where s.id_problema = p.id and s.stearsa_la is null),
         similarity(normalizeaza(p.titlu || ' ' || p.descriere), normalizeaza(p_text)) as sim
  from probleme p
  where p.stare in ('publicata','rezolvata') and p.stearsa_la is null
    and similarity(normalizeaza(p.titlu || ' ' || p.descriere), normalizeaza(p_text)) > 0.15
  order by sim desc
  limit p_limita;
$$;

-- ============ AVERTISMENT DE RISC ============
create function detecteaza_risc(p_text text)
returns table (cuvant text, mesaj text)
language sql stable as $$
  select r.cuvant, r.mesaj from cuvinte_risc r
  where (' ' || normalizeaza(p_text) || ' ') like '% ' || r.cuvant || '%';
$$;

-- ============ REGULI PE TRIGGERE ============
-- maximum 5 imagini per problemă
create function limita_imagini() returns trigger language plpgsql as $$
begin
  if (select count(*) from imagini where id_problema = new.id_problema) >= 5 then
    raise exception 'O problemă poate avea cel mult 5 imagini.';
  end if;
  return new;
end $$;
create trigger t_limita_imagini before insert on imagini
  for each row execute function limita_imagini();

-- numai autorul marchează problema rezolvată; revenirea în completare la modificare
create function tranzitii_problema() returns trigger language plpgsql as $$
begin
  if new.stare is distinct from old.stare then
    if new.stare = 'rezolvata' then
      if auth.uid() is distinct from old.id_autor then
        raise exception 'Numai autorul poate marca problema ca rezolvată.';
      end if;
      if old.stare <> 'publicata' then
        raise exception 'Numai o problemă publicată poate fi rezolvată.';
      end if;
      new.data_rezolvare := now();
    elsif new.stare = 'publicata' and old.stare = 'in_verificare' then
      new.data_publicare := now();
    elsif new.stare in ('ascunsa','eliminata') and not este_admin() then
      raise exception 'Numai administratorul poate ascunde sau elimina o publicație.';
    elsif old.stare = 'ascunsa' and new.stare = 'publicata' and not este_admin() then
      raise exception 'Numai administratorul poate restabili o publicație.';
    end if;
    -- tranziții permise autorului (administratorul are propriile reguli, mai sus)
    if not este_admin() and not (
         (old.stare,new.stare) in (('in_completare','in_verificare'),('in_verificare','in_completare'),
                                   ('in_verificare','publicata'),('publicata','in_completare'),
                                   ('publicata','rezolvata'))) then
      raise exception 'Tranziție de stare nepermisă: % -> %', old.stare, new.stare;
    end if;
  end if;
  new.data_modificare := now();
  return new;
end $$;
create trigger t_tranzitii before update on probleme
  for each row execute function tranzitii_problema();

-- puncte: problemă rezolvată
create function puncte_problema_rezolvata() returns trigger language plpgsql security definer set search_path = public as $$
declare p int;
begin
  if new.stare = 'rezolvata' and old.stare <> 'rezolvata' then
    select puncte into p from reguli_puncte where tip = 'problema_rezolvata';
    if coalesce(p,0) > 0 then
      insert into recompense (id_utilizator, tip, puncte, id_problema) values (new.id_autor,'problema_rezolvata',p,new.id);
      update profiluri set puncte = puncte + p where id = new.id_autor;
    end if;
  end if;
  return new;
end $$;
create trigger t_puncte_problema after update on probleme
  for each row execute function puncte_problema_rezolvata();

-- puncte: soluție evaluată cu 4–5
create function puncte_solutie_utila() returns trigger language plpgsql security definer set search_path = public as $$
declare p int; autor uuid;
begin
  if new.valoare >= 4 then
    select puncte into p from reguli_puncte where tip = 'solutie_utila';
    select id_autor into autor from solutii where id = new.id_solutie;
    if coalesce(p,0) > 0 and autor is not null then
      insert into recompense (id_utilizator, tip, puncte, id_solutie) values (autor,'solutie_utila',p,new.id_solutie);
      update profiluri set puncte = puncte + p where id = autor;
    end if;
  end if;
  return new;
end $$;
create trigger t_puncte_solutie after insert on evaluari
  for each row execute function puncte_solutie_utila();

-- ============ EVENIMENTE DE TIMP ============
-- ciorne necompletate mai vechi de 7 zile se șterg
create function curata_ciorne() returns void language sql security definer set search_path = public as $$
  delete from probleme where stare = 'in_completare' and data_modificare < now() - interval '7 days';
$$;

-- raportări neexaminate mai mult de 48 de ore (pentru evidențiere în panoul adminului)
revoke execute on function curata_ciorne() from public;

create view raportari_restante with (security_invoker = true) as
  select * from raportari where stare = 'in_examinare' and data_raportare < now() - interval '48 hours';

-- Programare zilnică (activează extensia pg_cron din Supabase → Database → Extensions):
-- select cron.schedule('curata-ciorne', '0 3 * * *', $$select curata_ciorne()$$);

-- ============ SECURITATE (RLS) ============
alter table profiluri enable row level security;
alter table categorii enable row level security;
alter table categorie_cuvinte enable row level security;
alter table cuvinte_risc enable row level security;
alter table probleme enable row level security;
alter table imagini enable row level security;
alter table solutii enable row level security;
alter table comentarii enable row level security;
alter table evaluari enable row level security;
alter table salvari enable row level security;
alter table raportari enable row level security;
alter table reguli_puncte enable row level security;
alter table recompense enable row level security;
alter table jurnal_admin enable row level security;

-- citire publică (vizitator inclus) pentru conținut vizibil
create policy citire_profiluri on profiluri for select using (true);
create policy citire_categorii on categorii for select using (true);
create policy citire_reguli on reguli_puncte for select using (true);
create policy citire_probleme on probleme for select
  using ((stare in ('publicata','rezolvata') and stearsa_la is null) or id_autor = auth.uid() or este_admin());
create policy citire_imagini on imagini for select
  using (exists (select 1 from probleme p where p.id = id_problema));
create policy citire_solutii on solutii for select using (stearsa_la is null or este_admin());
create policy citire_comentarii on comentarii for select using (stearsa_la is null or este_admin());
create policy citire_evaluari on evaluari for select using (true);

-- profil: fiecare își modifică doar numele și limba (rolul și punctele nu)
create policy modifica_profil on profiluri for update using (id = auth.uid()) with check (id = auth.uid());
-- profilul îl creează doar trigger-ul la_inregistrare; din aplicație nu se adaugă și nu se șterge
revoke insert, update, delete on profiluri from anon, authenticated;
grant update (nume, limba) on profiluri to authenticated;

-- probleme
create policy publica_problema on probleme for insert with check (id_autor = auth.uid());
create policy modifica_problema on probleme for update using (id_autor = auth.uid() or este_admin());
create policy imagini_autor on imagini for insert
  with check (exists (select 1 from probleme p where p.id = id_problema and p.id_autor = auth.uid()));
create policy sterge_imagini_autor on imagini for delete
  using (exists (select 1 from probleme p where p.id = id_problema and p.id_autor = auth.uid()));

-- soluții și comentarii
create policy adauga_solutie on solutii for insert with check (id_autor = auth.uid());
create policy modifica_solutie on solutii for update using (id_autor = auth.uid() or este_admin());
create policy adauga_comentariu on comentarii for insert with check (id_autor = auth.uid());
create policy modifica_comentariu on comentarii for update using (id_autor = auth.uid() or este_admin());

-- evaluări și salvări
create policy evalueaza on evaluari for insert with check (id_utilizator = auth.uid());
create policy salvarile_mele on salvari for select using (id_utilizator = auth.uid());
create policy salveaza on salvari for insert with check (id_utilizator = auth.uid());
create policy elimina_salvare on salvari for delete using (id_utilizator = auth.uid());
create policy recompensele_mele on recompense for select using (id_utilizator = auth.uid() or este_admin());

-- raportări
create policy raporteaza on raportari for insert with check (id_utilizator = auth.uid());
create policy citire_raportari on raportari for select using (id_utilizator = auth.uid() or este_admin());
create policy decide_raportare on raportari for update using (este_admin());

-- administrare
create policy admin_categorii on categorii for all using (este_admin()) with check (este_admin());
create policy admin_cuvinte on categorie_cuvinte for all using (este_admin()) with check (este_admin());
create policy citire_cuvinte on categorie_cuvinte for select using (true);
create policy admin_risc on cuvinte_risc for all using (este_admin()) with check (este_admin());
create policy citire_risc on cuvinte_risc for select using (true);
create policy admin_reguli on reguli_puncte for all using (este_admin()) with check (este_admin());
create policy admin_jurnal on jurnal_admin for all using (este_admin()) with check (este_admin());

-- ============ DATE INIȚIALE ============
insert into reguli_puncte (tip, puncte) values ('solutie_utila',10), ('problema_rezolvata',5);

insert into categorii (denumire, descriere) values
  ('Electrocasnice','Mașini de spălat, frigidere, cuptoare, aspiratoare'),
  ('Instalații sanitare','Robinete, chiuvete, țevi, WC, scurgeri'),
  ('Electricitate','Prize, întrerupătoare, becuri, siguranțe'),
  ('Încălzire și climatizare','Calorifere, centrale termice, aer condiționat'),
  ('Reparații și întreținere','Pereți, uși, geamuri, pardoseli, mobilă'),
  ('Curățenie și igienă','Mucegai, mirosuri, pete, dăunători');

insert into categorie_cuvinte (categorie_id, cuvant, pondere)
select c.id, k.cuvant, k.pondere from categorii c join (values
  ('Electrocasnice','masina de spalat',3),('Electrocasnice','frigider',3),('Electrocasnice','cuptor',2),
  ('Electrocasnice','aspirator',3),('Electrocasnice','boiler',2),('Electrocasnice','rufe',1),('Electrocasnice','storc',1),
  ('Instalații sanitare','chiuvet',3),('Instalații sanitare','robinet',3),('Instalații sanitare','sifon',3),
  ('Instalații sanitare','scurgere',2),('Instalații sanitare','teava',2),('Instalații sanitare','picur',2),('Instalații sanitare','wc',3),
  ('Electricitate','priza',3),('Electricitate','intrerupator',3),('Electricitate','siguranta',2),
  ('Electricitate','scantei',3),('Electricitate','bec',2),('Electricitate','curent',2),
  ('Încălzire și climatizare','calorifer',3),('Încălzire și climatizare','centrala',3),
  ('Încălzire și climatizare','aer conditionat',3),('Încălzire și climatizare','incalzire',2),
  ('Reparații și întreținere','usa',2),('Reparații și întreținere','geam',2),('Reparații și întreținere','perete',2),
  ('Reparații și întreținere','parchet',3),('Reparații și întreținere','balama',3),
  ('Curățenie și igienă','mucegai',3),('Curățenie și igienă','miros',2),('Curățenie și igienă','pata',2),
  ('Curățenie și igienă','gandaci',3),('Curățenie și igienă','soareci',3)
) as k(cat, cuvant, pondere) on k.cat = c.denumire;

insert into cuvinte_risc (cuvant) values
  ('scantei'),('scurtcircuit'),('miros de gaz'),('scapari de gaz'),('fum'),('electrocut'),('inunda'),('foc');

-- ============ ADMINISTRATOR ============
-- Un cont devine administrator după ce s-a înregistrat din aplicație.
-- Înlocuiește emailul și rulează doar aceste rânduri (fără restul fișierului).
-- update public.profiluri set rol = 'administrator'
-- where id = (select id from auth.users where email = 'emailul-tau@exemplu.md');
