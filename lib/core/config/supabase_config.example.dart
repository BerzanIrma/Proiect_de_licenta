// Model pentru configurarea Supabase. Acest fișier SE comite.
//
// Ca să conectezi aplicația:
//   1. Copiază acest fișier ca lib/core/config/supabase_config.dart
//      (acela e în .gitignore și nu se comite).
//   2. Completează url și anonKey din Supabase → Project Settings → API Keys.
//
// anonKey este cheia publică („publishable”, începe cu sb_publishable_).
// Cheia secret / service_role (sb_secret_…) NU se pune niciodată aici.
//
// Cu valorile goale, aplicația pornește fără Supabase și scrie în consolă
// ce lipsește.
class SupabaseConfig {
  static const url = '';
  static const anonKey = '';
}
