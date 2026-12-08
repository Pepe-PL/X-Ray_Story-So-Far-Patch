# X-Ray: Story So Far (AI Recap) – user patch dla KOReadera

[English](README.md)

[User patch KOReadera](https://github.com/koreader/koreader/wiki/User-patches), który dodaje do [wtyczki X-Ray](https://github.com/ultimatejimmy/xray.koplugin) **streszczenie fabuły przez AI do bieżącej strony, bez spoilerów**. Instaluje się go raz, nie zmienia żadnych plików wtyczki i działa dalej po jej aktualizacjach.

> Ten patch **nie jest oficjalną częścią wtyczki X-Ray** i jej autor go nie wspiera. Rozszerza wtyczkę o własny kod i teksty i tak jak ona jest objęty [licencją MIT](LICENSE).

Patch rozszerza świetną [wtyczkę X-Ray](https://github.com/ultimatejimmy/xray.koplugin) Jimmy'ego Pautza dla KOReadera.

## Co robi

- **Fabuła do tej pory (skrót AI)** w menu X-Ray, zaraz za *Obrazy i mapy*. Streszczenie opowiada fabułę do strony, na której jesteś, bez niczego z dalszych stron.
  - Powstaje z osi czasu X-Ray dla rozdziałów, które już skończyłeś, oraz z ostatnio przeczytanego tekstu. AI dostaje polecenie, żeby nie wychodzić poza ostatnie przeczytane słowo i nie korzystać z tego, co może wiedzieć o książce skądinąd.
  - Gdy książka nie ma danych X-Ray, streszczenie korzysta tylko z jej tekstu, a okno podpowiada, że po pobraniu danych X-Ray będzie pełniejsze.
  - Streszczenie jest zapisywane i używane ponownie, dopóki jesteś najwyżej 3 strony dalej. *Wygeneruj ponownie* tworzy nowe.
  - Streszczenia są pisane w języku odpowiedzi ustawionym w X-Ray.
- **Propozycja po przerwie.** Gdy otworzysz książkę albo wybudzisz czytnik z otwartą książką po co najmniej 3 dniach bez czytania, X-Ray zaproponuje streszczenie. Nic nie jest wysyłane do AI bez twojej zgody. Propozycja jest **domyślnie włączona**. Przy pierwszej okazji jednorazowy komunikat o tym informuje i pokazuje, gdzie to zmienić. W oknie powitalnym jest też przycisk *Nie pytaj więcej*.
- **Ustawienia** w *X-Ray → Ustawienia → Ustawienia zawartości i pobierania → Fabuła do tej pory (skrót AI)*, zaraz za *Kontekst serii* (nazwy pozycji zależą od języka wtyczki):
  - *Długość skrótu*: krótki (1 akapit), średni (3–4 akapity) albo szczegółowy (6–8 akapitów).
  - *Proponuj skrót po przerwie*: nigdy albo po 1, 3, 7 lub 14 dniach przerwy.
- Teksty we wszystkich 20 językach wtyczki X-Ray.

Każde streszczenie to **jedno zapytanie do API AI**, wysłane przez dostawcę i z kluczem ustawionym w X-Ray.

## Wymagania

- KOReader z obsługą user patchy dla wtyczek (`userpatch.registerPatchPluginFunc`). Obecne wersje ją mają. W starszych patch zapisuje ostrzeżenie w logu i nic nie robi.
- [Wtyczka X-Ray](https://github.com/ultimatejimmy/xray.koplugin) z ustawionym kluczem API AI. Sprawdzone z X-Ray 26.12.5-beta i co tydzień testowane z najnowszym kodem wtyczki (zob. [Zgodność](#zgodność-i-ograniczenia)).

## Instalacja

1. Pobierz [`2-xray-story-so-far.lua`](2-xray-story-so-far.lua) (na GitHubie: *Raw* → zapisz plik).
2. Skopiuj go do folderu `patches` w folderze KOReadera (jeśli go nie ma, utwórz go), na przykład:
   - Kindle: `koreader/patches/`
   - Kobo: `.adds/koreader/patches/`
   - PocketBook: `applications/koreader/patches/`
   - Android: `koreader/patches/` w pamięci wewnętrznej
3. Uruchom KOReadera ponownie.

Nie zmieniaj nazwy pliku. Początkowe `2-` sprawia, że KOReader uruchamia patch, gdy interfejs jest już gotowy.

## Wyłączanie

- Żeby wyłączyć propozycję po przerwie, ustaw *Proponuj skrót po przerwie* na *Nigdy (tylko z menu)*.
- Żeby wyłączyć cały patch, użyj w KOReaderze menu zarządzania patchami (*Tools → More tools → Patch management*; w polskiej wersji KOReadera nazwy są przetłumaczone) albo zmień nazwę pliku tak, żeby nie kończyła się na `.lua`. Żeby go usunąć, skasuj `2-xray-story-so-far.lua` z `koreader/patches/`. Potem uruchom KOReadera ponownie.

## Zapisywane dane

To te same klucze co w pierwotnej implementacji:

- Ostatnie streszczenie książki trafia do jej cache X-Ray (`plot_recap`). Książka bez cache X-Ray trzyma streszczenie w pamięci do zamknięcia. Patch nigdy nie tworzy pliku cache tylko dla streszczenia.
- `plot_recap_length`, `plot_recap_auto_days` i `plot_recap_notice_shown` w ustawieniach X-Ray (`koreader/settings/xray/settings.json`).
- `xray_last_read_time` w ustawieniach książki w KOReaderze (plik `.sdr`), żeby rozpoznać przerwę.

## Zgodność i ograniczenia

- **Patch zależy od wewnętrznych nazw w kodzie wtyczki X-Ray** (budowanie menu, obsługa AI, tłumaczenia i kilka funkcji pomocniczych). Zanim cokolwiek zmieni, sprawdza, czy wszystkie istnieją. Jeśli aktualizacja wtyczki którąś zmieni albo usunie, patch **bezpiecznie się wyłącza**: wtyczka działa normalnie, bez błędów, a w logu KOReadera (`crash.log`) pojawia się wpis zaczynający się od `X-Ray Story So Far patch:` z listą brakujących funkcji. Takie aktualizacje wykrywa też cotygodniowy test w tym repozytorium. Wtedy patch trzeba poprawić.
- Jeśli sama wtyczka X-Ray dostanie streszczenie fabuły (`showPlotRecap`), na przykład w przyszłej oficjalnej wersji, patch pozostaje nieaktywny i nie rusza wersji wtyczki. Tak samo jest z forkami, które mają już tę funkcję.
- Autor wtyczki planuje własne, opcjonalne przypomnienie o osi czasu po przerwie. Jeśli je włączysz, po powrocie do książki mogą się pojawić dwa okna. Wtedy ustaw *Proponuj skrót po przerwie* na *Nigdy (tylko z menu)*.
- Jeśli wtyczka nie ma pozycji *Obrazy i mapy* albo *Kontekst serii*, patch dopisuje swoje pozycje na końcu menu X-Ray, przed *O wtyczce*.
- Jeśli wtyczka kiedyś dostanie własne tłumaczenie któregoś z tekstów patcha, użyte zostanie tłumaczenie wtyczki.

## Rozwój

```sh
tools/fetch_upstream.sh                    # najnowsza wtyczka X-Ray do .upstream/
luajit tools/spec_runner.lua               # wszystkie testy (albo podaj jeden plik spec)
luacheck 2-xray-story-so-far.lua           # lint
python3 tools/embed_translations.py        # po zmianie translations/*.po
```

- `spec/patch_spec.lua` ładuje prawdziwą wtyczkę X-Ray razem z patchem przez zamockowane `userpatch.registerPatchPluginFunc`. Sprawdza dodane metody, to, że patch nakłada się tylko raz i wyłącza się, kiedy powinien, pozycje w menu, prompt `plot_recap` i nietknięte pozostałe prompty, tłumaczenia oraz handlery zdarzeń.
- `spec/plot_recap_spec.lua` testuje zachowanie streszczenia (kontekst bez spoilerów, cache, propozycja po przerwie, jednorazowy komunikat).
- Teksty są w `translations/*.po`, po jednym pliku na język. `tools/embed_translations.py` kopiuje je do pliku patcha, który musi pozostać jednym plikiem. CI zgłasza błąd, jeśli się rozjadą.
- GitHub Actions uruchamia lint i testy na LuaJIT z KOReadera przy każdym pushu i pull requeście oraz w każdy poniedziałek z najnowszą wersją wtyczki X-Ray.

## Licencja

[MIT](LICENSE). Copyright (c) 2026 Jimmy Pautz (wtyczka X-Ray, na której opiera się kod i teksty patcha) oraz (c) 2026 Pepe-PL.
