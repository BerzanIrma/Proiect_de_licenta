import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:asistenta_casnica/core/config/supabase_config.dart';

/// De ce nu se poate folosi configurarea Supabase, sau null dacă e bună.
/// Refuză cheile secrete: în aplicație are voie doar cheia publică.
String? problemaConfigurare(String url, String cheie) {
  if (url.trim().isEmpty || cheie.trim().isEmpty) {
    return 'Supabase nu este configurat: completează url și anonKey în '
        'lib/core/config/supabase_config.dart (model: supabase_config.example.dart). '
        'Aplicația merge mai departe doar cu datele locale.';
  }
  final adresa = Uri.tryParse(url.trim());
  if (adresa == null || adresa.scheme != 'https' || adresa.host.isEmpty) {
    return 'Supabase nu este configurat corect: url trebuie să fie de forma '
        'https://<proiect>.supabase.co.';
  }
  if (cheie.trim().startsWith('sb_secret_')) {
    return 'Cheia din lib/core/config/supabase_config.dart este o cheie SECRETĂ. '
        'Pune acolo cheia publishable (sb_publishable_…) și schimbă cheia '
        'secretă în Supabase, pentru că a fost expusă.';
  }
  return null;
}

/// true după ce [initializeazaSupabase] a reușit.
bool supabaseInitializat = false;

/// Inițializează Supabase cu [SupabaseConfig]. Întoarce false (și scrie în
/// consolă de ce) dacă lipsește configurarea sau inițializarea eșuează; în
/// acest caz aplicația merge mai departe cu datele locale.
Future<bool> initializeazaSupabase() async {
  final problema = problemaConfigurare(
    SupabaseConfig.url,
    SupabaseConfig.anonKey,
  );
  if (problema != null) {
    debugPrint('⚠️ $problema');
    return false;
  }
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url.trim(),
      publishableKey: SupabaseConfig.anonKey.trim(),
    );
    supabaseInitializat = true;
    return true;
  } catch (e) {
    debugPrint('⚠️ Supabase nu a putut fi inițializat: $e');
    return false;
  }
}

/// Verificarea conexiunii: numără rândurile din tabelul „categorii” și scrie
/// rezultatul în consola de depanare. Nu aruncă erori.
Future<void> verificaConexiuneaSupabase() async {
  try {
    final numar = await Supabase.instance.client.from('categorii').count();
    debugPrint(
      'Supabase conectat: $numar ${numar == 1 ? 'categorie' : 'categorii'}'
      '${numar == 0 ? ' (dacă tabelul are rânduri, verifică politicile RLS)' : ''}',
    );
  } on PostgrestException catch (e) {
    debugPrint(
      '⚠️ Supabase răspunde, dar tabelul „categorii” nu poate fi citit: '
      '${e.message} (cod ${e.code}).',
    );
  } catch (e) {
    debugPrint('⚠️ Supabase nu răspunde (verifică internetul): $e');
  }
}
