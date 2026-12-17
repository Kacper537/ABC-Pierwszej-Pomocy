// Funkcja serwerowa Supabase: raport instruktora AI po scenariuszu.
// Klucz Gemini jest w sekretach Supabase (GEMINI_API_KEY), nie w aplikacji.

const MODEL = "gemini-3.5-flash-lite";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

// Przycina tekst, żeby nikt nie wysłał przez funkcję dowolnie długiego promptu.
function cut(value: unknown, max = 600): string {
  return String(value ?? "").slice(0, max);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const body = await req.json();
    const path: unknown[] = Array.isArray(body.pathTaken) ? body.pathTaken.slice(0, 10) : [];
    const correct: unknown[] = Array.isArray(body.stepCorrect) ? body.stepCorrect : [];
    if (path.length === 0) return json({ error: "Brak przebiegu scenariusza" }, 400);

    const steps = path
      .map((step, i) => {
        const mark = correct[i] === true ? " [DECYZJA PRAWIDŁOWA]" : " [DECYZJA BŁĘDNA]";
        return `${i + 1}. "${cut(step)}"${mark}`;
      })
      .join("\n");

    const prompt = `
Jesteś certyfikowanym, obiektywnym instruktorem i egzaminatorem pierwszej pomocy Europejskiej Rady Resuscytacji (ERC).
Użytkownik właśnie podjął ciąg decyzji ratowniczych w interaktywnej symulacji.

Oto dane zdarzenia:
- Zgłoszenie/Wypadek: "${cut(body.scenarioTitle, 200)}"
- Sytuacja wyjściowa: "${cut(body.scenarioDescription, 1000)}"

CHRONOLOGICZNA ŚCIEŻKA DZIAŁAŃ PODJĘTYCH PRZEZ RATOWNIKA
(oznaczenia [DECYZJA PRAWIDŁOWA]/[DECYZJA BŁĘDNA] pochodzą z klucza odpowiedzi symulacji):
${steps}

FAKTYCZNY WYNIK SYMULACJI: ${cut(body.outcome, 200)}

TWOJE ZADANIE:
Dokonaj samodzielnej, całkowicie obiektywnej oceny merytorycznej powyższych działań pod kątem standardów pierwszej pomocy przedmedycznej (ERC/BLS/ITLS). Przeanalizuj ciąg przyczynowo-skutkowy: które decyzje były wzorowe, które były błędami i do czego w rzeczywistości doprowadziły.
Twoja ocena musi być spójna z oznaczeniami kroków i z faktycznym wynikiem symulacji – nie opisuj sukcesu, jeśli symulacja zakończyła się powikłaniami lub porażką, i nie nazywaj błędem kroku oznaczonego jako prawidłowy. Jeśli ratownik popełnił błąd, ale go naprawił, doceń korektę i wyjaśnij, czym groził pierwotny błąd.

Zastosuj dokładnie poniższy przejrzysty układ Markdown:

### Co zostało zrobione prawidłowo
(Wskaż konkretne, dobre odruchy ratownika z powyższej listy)

### Błędy i zagrożenia dla poszkodowanego
(Wskaż konkretne pomyłki, wahania lub zaniechania oraz ich realne konsekwencje medyczne. Jeśli wszystkie decyzje były optymalne, podkreśl bezbłędne opanowanie procedur)

### Złota zasada ratownika
(Jedno mocne, kluczowe zdanie podsumowujące, co bezwzględnie zapamiętać z tego wypadku w prawdziwym życiu)
`;

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": Deno.env.get("GEMINI_API_KEY") ?? "",
        },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { temperature: 0.3, maxOutputTokens: 2500 },
        }),
      },
    );

    if (!res.ok) {
      console.error("Gemini:", res.status, await res.text());
      return json({ error: `Błąd Gemini (${res.status})` }, 502);
    }

    const data = await res.json();
    const feedback = data?.candidates?.[0]?.content?.parts?.[0]?.text;
    if (!feedback) return json({ error: "Pusta odpowiedź modelu" }, 502);

    return json({ feedback });
  } catch (e) {
    console.error(e);
    return json({ error: "Błąd funkcji" }, 500);
  }
});
