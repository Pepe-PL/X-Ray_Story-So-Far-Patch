<div align="center">

# 📖 X-Ray: Story So Far

### Streszczenie fabuły przez AI do bieżącej strony, bez spoilerów, dla wtyczki X-Ray w KOReaderze

[![Testy](https://img.shields.io/github/actions/workflow/status/Pepe-PL/X-Ray_Story-So-Far-Patch/tests.yml?branch=main&style=flat-square&label=testy&logo=githubactions&logoColor=white)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/actions/workflows/tests.yml)
[![Licencja: MIT](https://img.shields.io/badge/licencja-MIT-blue?style=flat-square)](LICENSE)
[![User patch KOReadera](https://img.shields.io/badge/KOReader-user%20patch-8a5a44?style=flat-square)](https://github.com/koreader/koreader/wiki/User-patches)
[![Wtyczka X-Ray](https://img.shields.io/badge/X--Ray-26.12.5--beta-orange?style=flat-square)](https://github.com/ultimatejimmy/xray.koplugin)
[![Lua](https://img.shields.io/badge/Lua-LuaJIT-2C2D72?style=flat-square&logo=lua&logoColor=white)](2-xray-story-so-far.lua)
[![Języki](https://img.shields.io/badge/języki-20-brightgreen?style=flat-square)](translations)
[![Najnowsze wydanie](https://img.shields.io/github/v/release/Pepe-PL/X-Ray_Story-So-Far-Patch?style=flat-square&label=wydanie)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest)

[![Pobierz patch](https://img.shields.io/badge/⬇_Pobierz-2--xray--story--so--far.lua-2ea44f?style=for-the-badge)](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest/download/2-xray-story-so-far.lua)

[English](README.md) · **Polski**

[Funkcje](#-funkcje) · [Instalacja](#-instalacja) · [Ustawienia](#️-ustawienia) · [FAQ](#-faq) · [Zgodność](#-zgodność-i-ograniczenia) · [Rozwój](#-rozwój)

</div>

---

Jednoplikowy [user patch KOReadera](https://github.com/koreader/koreader/wiki/User-patches), który dodaje do [wtyczki X-Ray](https://github.com/ultimatejimmy/xray.koplugin) funkcję **Fabuła do tej pory (skrót AI)**. Wracasz do książki po tygodniu? Jedno dotknięcie i dostajesz streszczenie wszystkiego do strony, na której jesteś, i niczego dalej.

Instaluje się go raz. Nie zmienia żadnych plików wtyczki i działa dalej po jej aktualizacjach.

> [!NOTE]
> Ten patch **nie jest oficjalną częścią wtyczki X-Ray** i jej autor go nie wspiera. Rozszerza świetną [wtyczkę X-Ray](https://github.com/ultimatejimmy/xray.koplugin) Jimmy'ego Pautza o własny kod i teksty i tak jak ona jest objęty [licencją MIT](LICENSE).

## ✨ Funkcje

| | |
|---|---|
| 🛡️ **Bez spoilerów** | AI dostaje tylko to, co już przeczytałeś, i polecenie, żeby nie wychodzić poza ostatnie przeczytane słowo ani nie korzystać z tego, co może wiedzieć o książce skądinąd. |
| 🧭 **Na danych X-Ray** | Oś czasu X-Ray dla rozdziałów, które już skończyłeś, i ostatnio przeczytany tekst. Bez danych X-Ray streszczenie korzysta z samego tekstu książki. |
| 👋 **Propozycja po przerwie** | Otwórz książkę (albo wybudź czytnik) po co najmniej 3 dniach przerwy, a X-Ray zaproponuje streszczenie. Nic nie jest wysyłane do AI bez twojej zgody. |
| 💾 **Zapamiętywane** | Streszczenie jest używane ponownie, dopóki jesteś najwyżej 3 strony dalej. *Wygeneruj ponownie* tworzy nowe. |
| 📏 **Trzy długości** | Krótki (1 akapit), średni (3–4 akapity) albo szczegółowy (6–8 akapitów). |
| 🌍 **20 języków** | Menu i okna są przetłumaczone na wszystkie języki wtyczki X-Ray, a streszczenie powstaje w języku odpowiedzi ustawionym w X-Ray. |
| 🔒 **Bezpieczny** | Jeśli wtyczka zmieni się w nieoczekiwany sposób, patch usuwa się z drogi, zamiast cokolwiek psuć. |

Każde streszczenie to **jedno zapytanie do API AI**, wysłane przez dostawcę i z kluczem ustawionym już w X-Ray.

### Jak powstaje streszczenie

```mermaid
flowchart LR
    T["🧭 Oś czasu X-Ray<br/>skończone rozdziały"] --> AI{{"🤖 AI<br/>zasady anty-spoilerowe"}}
    R["📄 Ostatni tekst<br/>kończy się na twojej stronie"] --> AI
    AI --> S["📖 Fabuła do tej pory<br/>nic poza twoją stroną"]
```

## 📦 Instalacja

**Wymagania:**
- KOReader z obsługą user patchy dla wtyczek (`userpatch.registerPatchPluginFunc`; obecne wersje ją mają);
- [wtyczka X-Ray](https://github.com/ultimatejimmy/xray.koplugin) z ustawionym kluczem API AI.

1. **Pobierz** [`2-xray-story-so-far.lua`](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest/download/2-xray-story-so-far.lua) z [najnowszego wydania](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/releases/latest). W wydaniu jest też ZIP z plikami README i licencją.
2. **Skopiuj** go do folderu `patches` w folderze KOReadera. Jeśli go nie ma, utwórz go.

   | Urządzenie | Folder |
   |---|---|
   | Kindle | `koreader/patches/` |
   | Kobo | `.adds/koreader/patches/` |
   | PocketBook | `applications/koreader/patches/` |
   | Android | `koreader/patches/` w pamięci wewnętrznej |

3. **Uruchom** KOReadera ponownie. Streszczenie jest teraz w menu X-Ray, zaraz za *Obrazy i mapy*.

> [!TIP]
> Nie zmieniaj nazwy pliku. Początkowe `2-` sprawia, że KOReader uruchamia patch, gdy jego interfejs jest już gotowy.

## ⚙️ Ustawienia

Znajdziesz je w **X-Ray → Ustawienia → Ustawienia zawartości i pobierania → Fabuła do tej pory (skrót AI)**, zaraz za *Kontekst serii*.

| Ustawienie | Opcje | Domyślnie |
|---|---|---|
| Długość skrótu | Krótki · Średni · Szczegółowy | Średni |
| Proponuj skrót po przerwie | Nigdy (tylko z menu) · 1 · 3 · 7 · 14 dni | 3 dni |

Propozycja po przerwie jest **domyślnie włączona**. Przy pierwszej okazji jednorazowy komunikat o tym informuje i prowadzi do ustawienia. W oknie powitalnym jest też przycisk *Nie pytaj więcej*.

### Wyłączanie

- **Tylko propozycja po przerwie:** ustaw *Proponuj skrót po przerwie* na *Nigdy (tylko z menu)*.
- **Cały patch:** użyj w KOReaderze menu zarządzania patchami (*Tools → More tools → Patch management*; w polskiej wersji KOReadera nazwy są przetłumaczone) albo zmień nazwę pliku tak, żeby nie kończyła się na `.lua`. Żeby odinstalować, skasuj `2-xray-story-so-far.lua`. Potem uruchom KOReadera ponownie.

## ❓ FAQ

<details>
<summary><b>Czy cała książka trafia do AI?</b></summary>

Nie. Zapytanie zawiera wpisy osi czasu X-Ray dla skończonych rozdziałów i najwyżej 40 000 ostatnio przeczytanych znaków (60 000, gdy książka nie ma danych X-Ray). Nic za bieżącą stroną nigdy nie jest wysyłane, a wysyłka następuje dopiero wtedy, gdy poprosisz o streszczenie albo przyjmiesz propozycję.
</details>

<details>
<summary><b>Ile to kosztuje?</b></summary>

Jedno zapytanie API na streszczenie, rozliczane przez dostawcę AI jak każde inne zapytanie X-Ray. Ponowne otwarcie streszczenia, które już masz, nic nie kosztuje, o ile od jego powstania przesunąłeś się najwyżej o 3 strony.
</details>

<details>
<summary><b>Czy może zepsuć X-Ray?</b></summary>

Zanim cokolwiek zmieni, patch sprawdza, czy wszystko, czego potrzebuje, istnieje, a jego własny kod jest zabezpieczony przed błędami. Jeśli aktualizacja wtyczki zmieni coś, na czym patch polega, wyłączy się on, a X-Ray będzie działać normalnie. Zob. [Zgodność](#-zgodność-i-ograniczenia).
</details>

<details>
<summary><b>Skąd wiem, że patch działa?</b></summary>

W menu X-Ray pojawia się *Fabuła do tej pory (skrót AI)*. W logu KOReadera (`crash.log`) jest też wpis zaczynający się od `X-Ray Story So Far patch:`, który mówi, że patch został nałożony albo dlaczego pozostał nieaktywny.
</details>

<details>
<summary><b>Co, jeśli X-Ray dostanie kiedyś własne streszczenie?</b></summary>

Jeśli wtyczka dostanie własne streszczenie fabuły (`showPlotRecap`), patch pozostaje nieaktywny i nie rusza wersji wtyczki. Tak samo jest z forkami, które mają już tę funkcję.
</details>

<details>
<summary><b>Jakie dane zapisuje?</b></summary>

To te same klucze co w pierwotnej implementacji:

- `plot_recap` w cache X-Ray książki. Książka bez cache X-Ray trzyma streszczenie w pamięci do zamknięcia, a patch nigdy nie tworzy pliku cache tylko dla streszczenia.
- `plot_recap_length`, `plot_recap_auto_days` i `plot_recap_notice_shown` w ustawieniach X-Ray (`koreader/settings/xray/settings.json`).
- `xray_last_read_time` w ustawieniach książki w KOReaderze (plik `.sdr`), żeby rozpoznać przerwę.
</details>

## 🧩 Zgodność i ograniczenia

> [!IMPORTANT]
> **Patch zależy od wewnętrznych nazw w kodzie wtyczki X-Ray** (budowanie menu, obsługa AI, tłumaczenia i kilka funkcji pomocniczych). Jeśli aktualizacja wtyczki którąś zmieni albo usunie, patch **bezpiecznie się wyłącza**: bez błędów, X-Ray działa normalnie, a `crash.log` podaje, czego brakuje. Takie aktualizacje wykrywa też [cotygodniowy test](https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch/actions/workflows/tests.yml). Wtedy patch trzeba poprawić.

- Sprawdzone z **X-Ray 26.12.5-beta** i testowane w każdy poniedziałek z najnowszym kodem wtyczki.
- Autor wtyczki planuje własne, opcjonalne przypomnienie o osi czasu po przerwie. Jeśli je włączysz, po powrocie do książki mogą się pojawić dwa okna. Wtedy ustaw *Proponuj skrót po przerwie* na *Nigdy (tylko z menu)*.
- Jeśli wtyczka nie ma pozycji *Obrazy i mapy* albo *Kontekst serii*, patch dopisuje swoje pozycje na końcu menu X-Ray, przed *O wtyczce*.
- Jeśli wtyczka kiedyś dostanie własne tłumaczenie któregoś z tekstów patcha, użyte zostanie tłumaczenie wtyczki.

## 🛠 Rozwój

<details>
<summary><b>Uruchamianie testów i lintera</b></summary>

```sh
tools/fetch_upstream.sh                    # najnowsza wtyczka X-Ray do .upstream/
luajit tools/spec_runner.lua               # wszystkie testy (albo podaj jeden plik spec)
luacheck 2-xray-story-so-far.lua           # lint
python3 tools/embed_translations.py        # po zmianie translations/*.po
```

| Ścieżka | Co to jest |
|---|---|
| `2-xray-story-so-far.lua` | Patch: jeden plik, na urządzeniu nic więcej nie trzeba |
| `translations/*.po` | Teksty patcha, po jednym pliku na język; `tools/embed_translations.py` wkleja je do patcha |
| `spec/patch_spec.lua` | Ładuje prawdziwą wtyczkę X-Ray razem z patchem przez zamockowane `userpatch.registerPatchPluginFunc`: metody, jednokrotne nałożenie, wyłączanie się, menu, prompt, tłumaczenia, handlery zdarzeń |
| `spec/plot_recap_spec.lua` | Zachowanie streszczenia: kontekst bez spoilerów, cache, propozycja po przerwie, jednorazowy komunikat |
| `.github/workflows/tests.yml` | Lint i testy na LuaJIT z KOReadera przy każdym pushu i pull requeście oraz w każdy poniedziałek z najnowszą wtyczką X-Ray |

</details>

<details>
<summary><b>Jak patch podpina się pod X-Ray</b></summary>

```mermaid
flowchart TD
    K["Start KOReadera<br/>patches/2-xray-story-so-far.lua"] --> R["userpatch.registerPatchPluginFunc('xray')"]
    R --> O["Otwarcie książki, powstaje instancja X-Ray"]
    O --> C{"Są wszystkie potrzebne<br/>funkcje wtyczki?<br/>Brak showPlotRecap?"}
    C -- nie --> X["Ostrzeżenie w logu, bez zmian"]
    C -- tak --> P["Dodanie metod streszczenia<br/>Opakowanie menu, ReaderReady, Suspend,<br/>Resume, SaveSettings<br/>Rozszerzenie createPrompt i Localization.t"]
```

</details>

## 📜 Licencja

[MIT](LICENSE). Copyright © 2026 Jimmy Pautz (wtyczka X-Ray, na której opiera się kod i teksty patcha) oraz © 2026 Pepe-PL.

<div align="center">
<sub>Dla czytelników, którzy wracają do książki i zastanawiają się: <i>„chwila, kto to w ogóle był?”</i> 📚</sub>
</div>
