// Adresa publicată: https://fjnvgyxuimkjtksokape.supabase.co/functions/v1/rapid-api
// Funcția a fost publicată din panoul Supabase, care i-a dat adresa
// „rapid-api”; numele afișat în panou este „traduce”, ca folderul acesta.
// Aplicația o apelează după adresă (numeFunctieTraducere în
// lib/data/servicii/traducator.dart).
//
// Funcția Edge „traduce”: traduce, la cerere, un text scris de un utilizator
// (titlu, descriere, soluție, comentariu) în română sau rusă, prin DeepL.
//
// Cerere:   POST { "text": "...", "tinta": "ro" | "ru" }
//           cu antetul Authorization: Bearer <tokenul utilizatorului>.
// Răspuns:  200 { "traducere": "...", "dinCache": true | false }
// Erori:    { "eroare": "<cod>" }, fără detalii interne:
//   401 neautentificat   — lipsește utilizatorul (anon, token invalid);
//   400 cerere_invalida  — text gol, peste 1000 de caractere, limbă greșită;
//   429 limita_zilnica   — utilizatorul a trecut de 10.000 de caractere azi;
//   429 plafon           — s-a atins plafonul global de 800.000 de caractere;
//   502 indisponibil     — DeepL sau baza de date nu au răspuns cum trebuie.
//
// Ordinea: utilizator → validare → cache (fără DeepL, fără contorizare) →
// rezervarea caracterelor în baza de date → DeepL → cache.
//
// Cheia DeepL vine din secretul DEEPL_API_KEY; nu apare în cod sau în
// răspunsuri. SUPABASE_URL și SUPABASE_SERVICE_ROLE_KEY sunt puse automat de
// Supabase în mediul funcției.

import { createClient } from "npm:@supabase/supabase-js@2";

const DEEPL_URL = "https://api-free.deepl.com/v2/translate";
const MAX_CARACTERE = 1000;
const LIMITA_DEEPL_MS = 15000;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function raspuns(status: number, corp: Record<string, unknown>): Response {
  return new Response(JSON.stringify(corp), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
  });
}

const eroare = (status: number, cod: string) => raspuns(status, { eroare: cod });

/** Numărul de caractere, ca la DeepL (puncte de cod, nu unități UTF-16). */
const caractere = (text: string) => [...text].length;

/** Limba sursă după alfabet: mai multe litere chirilice decât latine = rusă. */
function limbaDupaAlfabet(text: string): "ro" | "ru" | null {
  const chirilice = (text.match(/[Ѐ-ӿ]/g) ?? []).length;
  const latine = (text.match(/[A-Za-zÀ-ɏ]/g) ?? []).length;
  if (chirilice === 0 && latine === 0) return null;
  return chirilice > latine ? "ru" : "ro";
}

