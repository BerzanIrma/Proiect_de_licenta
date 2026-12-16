# Limitări cunoscute

## Traducerea la cerere a conținutului utilizatorilor (DeepL)

Titlul și descrierea problemelor, soluțiile și comentariile se pot traduce
la cerere („Arată traducerea”), între română și rusă. Traducerea o face
serviciul extern DeepL (planul API gratuit), prin funcția Supabase cu
adresa `rapid-api` (https://fjnvgyxuimkjtksokape.supabase.co/functions/v1/rapid-api;
numele afișat în panou: „traduce”). Codul ei e în
`supabase/functions/traduce/index.ts`: numele folderului diferă de adresă
pentru că funcția a fost publicată din panoul Supabase, care i-a dat
adresa `rapid-api`, iar adresa nu se poate schimba după publicare.
Aplicația o apelează prin constanta `numeFunctieTraducere` din
`lib/data/servicii/traducator.dart`. Tabelele și limitele sunt în
`supabase/traduceri.sql`.

**Serviciu extern; textul pleacă de pe telefon.** Când utilizatorul apasă
„Arată traducerea”, textul acelui conținut se trimite la funcția Supabase `rapid-api`,
apoi de acolo la DeepL (api-free.deepl.com), care îl procesează pe
serverele lui. Nimic nu se trimite înainte de apăsare: decizia dacă apare
linkul se face local, după alfabet. Cheia DeepL stă doar ca secret în
Supabase (`DEEPL_API_KEY`), nu în aplicație. La publicare, politica de
confidențialitate și formularul „Data safety” din Google Play trebuie să
menționeze trimiterea către DeepL.

**Cache în baza de date.** Traducerile se păstrează în `traduceri_cache`
(amprenta SHA-256 a textului + limba țintă + traducerea), ca același text
să nu mai fie trimis la DeepL. Textul original nu se salvează acolo, dar
traducerea da, și rămâne și după ce conținutul original e șters sau
ascuns de administrator. O curățare periodică a cache-ului nu există încă.

**Credit total limitat, care nu se reînnoiește.** Planul DeepL folosit are
un credit unic de 1.000.000 de caractere. Funcția oprește traducerile noi
după un plafon de siguranță de 800.000 de caractere (rezerva rămâne pentru
testarea finală și prezentare); după plafon, utilizatorii văd „Traducerile
automate nu mai sunt disponibile în aplicație.” Traducerile din cache merg
în continuare. Contorul din baza de date numără ce trimite funcția; dacă
cheia DeepL e folosită și în altă parte, contorul nu vede acel consum.

**Limită pe utilizator.** 10.000 de caractere pe zi (ziua după ora
Moldovei); traducerile din cache nu se numără.

**Bucăți de cel mult 1000 de caractere.** Textele mai lungi (descrieri și
soluții de până la 2000 de caractere) se împart la sfârșit de paragraf sau
de propoziție și se traduc separat; o propoziție tăiată între bucăți se
poate traduce puțin mai stângaci.

**Detectarea limbii după alfabet.** Text predominant chirilic = rusă,
predominant latin = română. Un text scris în altă limbă cu alfabet latin
(de exemplu engleză) e tratat ca română: linkul nu apare pentru o
interfață în română și apare pentru una în rusă.

**Dependență de internet și de servicii.** Fără internet, sau dacă Supabase
ori DeepL nu răspund, apare „Traducerea nu este disponibilă acum.”; restul
aplicației merge normal. Traducerea e disponibilă doar utilizatorilor
conectați (funcția refuză vizitatorii).

**Calitatea.** E traducere automată, marcată „Traducere automată (DeepL)”;
textele fără diacritice sau cu greșeli de tipar se pot traduce mai prost.

## Notificări

Notificările apar doar în aplicație; notificările push ar necesita un
serviciu extern (de exemplu Firebase Cloud Messaging) și sunt o dezvoltare
viitoare.
