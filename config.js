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
  SUPABASE_KEY: "sb_publishable__R13Af3J9aIRwYYCF-6xaw_GTlOddlt",

  // Titel oben auf der Anmeldeseite und auf dem Aushang.
  // {jahr} wird automatisch durch das aktuelle Jahr ersetzt.
  TITEL: "Karlsfest {jahr}",

  // Angezeigte Bezeichnungen der beiden Angebotsarten.
  // Hier frei änderbar – die Datenbank speichert intern weiter
  // "Workshop" bzw. "Performance", daher bleiben alle Angebote erhalten.
  TYPEN: {
    Workshop:    { einzahl: "Mitmachangebot", mehrzahl: "Mitmachangebote" },
    Performance: { einzahl: "Präsentation",   mehrzahl: "Präsentationen" },
  },
};