async function amprenta(text: string): Promise<string> {
  const octeti = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(text),
  );
  return Array.from(new Uint8Array(octeti))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return eroare(405, "cerere_invalida");

  const url = Deno.env.get("SUPABASE_URL");
  const cheieServiciu = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !cheieServiciu) {
    console.error("traduce: lipsește configurarea Supabase a funcției");
    return eroare(502, "indisponibil");
  }
  const admin = createClient(url, cheieServiciu, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 1. Utilizatorul: verificat aici, în cod, indiferent de „Verify JWT”.
  //    Cheia publică (anon/publishable) nu are utilizator, deci e refuzată.
  const antet = req.headers.get("Authorization") ?? "";
  const token = antet.startsWith("Bearer ") ? antet.slice(7).trim() : "";
  if (!token) return eroare(401, "neautentificat");
  const { data: dateUtilizator, error: eroareUtilizator } = await admin.auth
    .getUser(token);
  const utilizator = dateUtilizator?.user;
  if (eroareUtilizator || !utilizator || utilizator.is_anonymous) {
    return eroare(401, "neautentificat");
  }

  // 2. Cererea.
  let corp: unknown;
  try {
    corp = await req.json();
  } catch {
    return eroare(400, "cerere_invalida");
  }
  const { text, tinta } = (corp ?? {}) as { text?: unknown; tinta?: unknown };
  if (typeof text !== "string" || text.trim() === "") {
    return eroare(400, "cerere_invalida");
  }
  if (tinta !== "ro" && tinta !== "ru") return eroare(400, "cerere_invalida");
  const n = caractere(text);
  if (n > MAX_CARACTERE) return eroare(400, "cerere_invalida");
  const sursa = limbaDupaAlfabet(text);
  if (sursa === null || sursa === tinta) return eroare(400, "cerere_invalida");

  // 3. Cache: fără DeepL și fără contorizare.
  const cheieCache = await amprenta(text);
  const { data: salvata, error: eroareCache } = await admin
    .from("traduceri_cache")
    .select("traducere")
    .eq("amprenta", cheieCache)
    .eq("limba_tinta", tinta)
    .maybeSingle();
  if (eroareCache) {
    console.error("traduce: citirea din cache a eșuat", eroareCache.code);
  } else if (salvata) {
    return raspuns(200, { traducere: salvata.traducere, dinCache: true });
  }

  const cheieDeepL = Deno.env.get("DEEPL_API_KEY");
  if (!cheieDeepL) {
    console.error("traduce: secretul DEEPL_API_KEY lipsește");
    return eroare(502, "indisponibil");
  }

  // 4. Rezervarea caracterelor (limita zilnică și plafonul global).
  const { data: rezervare, error: eroareRezervare } = await admin.rpc(
    "rezerva_traducere",
    { p_utilizator: utilizator.id, p_caractere: n },
  );
  if (eroareRezervare) {
    console.error("traduce: rezervarea a eșuat", eroareRezervare.code);
    return eroare(502, "indisponibil");
  }
  if (rezervare === "plafon") return eroare(429, "plafon");
  if (rezervare === "limita_zilnica") return eroare(429, "limita_zilnica");
  if (rezervare !== "ok") return eroare(502, "indisponibil");

  const anuleaza = async () => {
    const { error } = await admin.rpc("anuleaza_rezervare", {
      p_utilizator: utilizator.id,
      p_caractere: n,
    });
    if (error) console.error("traduce: anularea rezervării a eșuat", error.code);
  };

  // 5. DeepL.
  let traducere: string | undefined;
  try {
    const r = await fetch(DEEPL_URL, {
      method: "POST",
      headers: {
        "Authorization": `DeepL-Auth-Key ${cheieDeepL}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        text: [text],
        source_lang: sursa.toUpperCase(),
        target_lang: tinta.toUpperCase(),
        preserve_formatting: true,
      }),
      signal: AbortSignal.timeout(LIMITA_DEEPL_MS),
    });
    if (!r.ok) {
      // Doar codul de stare în jurnal: fără cheie, fără textul utilizatorului.
      console.error("traduce: DeepL a răspuns cu", r.status);
      await r.body?.cancel();
    } else {
      const date = await r.json();
      const t = date?.translations?.[0]?.text;
      if (typeof t === "string" && t.trim() !== "") traducere = t;
    }
  } catch (e) {
    console.error(
      "traduce: DeepL nu a putut fi apelat",
      e instanceof Error ? e.name : "necunoscut",
    );
  }
  if (traducere === undefined) {
    await anuleaza();
    return eroare(502, "indisponibil");
  }

  // 6. Cache pentru data viitoare (o eroare aici nu strică răspunsul).
  const { error: eroareSalvare } = await admin.from("traduceri_cache").upsert({
    amprenta: cheieCache,
    limba_tinta: tinta,
    traducere,
  });
  if (eroareSalvare) {
    console.error("traduce: salvarea în cache a eșuat", eroareSalvare.code);
  }

  return raspuns(200, { traducere, dinCache: false });
});
