# ABC Pierwszej Pomocy

Aplikacja mobilna stworzona w ramach pracy inżynierskiej.

## Technologie

- Flutter i Dart
- Supabase (baza danych, logowanie, funkcja serwerowa)
- Google Gemini API

## Struktura

```
lib/
  main.dart              start aplikacji
  config/                połączenie z Supabase
  logic/scoring.dart     punktacja i stopnie ratownicze
  services/              zapytania do bazy i raport AI
  screens/               ekrany aplikacji
supabase/functions/      funkcja serwerowa ai-feedback (Gemini)
test/                    testy
```

## Uruchomienie

```
flutter pub get
flutter run -d chrome
flutter test
```

Wersja na Netlify: `flutter build web --release`, a potem wgranie folderu `build/web`.

## Raport AI

Klucz Gemini nie jest w aplikacji. Raport generuje funkcja `supabase/functions/ai-feedback`:

1. Supabase → Edge Functions → Deploy a new function → nazwa `ai-feedback`, wklej `index.ts`.
2. Supabase → Edge Functions → Secrets → dodaj `GEMINI_API_KEY`.
