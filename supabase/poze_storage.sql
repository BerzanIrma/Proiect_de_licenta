-- Pasul 15c: fotografiile problemelor în Supabase Storage.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ probleme_acces.sql.
-- Poate fi rulat de mai multe ori: rezultatul e același.
--
-- Fișierele stau în bucket-ul „poze-probleme”, la calea
--   <uuid utilizator>/<id>.jpg
-- iar tabelul „imagini” (din schema.sql) ține legătura cu problema.
-- Politica citire_imagini din schema.sql arată rândurile doar dacă problema
-- e vizibilă, deci pozele problemelor ascunse sau șterse nu mai apar în
-- aplicație. Limita de 5 poze pe problemă o impune trigger-ul limita_imagini.

-- 1. Bucket-ul: citire publică, cel mult 5 MB pe fișier, doar imagini.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('poze-probleme', 'poze-probleme', true, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- 2. Politici Storage (pe storage.objects, unde RLS e deja pornit).
--    Citire: oricine. Încărcare și ștergere: doar utilizatorii conectați și
--    doar în folderul propriu (primul folder din cale = uuid-ul lor).
drop policy if exists poze_citire on storage.objects;
create policy poze_citire on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'poze-probleme');

drop policy if exists poze_incarcare on storage.objects;
create policy poze_incarcare on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'poze-probleme'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and lower(storage.extension(name)) in ('jpg', 'jpeg', 'png', 'webp')
  );

drop policy if exists poze_stergere on storage.objects;
create policy poze_stergere on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'poze-probleme'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- 3. Tabelul „imagini”: drepturi. Politicile imagini_autor (adăugare) și
--    sterge_imagini_autor (ștergere) sunt deja în schema.sql.
revoke insert, update, delete on public.imagini from anon, authenticated;
grant select on public.imagini to anon, authenticated;
grant insert (id_problema, cale_fisier, descriere) on public.imagini to authenticated;
grant delete on public.imagini to authenticated;
grant usage on sequence public.imagini_id_seq to authenticated;

-- Un rând nou din „imagini” poate arăta doar spre un fișier din folderul
-- propriu (politică restrictivă: se adaugă la imagini_autor, nu o înlocuiește).
drop policy if exists imagini_folderul_meu on public.imagini;
create policy imagini_folderul_meu on public.imagini as restrictive for insert
  to authenticated
  with check (split_part(cale_fisier, '/', 1) = (select auth.uid()::text));

-- 4. Verificare (rulează după cele de mai sus)

--    a) Bucket-ul: public = true, file_size_limit = 5242880,
--       allowed_mime_types = {image/jpeg,image/png,image/webp}.
select id, public, file_size_limit, allowed_mime_types
from storage.buckets where id = 'poze-probleme';

--    b) Politicile Storage: poze_citire (SELECT), poze_incarcare (INSERT),
--       poze_stergere (DELETE).
select policyname, cmd, roles
from pg_policies
where schemaname = 'storage' and tablename = 'objects'
  and policyname like 'poze_%'
order by policyname;

--    c) Politicile pe „imagini”: citire_imagini, imagini_autor,
--       imagini_folderul_meu (RESTRICTIVE), sterge_imagini_autor.
select policyname, cmd, permissive
from pg_policies
where schemaname = 'public' and tablename = 'imagini'
order by policyname;

--    d) Drepturile rolului „authenticated” pe „imagini”: DELETE și SELECT
--       (INSERT e pe coloane: id_problema, cale_fisier, descriere).
select privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and table_name = 'imagini'
  and grantee = 'authenticated'
order by privilege_type;

--    e) Trigger-ul pentru limita de 5 poze: t_limita_imagini.
select tgname from pg_trigger
where tgrelid = 'public.imagini'::regclass and not tgisinternal;
