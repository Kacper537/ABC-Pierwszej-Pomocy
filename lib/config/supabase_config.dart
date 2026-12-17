import 'package:supabase_flutter/supabase_flutter.dart';

// Adres projektu Supabase i klucz publiczny (anon).
// Klucz anon może być jawny, dostęp do danych ogranicza RLS w bazie.
class SupabaseConfig {
  static const String url = 'https://prjkullktwywblxkmzkv.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InByamt1bGxrdHd5d2JseGttemt2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTExMzIwNTIsImV4cCI6MjEwNjcwODA1Mn0.-aWcHYAc5_3yqPgZur-mhMedWD54LSr7pHJ8M1CycmQ';
}

// Klient bazy używany w całej aplikacji
final supabase = Supabase.instance.client;