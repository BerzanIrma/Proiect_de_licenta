-- Reparație pentru voturi_comentarii.sql: ștergerea definitivă a unui
-- comentariu (sau a unei soluții / probleme întregi) cu voturi putea eșua cu
-- 23503 „mesaje_id_vot_fkey … Key (id_vot) is not present”.
-- Se rulează manual în Supabase → SQL Editor, DUPĂ voturi_comentarii.sql.
-- Poate fi rulat de mai multe ori.
--
-- Cauza: la ștergerea comentariului, Postgres pune în coadă, în ordinea
-- creării cheilor străine:
--   a) mesaje.id_comentariu → null (set null), care modifică notificarea
--      de like; dacă notificarea a fost creată în aceeași tranzacție,
--      Postgres programează și verificarea lui id_vot pentru ea;
--   b) ștergerea în cascadă a voturilor, care programează ștergerea
--      notificării lor (mesaje.id_vot, on delete cascade) DUPĂ verificarea
--      de la a).
-- Verificarea rulează prima, vede id_vot al unui vot deja șters și oprește
-- totul, deși notificarea urma oricum să fie ștearsă.
--
-- Reparația: verificarea cheilor străine din „mesaje” (id_vot,
-- id_comentariu, id_solutie, id_problema) se amână până la commit
-- (DEFERRABLE INITIALLY DEFERRED). Acțiunile on delete cascade / set null
-- rulează în continuare imediat (Postgres nu le poate amâna); la commit,
-- notificarea votului e deja ștearsă, iar celelalte au legăturile golite,
-- deci verificarea trece. O valoare greșită e refuzată în continuare, doar
-- la commit în loc de imediat.
--
-- Nimic nu se schimbă la drepturi: utilizatorii tot nu pot scrie în
-- „mesaje”, id_vot rămâne necitibil, notificarea dispare odată cu votul.

do $$
declare
  r record;
begin
  for r in
    select c.conname
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey)
    where c.conrelid = 'public.mesaje'::regclass
      and c.contype = 'f'
      and a.attname in ('id_vot', 'id_comentariu', 'id_solutie', 'id_problema')
  loop
    execute format('alter table public.mesaje alter constraint %I deferrable initially deferred',
                   r.conname);
  end loop;
end $$;

-- Control: cele patru chei străine, toate cu deferrable = true și
-- initially_deferred = true; acțiunea la ștergere neschimbată
-- (c = cascade, n = set null).
select c.conname,
       a.attname as coloana,
       c.confrelid::regclass as tabel_referit,
       c.confdeltype as la_stergere,
       c.condeferrable as deferrable,
       c.condeferred as initially_deferred
from pg_constraint c
join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey)
where c.conrelid = 'public.mesaje'::regclass
  and c.contype = 'f'
order by a.attname;
