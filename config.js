// =====================================================================
//  HIER DEINE SUPABASE-DATEN EINTRAGEN
//  Zu finden im Supabase-Dashboard unter: Project Settings → API
//  (bzw. "Connect" oben im Projekt)
//
//  Der "anon"/"publishable" Schlüssel ist für die Veröffentlichung gedacht
//  und darf öffentlich sein – die Daten sind durch die Regeln in
//  supabase/schema.sql geschützt.
//  NIEMALS den "service_role"/"secret" Schlüssel hier eintragen!
// =====================================================================
window.APP_CONFIG = {
  SUPABASE_URL: "https://hmpjgsgxbhhrnsirvaov.supabase.co",
  SUPABASE_KEY: "DEIN-ANON-ODER-PUBLISHABLE-KEY",

  // Optional: Titel, der oben auf den Seiten steht
  TITEL: "Workshops & Performances",
};
