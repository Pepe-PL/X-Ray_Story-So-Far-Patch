--[[
    2-xray-story-so-far.lua
    KOReader user patch: "Story So Far (AI Recap)" for the X-Ray plugin.

    Adds a spoiler-free AI recap of the plot up to the current page to the
    X-Ray plugin by Jimmy Pautz (https://github.com/ultimatejimmy/xray.koplugin),
    without changing the plugin's files, so it survives plugin updates.

    This patch is NOT an official part of the X-Ray plugin. Like the plugin,
    it is released under the MIT License (see LICENSE in the patch repository):
      Copyright (c) 2026 Jimmy Pautz
      Copyright (c) 2026 Pepe-PL
    https://github.com/Pepe-PL/X-Ray_Story-So-Far-Patch

    Install: copy this file to koreader/patches/ and restart KOReader.
    Disable: delete the file, or rename it so it no longer ends in ".lua".

    How it works:
      * userpatch.registerPatchPluginFunc("xray", ...) runs patchXRay() each
        time the X-Ray plugin is instantiated (once per opened book).
      * The recap methods are copied onto the plugin class (only those the
        class does not have yet), the ReaderReady/Suspend/Resume/SaveSettings
        handlers and the X-Ray menu builder are wrapped, and
        AIHelper.createPrompt and Localization.t learn the recap prompt and
        texts.
      * Before changing anything the patch checks that every plugin function
        it relies on exists. If one is missing (the plugin changed), it logs
        a warning and leaves the plugin untouched.
      * If the plugin already has showPlotRecap (a fork with the feature, or
        a future official version), the patch does nothing.

    Stored data (the same as the original fork implementation):
      * book_data.plot_recap in the book's X-Ray cache (a book without an
        X-Ray cache keeps the recap in memory only);
      * plot_recap_length, plot_recap_auto_days and plot_recap_notice_shown
        in the X-Ray settings;
      * xray_last_read_time in the book's KOReader settings (sidecar).
--]]

local PATCH_VERSION = "1.0.0"
local PATCH_FLAG = "__xray_story_so_far_patch"

local logger_ok, logger = pcall(require, "logger")
if not logger_ok or type(logger) ~= "table" then
    logger = { info = function() end, warn = function() end, dbg = function() end }
end

local function logWarn(...) logger.warn("X-Ray Story So Far patch:", ...) end
local function logInfo(...) logger.info("X-Ray Story So Far patch:", ...) end

local Patch = { VERSION = PATCH_VERSION }

-- ── AI prompt ───────────────────────────────────────────────────────────────
-- Five %s placeholders, in order: title, author, length, events, story text.
-- The literal "\n\n" sequences are meant for the AI: they describe how the
-- JSON string separates paragraphs (the reply is unescaped on display).

Patch.PROMPT_TEMPLATE = [[Book: %s
Author: %s

TASK:
The reader is returning to this book after a break. Write a recap of everything that has happened in the story UP TO the reader's current position, so they can pick up reading again with confidence.

SOURCES (use ONLY these two):
1. CHAPTER EVENTS SO FAR: verified summaries of the chapters the reader has already finished.
2. STORY TEXT: the raw text the reader read most recently. Its LAST WORD is exactly where the reader stopped.

WRITING RULES:
- SYNTHESIZE. Retell the story in your own words as one flowing narrative. Do NOT copy sentences from the story text and do NOT just list the chapter events one by one. Condense the story text to its plot-relevant essence.
- Cover the main plot threads, the key characters (by name) and their goals or relationships, and any open questions or tension.
- Finish with one or two sentences describing exactly where the story stands at the moment the reader stopped.
- Length: %s
- Plain prose only. Separate paragraphs with \n\n. No markdown, no headings, no bullet points, no chapter numbers.

STRICT ANTI-SPOILER RULES:
- Nothing after the last word of STORY TEXT may appear in the recap: no later events, deaths, twists, revealed identities, or outcomes, not even as hints or foreshadowing.
- Do NOT use any outside knowledge of this book, its sequels, or adaptations, even if you recognize it. If the sources do not say it, leave it out.

CHAPTER EVENTS SO FAR:
%s

STORY TEXT (ends at the reader's current position):
%s

REQUIRED JSON FORMAT:
{
  "recap": "The full recap text, with paragraphs separated by \n\n."
}]]

Patch.ANTHOLOGY_NOTE = "\n\nANTHOLOGY / SHORT STORY COLLECTION:\nThis book is a collection of separate stories. Recap ONLY the story titled \"%s\". Do not mention or merge in the other stories of the collection."

-- ── Translations ────────────────────────────────────────────────────────────
-- Generated from translations/*.po by tools/embed_translations.py.
-- Edit the .po files and run the tool instead of editing this table by hand.

-- BEGIN GENERATED TRANSLATIONS
Patch.TRANSLATIONS = {
    ["en"] = {
        menu_plot_recap = "Story So Far (AI Recap)",
        menu_plot_recap_settings = "Story So Far (AI Recap)",
        plot_recap_auto_about = "When you open a book (or wake your device) after not reading it for a while, X-Ray offers a short AI recap of the story up to where you stopped.\n\nNothing is sent to the AI unless you accept. Each recap uses [B]one[/B] AI API call.",
        plot_recap_auto_after_1_day = "After 1 day away",
        plot_recap_auto_after_days = "After %d days away",
        plot_recap_auto_notice = "When you return to a book after a break of %d days or more, X-Ray offers a short AI recap of the story so far. Nothing is sent to the AI unless you accept.\n\nTo change this or turn it off, go to:\n%s",
        plot_recap_auto_notice_change = "Change setting",
        plot_recap_auto_off = "Never (menu only)",
        plot_recap_auto_title = "Offer Recap After a Break",
        plot_recap_generating = "Writing the story so far…",
        plot_recap_length_about = "Controls how long the AI plot recap is. Longer recaps cover more side plots but take a bit longer to generate.",
        plot_recap_length_long = "Detailed (6-8 paragraphs)",
        plot_recap_length_medium = "Medium (3-4 paragraphs)",
        plot_recap_length_short = "Short (1 paragraph)",
        plot_recap_length_title = "Recap Length",
        plot_recap_no_text = "Could not read any text from this book to summarize.",
        plot_recap_offer_disable = "Don't ask again",
        plot_recap_offer_no = "No thanks",
        plot_recap_offer_text = "You haven't read this book for %d days. Want a quick recap of the story so far?",
        plot_recap_offer_title = "Welcome back!",
        plot_recap_offer_yes = "Show recap",
        plot_recap_position = "Up to page %d of %d",
        plot_recap_position_short = "Up to page %d",
        plot_recap_regenerate = "Regenerate",
        plot_recap_text_only_note = "Tip: fetch X-Ray data for this book to give the recap the full chapter timeline, not just the most recent pages.",
        plot_recap_title = "Story So Far",
        plot_recap_too_early = "You have only just started this book. There is nothing to recap yet.",
    },
    ["ar"] = {
        menu_plot_recap = "القصة حتى الآن (ملخص بالذكاء الاصطناعي)",
        menu_plot_recap_settings = "القصة حتى الآن (ملخص بالذكاء الاصطناعي)",
        plot_recap_auto_about = "عند فتح كتاب (أو إيقاظ جهازك) بعد انقطاع طويل عن القراءة، يعرض X-Ray ملخصاً قصيراً بالذكاء الاصطناعي للقصة حتى الموضع الذي توقفت عنده.\n\nلا يُرسل أي شيء إلى الذكاء الاصطناعي دون موافقتك. يستخدم كل ملخص [B]طلباً واحداً[/B] لواجهة API الذكاء الاصطناعي.",
        plot_recap_auto_after_1_day = "بعد انقطاع يوم واحد",
        plot_recap_auto_after_days = "بعد انقطاع %d أيام",
        plot_recap_auto_notice = "عندما تعود إلى كتاب بعد انقطاع لمدة %d أيام أو أكثر، يعرض X-Ray ملخصاً قصيراً بالذكاء الاصطناعي للقصة حتى الآن. لا يُرسل أي شيء إلى الذكاء الاصطناعي دون موافقتك.\n\nلتغيير ذلك أو إيقافه، انتقل إلى:\n%s",
        plot_recap_auto_notice_change = "تغيير الإعداد",
        plot_recap_auto_off = "أبداً (من القائمة فقط)",
        plot_recap_auto_title = "عرض ملخص بعد الانقطاع",
        plot_recap_generating = "جارٍ كتابة القصة حتى الآن…",
        plot_recap_length_about = "يتحكم في طول ملخص الذكاء الاصطناعي. تغطي الملخصات الأطول المزيد من الحبكات الجانبية لكنها تستغرق وقتاً أطول قليلاً.",
        plot_recap_length_long = "مفصّل (6-8 فقرات)",
        plot_recap_length_medium = "متوسط (3-4 فقرات)",
        plot_recap_length_short = "قصير (فقرة واحدة)",
        plot_recap_length_title = "طول الملخص",
        plot_recap_no_text = "تعذّرت قراءة أي نص من هذا الكتاب لتلخيصه.",
        plot_recap_offer_disable = "لا تسألني مجدداً",
        plot_recap_offer_no = "لا، شكراً",
        plot_recap_offer_text = "لم تقرأ هذا الكتاب منذ %d أيام. هل تريد ملخصاً سريعاً للقصة حتى الآن؟",
        plot_recap_offer_title = "مرحباً بعودتك!",
        plot_recap_offer_yes = "عرض الملخص",
        plot_recap_position = "حتى الصفحة %d من %d",
        plot_recap_position_short = "حتى الصفحة %d",
        plot_recap_regenerate = "إعادة الإنشاء",
        plot_recap_text_only_note = "نصيحة: اجلب بيانات X-Ray لهذا الكتاب ليستخدم الملخص الخط الزمني الكامل للفصول، وليس الصفحات الأخيرة فقط.",
        plot_recap_title = "القصة حتى الآن",
        plot_recap_too_early = "لقد بدأت هذا الكتاب للتو. لا يوجد ما يُلخّص بعد.",
    },
    ["cs"] = {
        menu_plot_recap = "Děj dosud (shrnutí AI)",
        menu_plot_recap_settings = "Děj dosud (shrnutí AI)",
        plot_recap_auto_about = "Když otevřete knihu (nebo probudíte čtečku) po delší pauze ve čtení, X-Ray nabídne krátké shrnutí děje pomocí AI až do místa, kde jste skončili.\n\nBez vašeho souhlasu se nic neodesílá. Každé shrnutí spotřebuje [B]jedno[/B] volání AI API.",
        plot_recap_auto_after_1_day = "Po 1 dni pauzy",
        plot_recap_auto_after_days = "Po %d dnech pauzy",
        plot_recap_auto_notice = "Když se ke knize vrátíte po pauze %d a více dní, X-Ray nabídne krátké shrnutí dosavadního děje pomocí AI. Bez vašeho souhlasu se nic neodesílá.\n\nZměnit nebo vypnout to můžete v:\n%s",
        plot_recap_auto_notice_change = "Změnit nastavení",
        plot_recap_auto_off = "Nikdy (jen z nabídky)",
        plot_recap_auto_title = "Nabídnout shrnutí po pauze",
        plot_recap_generating = "Píšu shrnutí dosavadního děje…",
        plot_recap_length_about = "Určuje délku shrnutí AI. Delší shrnutí pokryjí více vedlejších linií, ale generují se o něco déle.",
        plot_recap_length_long = "Podrobné (6-8 odstavců)",
        plot_recap_length_medium = "Střední (3-4 odstavce)",
        plot_recap_length_short = "Krátké (1 odstavec)",
        plot_recap_length_title = "Délka shrnutí",
        plot_recap_no_text = "Z této knihy se nepodařilo načíst žádný text ke shrnutí.",
        plot_recap_offer_disable = "Už se neptat",
        plot_recap_offer_no = "Ne, děkuji",
        plot_recap_offer_text = "Tuto knihu jste nečetli %d dní. Chcete krátké shrnutí dosavadního děje?",
        plot_recap_offer_title = "Vítejte zpět!",
        plot_recap_offer_yes = "Zobrazit shrnutí",
        plot_recap_position = "Do strany %d z %d",
        plot_recap_position_short = "Do strany %d",
        plot_recap_regenerate = "Vygenerovat znovu",
        plot_recap_text_only_note = "Tip: stáhněte data X-Ray pro tuto knihu, aby shrnutí využilo celou časovou osu kapitol, nejen naposledy přečtené strany.",
        plot_recap_title = "Děj dosud",
        plot_recap_too_early = "Tuto knihu jste teprve začali číst. Zatím není co shrnovat.",
    },
    ["de"] = {
        menu_plot_recap = "Bisherige Handlung (KI-Rückblick)",
        menu_plot_recap_settings = "Bisherige Handlung (KI-Rückblick)",
        plot_recap_auto_about = "Wenn du ein Buch nach längerer Lesepause öffnest (oder dein Gerät aufweckst), bietet X-Ray eine kurze KI-Zusammenfassung der Handlung bis zu deiner Stelle an.\n\nEs wird nichts an die KI gesendet, solange du nicht zustimmst. Jeder Rückblick verbraucht [B]einen[/B] KI-API-Aufruf.",
        plot_recap_auto_after_1_day = "Nach 1 Tag Pause",
        plot_recap_auto_after_days = "Nach %d Tagen Pause",
        plot_recap_auto_notice = "Wenn du nach einer Pause von mindestens %d Tagen zu einem Buch zurückkehrst, bietet X-Ray einen kurzen KI-Rückblick auf die bisherige Handlung an. Es wird nichts an die KI gesendet, solange du nicht zustimmst.\n\nÄndern oder ausschalten kannst du das unter:\n%s",
        plot_recap_auto_notice_change = "Einstellung ändern",
        plot_recap_auto_off = "Nie (nur über das Menü)",
        plot_recap_auto_title = "Rückblick nach Pause anbieten",
        plot_recap_generating = "Die bisherige Handlung wird zusammengefasst…",
        plot_recap_length_about = "Legt fest, wie lang der KI-Rückblick ist. Längere Rückblicke decken mehr Nebenhandlungen ab, brauchen aber etwas länger.",
        plot_recap_length_long = "Ausführlich (6-8 Absätze)",
        plot_recap_length_medium = "Mittel (3-4 Absätze)",
        plot_recap_length_short = "Kurz (1 Absatz)",
        plot_recap_length_title = "Länge des Rückblicks",
        plot_recap_no_text = "Aus diesem Buch konnte kein Text zum Zusammenfassen gelesen werden.",
        plot_recap_offer_disable = "Nicht mehr fragen",
        plot_recap_offer_no = "Nein danke",
        plot_recap_offer_text = "Du hast dieses Buch seit %d Tagen nicht gelesen. Möchtest du einen kurzen Rückblick auf die bisherige Handlung?",
        plot_recap_offer_title = "Willkommen zurück!",
        plot_recap_offer_yes = "Rückblick anzeigen",
        plot_recap_position = "Bis Seite %d von %d",
        plot_recap_position_short = "Bis Seite %d",
        plot_recap_regenerate = "Neu erstellen",
        plot_recap_text_only_note = "Tipp: Lade die X-Ray-Daten für dieses Buch, damit der Rückblick die komplette Kapitel-Zeitleiste nutzt und nicht nur die zuletzt gelesenen Seiten.",
        plot_recap_title = "Bisherige Handlung",
        plot_recap_too_early = "Du hast gerade erst mit diesem Buch begonnen. Es gibt noch nichts zusammenzufassen.",
    },
    ["es"] = {
        menu_plot_recap = "La historia hasta ahora (resumen IA)",
        menu_plot_recap_settings = "La historia hasta ahora (resumen IA)",
        plot_recap_auto_about = "Cuando abras un libro (o despiertes el dispositivo) tras una pausa larga, X-Ray te ofrecerá un breve resumen con IA de la historia hasta donde lo dejaste.\n\nNo se envía nada a la IA a menos que aceptes. Cada resumen usa [B]una[/B] llamada a la API de IA.",
        plot_recap_auto_after_1_day = "Tras 1 día sin leer",
        plot_recap_auto_after_days = "Tras %d días sin leer",
        plot_recap_auto_notice = "Cuando vuelvas a un libro tras una pausa de %d días o más, X-Ray te ofrecerá un breve resumen con IA de la historia hasta ahora. No se envía nada a la IA a menos que aceptes.\n\nPara cambiarlo o desactivarlo, ve a:\n%s",
        plot_recap_auto_notice_change = "Cambiar ajuste",
        plot_recap_auto_off = "Nunca (solo desde el menú)",
        plot_recap_auto_title = "Ofrecer resumen tras una pausa",
        plot_recap_generating = "Escribiendo la historia hasta ahora…",
        plot_recap_length_about = "Controla la longitud del resumen con IA. Los resúmenes más largos cubren más subtramas, pero tardan un poco más en generarse.",
        plot_recap_length_long = "Detallado (6-8 párrafos)",
        plot_recap_length_medium = "Medio (3-4 párrafos)",
        plot_recap_length_short = "Corto (1 párrafo)",
        plot_recap_length_title = "Longitud del resumen",
        plot_recap_no_text = "No se pudo leer texto de este libro para resumirlo.",
        plot_recap_offer_disable = "No volver a preguntar",
        plot_recap_offer_no = "No, gracias",
        plot_recap_offer_text = "No has leído este libro desde hace %d días. ¿Quieres un breve resumen de la historia hasta ahora?",
        plot_recap_offer_title = "¡Bienvenido de nuevo!",
        plot_recap_offer_yes = "Mostrar resumen",
        plot_recap_position = "Hasta la página %d de %d",
        plot_recap_position_short = "Hasta la página %d",
        plot_recap_regenerate = "Regenerar",
        plot_recap_text_only_note = "Consejo: obtén los datos de X-Ray de este libro para que el resumen use la cronología completa de capítulos y no solo las páginas más recientes.",
        plot_recap_title = "La historia hasta ahora",
        plot_recap_too_early = "Acabas de empezar este libro. Todavía no hay nada que resumir.",
    },
    ["fr"] = {
        menu_plot_recap = "L'histoire jusqu'ici (résumé IA)",
        menu_plot_recap_settings = "L'histoire jusqu'ici (résumé IA)",
        plot_recap_auto_about = "Lorsque vous ouvrez un livre (ou réveillez votre liseuse) après une longue pause, X-Ray propose un court résumé IA de l'histoire jusqu'à l'endroit où vous vous êtes arrêté.\n\nRien n'est envoyé à l'IA sans votre accord. Chaque résumé utilise [B]un[/B] appel à l'API IA.",
        plot_recap_auto_after_1_day = "Après 1 jour d'absence",
        plot_recap_auto_after_days = "Après %d jours d'absence",
        plot_recap_auto_notice = "Lorsque vous revenez à un livre après une pause d'au moins %d jours, X-Ray propose un court résumé IA de l'histoire jusqu'ici. Rien n'est envoyé à l'IA sans votre accord.\n\nPour modifier ou désactiver cette option, allez dans :\n%s",
        plot_recap_auto_notice_change = "Modifier le réglage",
        plot_recap_auto_off = "Jamais (menu uniquement)",
        plot_recap_auto_title = "Proposer un résumé après une pause",
        plot_recap_generating = "Rédaction du résumé de l'histoire…",
        plot_recap_length_about = "Définit la longueur du résumé IA. Les résumés plus longs couvrent davantage d'intrigues secondaires mais prennent un peu plus de temps.",
        plot_recap_length_long = "Détaillé (6-8 paragraphes)",
        plot_recap_length_medium = "Moyen (3-4 paragraphes)",
        plot_recap_length_short = "Court (1 paragraphe)",
        plot_recap_length_title = "Longueur du résumé",
        plot_recap_no_text = "Impossible de lire le texte de ce livre pour le résumer.",
        plot_recap_offer_disable = "Ne plus demander",
        plot_recap_offer_no = "Non merci",
        plot_recap_offer_text = "Vous n'avez pas lu ce livre depuis %d jours. Voulez-vous un court résumé de l'histoire jusqu'ici ?",
        plot_recap_offer_title = "Bon retour !",
        plot_recap_offer_yes = "Afficher le résumé",
        plot_recap_position = "Jusqu'à la page %d sur %d",
        plot_recap_position_short = "Jusqu'à la page %d",
        plot_recap_regenerate = "Régénérer",
        plot_recap_text_only_note = "Astuce : récupérez les données X-Ray de ce livre pour que le résumé utilise toute la chronologie des chapitres, et pas seulement les dernières pages lues.",
        plot_recap_title = "L'histoire jusqu'ici",
        plot_recap_too_early = "Vous venez à peine de commencer ce livre. Il n'y a encore rien à résumer.",
    },
    ["hu"] = {
        menu_plot_recap = "A történet eddig (MI-összefoglaló)",
        menu_plot_recap_settings = "A történet eddig (MI-összefoglaló)",
        plot_recap_auto_about = "Ha hosszabb olvasási szünet után nyitsz meg egy könyvet (vagy ébreszted fel az eszközt), az X-Ray felajánl egy rövid MI-összefoglalót a történetről addig, ahol abbahagytad.\n\nSemmi sem kerül elküldésre az MI-nek a beleegyezésed nélkül. Minden összefoglaló [B]egy[/B] MI API-hívást használ.",
        plot_recap_auto_after_1_day = "1 nap szünet után",
        plot_recap_auto_after_days = "%d nap szünet után",
        plot_recap_auto_notice = "Ha legalább %d napos szünet után térsz vissza egy könyvhöz, az X-Ray felajánl egy rövid MI-összefoglalót az eddigi történetről. Semmi sem kerül elküldésre az MI-nek a beleegyezésed nélkül.\n\nEzt itt módosíthatod vagy kapcsolhatod ki:\n%s",
        plot_recap_auto_notice_change = "Beállítás módosítása",
        plot_recap_auto_off = "Soha (csak a menüből)",
        plot_recap_auto_title = "Összefoglaló felajánlása szünet után",
        plot_recap_generating = "Az eddigi történet összefoglalása…",
        plot_recap_length_about = "Meghatározza az MI-összefoglaló hosszát. A hosszabb összefoglalók több mellékszálat fednek le, de kicsit tovább tart az elkészítésük.",
        plot_recap_length_long = "Részletes (6-8 bekezdés)",
        plot_recap_length_medium = "Közepes (3-4 bekezdés)",
        plot_recap_length_short = "Rövid (1 bekezdés)",
        plot_recap_length_title = "Összefoglaló hossza",
        plot_recap_no_text = "Nem sikerült szöveget beolvasni ebből a könyvből az összefoglaláshoz.",
        plot_recap_offer_disable = "Ne kérdezze újra",
        plot_recap_offer_no = "Köszönöm, nem",
        plot_recap_offer_text = "%d napja nem olvastad ezt a könyvet. Szeretnél egy rövid összefoglalót az eddigi történetről?",
        plot_recap_offer_title = "Üdv újra!",
        plot_recap_offer_yes = "Összefoglaló megjelenítése",
        plot_recap_position = "A(z) %d. oldalig (összesen %d)",
        plot_recap_position_short = "A(z) %d. oldalig",
        plot_recap_regenerate = "Újragenerálás",
        plot_recap_text_only_note = "Tipp: töltsd le az X-Ray adatokat ehhez a könyvhöz, hogy az összefoglaló a fejezetek teljes idővonalát használja, ne csak a legutóbb olvasott oldalakat.",
        plot_recap_title = "A történet eddig",
        plot_recap_too_early = "Még csak most kezdted el ezt a könyvet. Egyelőre nincs mit összefoglalni.",
    },
    ["id"] = {
        menu_plot_recap = "Cerita Sejauh Ini (Ringkasan AI)",
        menu_plot_recap_settings = "Cerita Sejauh Ini (Ringkasan AI)",
        plot_recap_auto_about = "Saat Anda membuka buku (atau membangunkan perangkat) setelah lama tidak membaca, X-Ray menawarkan ringkasan AI singkat tentang cerita hingga bagian terakhir yang Anda baca.\n\nTidak ada yang dikirim ke AI tanpa persetujuan Anda. Setiap ringkasan menggunakan [B]satu[/B] panggilan API AI.",
        plot_recap_auto_after_1_day = "Setelah 1 hari jeda",
        plot_recap_auto_after_days = "Setelah %d hari jeda",
        plot_recap_auto_notice = "Saat Anda kembali ke sebuah buku setelah jeda %d hari atau lebih, X-Ray menawarkan ringkasan AI singkat tentang cerita sejauh ini. Tidak ada yang dikirim ke AI tanpa persetujuan Anda.\n\nUntuk mengubah atau menonaktifkannya, buka:\n%s",
        plot_recap_auto_notice_change = "Ubah pengaturan",
        plot_recap_auto_off = "Tidak pernah (hanya dari menu)",
        plot_recap_auto_title = "Tawarkan Ringkasan Setelah Jeda",
        plot_recap_generating = "Menulis cerita sejauh ini…",
        plot_recap_length_about = "Mengatur panjang ringkasan AI. Ringkasan yang lebih panjang mencakup lebih banyak alur sampingan, tetapi butuh waktu sedikit lebih lama.",
        plot_recap_length_long = "Terperinci (6-8 paragraf)",
        plot_recap_length_medium = "Sedang (3-4 paragraf)",
        plot_recap_length_short = "Pendek (1 paragraf)",
        plot_recap_length_title = "Panjang Ringkasan",
        plot_recap_no_text = "Tidak dapat membaca teks dari buku ini untuk diringkas.",
        plot_recap_offer_disable = "Jangan tanya lagi",
        plot_recap_offer_no = "Tidak, terima kasih",
        plot_recap_offer_text = "Anda belum membaca buku ini selama %d hari. Ingin ringkasan singkat cerita sejauh ini?",
        plot_recap_offer_title = "Selamat datang kembali!",
        plot_recap_offer_yes = "Tampilkan ringkasan",
        plot_recap_position = "Hingga halaman %d dari %d",
        plot_recap_position_short = "Hingga halaman %d",
        plot_recap_regenerate = "Buat ulang",
        plot_recap_text_only_note = "Tips: ambil data X-Ray untuk buku ini agar ringkasan memakai seluruh linimasa bab, bukan hanya halaman yang terakhir dibaca.",
        plot_recap_title = "Cerita Sejauh Ini",
        plot_recap_too_early = "Anda baru saja mulai membaca buku ini. Belum ada yang bisa diringkas.",
    },
    ["it"] = {
        menu_plot_recap = "La storia finora (riassunto IA)",
        menu_plot_recap_settings = "La storia finora (riassunto IA)",
        plot_recap_auto_about = "Quando apri un libro (o riattivi il dispositivo) dopo una lunga pausa, X-Ray ti propone un breve riassunto IA della storia fino al punto in cui ti eri fermato.\n\nNulla viene inviato all'IA senza il tuo consenso. Ogni riassunto usa [B]una[/B] chiamata all'API IA.",
        plot_recap_auto_after_1_day = "Dopo 1 giorno di pausa",
        plot_recap_auto_after_days = "Dopo %d giorni di pausa",
        plot_recap_auto_notice = "Quando torni a un libro dopo una pausa di almeno %d giorni, X-Ray ti propone un breve riassunto IA della storia finora. Nulla viene inviato all'IA senza il tuo consenso.\n\nPer modificarlo o disattivarlo, vai a:\n%s",
        plot_recap_auto_notice_change = "Modifica impostazione",
        plot_recap_auto_off = "Mai (solo dal menu)",
        plot_recap_auto_title = "Proponi riassunto dopo una pausa",
        plot_recap_generating = "Sto scrivendo la storia finora…",
        plot_recap_length_about = "Determina la lunghezza del riassunto IA. I riassunti più lunghi coprono più trame secondarie ma richiedono un po' più di tempo.",
        plot_recap_length_long = "Dettagliato (6-8 paragrafi)",
        plot_recap_length_medium = "Medio (3-4 paragrafi)",
        plot_recap_length_short = "Breve (1 paragrafo)",
        plot_recap_length_title = "Lunghezza del riassunto",
        plot_recap_no_text = "Impossibile leggere il testo di questo libro da riassumere.",
        plot_recap_offer_disable = "Non chiedere più",
        plot_recap_offer_no = "No, grazie",
        plot_recap_offer_text = "Non leggi questo libro da %d giorni. Vuoi un breve riassunto della storia finora?",
        plot_recap_offer_title = "Bentornato!",
        plot_recap_offer_yes = "Mostra riassunto",
        plot_recap_position = "Fino a pagina %d di %d",
        plot_recap_position_short = "Fino a pagina %d",
        plot_recap_regenerate = "Rigenera",
        plot_recap_text_only_note = "Suggerimento: scarica i dati X-Ray di questo libro, così il riassunto userà l'intera cronologia dei capitoli e non solo le pagine lette più di recente.",
        plot_recap_title = "La storia finora",
        plot_recap_too_early = "Hai appena iniziato questo libro. Non c'è ancora niente da riassumere.",
    },
    ["ja"] = {
        menu_plot_recap = "これまでのあらすじ（AI要約）",
        menu_plot_recap_settings = "これまでのあらすじ（AI要約）",
        plot_recap_auto_about = "しばらく読んでいなかった本を開いたとき（またはデバイスを復帰させたとき）、X-Rayが中断した位置までのあらすじをAIで短くまとめて提案します。\n\n同意するまでAIには何も送信されません。要約1回につきAI APIを[B]1回[/B]使用します。",
        plot_recap_auto_after_1_day = "1日空いたら",
        plot_recap_auto_after_days = "%d日空いたら",
        plot_recap_auto_notice = "%d日以上間隔が空いてから本に戻ると、X-Rayがこれまでのあらすじを短くまとめたAI要約を提案します。同意するまでAIには何も送信されません。\n\n変更またはオフにするには次を開いてください：\n%s",
        plot_recap_auto_notice_change = "設定を変更",
        plot_recap_auto_off = "提案しない（メニューのみ）",
        plot_recap_auto_title = "間隔が空いたらあらすじを提案",
        plot_recap_generating = "これまでのあらすじを作成中…",
        plot_recap_length_about = "AIあらすじの長さを設定します。長いほど多くのサブプロットを扱いますが、生成に少し時間がかかります。",
        plot_recap_length_long = "詳細（6〜8段落）",
        plot_recap_length_medium = "標準（3〜4段落）",
        plot_recap_length_short = "短め（1段落）",
        plot_recap_length_title = "あらすじの長さ",
        plot_recap_no_text = "この本から要約するテキストを読み取れませんでした。",
        plot_recap_offer_disable = "今後表示しない",
        plot_recap_offer_no = "結構です",
        plot_recap_offer_text = "この本を%d日間読んでいません。これまでのあらすじを確認しますか？",
        plot_recap_offer_title = "おかえりなさい！",
        plot_recap_offer_yes = "あらすじを表示",
        plot_recap_position = "%dページまで（全%dページ）",
        plot_recap_position_short = "%dページまで",
        plot_recap_regenerate = "再生成",
        plot_recap_text_only_note = "ヒント：この本のX-Rayデータを取得すると、直近のページだけでなく章ごとの年表全体を使ってあらすじを作成できます。",
        plot_recap_title = "これまでのあらすじ",
        plot_recap_too_early = "この本は読み始めたばかりです。まだまとめる内容がありません。",
    },
    ["ms"] = {
        menu_plot_recap = "Cerita Setakat Ini (Ringkasan AI)",
        menu_plot_recap_settings = "Cerita Setakat Ini (Ringkasan AI)",
        plot_recap_auto_about = "Apabila anda membuka buku (atau membangunkan peranti) selepas lama tidak membaca, X-Ray menawarkan ringkasan AI ringkas tentang cerita sehingga tempat anda berhenti.\n\nTiada apa-apa dihantar kepada AI tanpa persetujuan anda. Setiap ringkasan menggunakan [B]satu[/B] panggilan API AI.",
        plot_recap_auto_after_1_day = "Selepas rehat 1 hari",
        plot_recap_auto_after_days = "Selepas rehat %d hari",
        plot_recap_auto_notice = "Apabila anda kembali ke sebuah buku selepas rehat %d hari atau lebih, X-Ray menawarkan ringkasan AI ringkas tentang cerita setakat ini. Tiada apa-apa dihantar kepada AI tanpa persetujuan anda.\n\nUntuk menukar atau mematikannya, pergi ke:\n%s",
        plot_recap_auto_notice_change = "Tukar tetapan",
        plot_recap_auto_off = "Tidak sekali-kali (menu sahaja)",
        plot_recap_auto_title = "Tawarkan Ringkasan Selepas Rehat",
        plot_recap_generating = "Sedang menulis cerita setakat ini…",
        plot_recap_length_about = "Menentukan panjang ringkasan AI. Ringkasan yang lebih panjang merangkumi lebih banyak plot sampingan tetapi mengambil masa sedikit lebih lama.",
        plot_recap_length_long = "Terperinci (6-8 perenggan)",
        plot_recap_length_medium = "Sederhana (3-4 perenggan)",
        plot_recap_length_short = "Pendek (1 perenggan)",
        plot_recap_length_title = "Panjang Ringkasan",
        plot_recap_no_text = "Tidak dapat membaca teks daripada buku ini untuk diringkaskan.",
        plot_recap_offer_disable = "Jangan tanya lagi",
        plot_recap_offer_no = "Tidak, terima kasih",
        plot_recap_offer_text = "Anda tidak membaca buku ini selama %d hari. Mahu ringkasan pendek cerita setakat ini?",
        plot_recap_offer_title = "Selamat kembali!",
        plot_recap_offer_yes = "Tunjukkan ringkasan",
        plot_recap_position = "Sehingga halaman %d daripada %d",
        plot_recap_position_short = "Sehingga halaman %d",
        plot_recap_regenerate = "Jana semula",
        plot_recap_text_only_note = "Petua: dapatkan data X-Ray untuk buku ini supaya ringkasan menggunakan garis masa bab yang lengkap, bukan hanya halaman yang terakhir dibaca.",
        plot_recap_title = "Cerita Setakat Ini",
        plot_recap_too_early = "Anda baru sahaja mula membaca buku ini. Belum ada apa-apa untuk diringkaskan.",
    },
    ["nl"] = {
        menu_plot_recap = "Het verhaal tot nu toe (AI-samenvatting)",
        menu_plot_recap_settings = "Het verhaal tot nu toe (AI-samenvatting)",
        plot_recap_auto_about = "Als je een boek opent (of je apparaat wekt) na een lange leespauze, biedt X-Ray een korte AI-samenvatting aan van het verhaal tot waar je gebleven was.\n\nEr wordt niets naar de AI gestuurd zonder jouw toestemming. Elke samenvatting kost [B]één[/B] AI-API-aanroep.",
        plot_recap_auto_after_1_day = "Na 1 dag pauze",
        plot_recap_auto_after_days = "Na %d dagen pauze",
        plot_recap_auto_notice = "Als je na een pauze van %d dagen of langer terugkeert naar een boek, biedt X-Ray een korte AI-samenvatting aan van het verhaal tot nu toe. Er wordt niets naar de AI gestuurd zonder jouw toestemming.\n\nJe kunt dit wijzigen of uitschakelen via:\n%s",
        plot_recap_auto_notice_change = "Instelling wijzigen",
        plot_recap_auto_off = "Nooit (alleen via menu)",
        plot_recap_auto_title = "Samenvatting aanbieden na pauze",
        plot_recap_generating = "Het verhaal tot nu toe wordt geschreven…",
        plot_recap_length_about = "Bepaalt hoe lang de AI-samenvatting is. Langere samenvattingen behandelen meer zijplots, maar duren iets langer.",
        plot_recap_length_long = "Uitgebreid (6-8 alinea's)",
        plot_recap_length_medium = "Gemiddeld (3-4 alinea's)",
        plot_recap_length_short = "Kort (1 alinea)",
        plot_recap_length_title = "Lengte van samenvatting",
        plot_recap_no_text = "Er kon geen tekst uit dit boek worden gelezen om samen te vatten.",
        plot_recap_offer_disable = "Niet meer vragen",
        plot_recap_offer_no = "Nee, bedankt",
        plot_recap_offer_text = "Je hebt dit boek al %d dagen niet gelezen. Wil je een korte samenvatting van het verhaal tot nu toe?",
        plot_recap_offer_title = "Welkom terug!",
        plot_recap_offer_yes = "Samenvatting tonen",
        plot_recap_position = "Tot pagina %d van %d",
        plot_recap_position_short = "Tot pagina %d",
        plot_recap_regenerate = "Opnieuw genereren",
        plot_recap_text_only_note = "Tip: haal de X-Ray-gegevens voor dit boek op, zodat de samenvatting de volledige hoofdstuktijdlijn gebruikt en niet alleen de laatst gelezen pagina's.",
        plot_recap_title = "Het verhaal tot nu toe",
        plot_recap_too_early = "Je bent net aan dit boek begonnen. Er valt nog niets samen te vatten.",
    },
    ["pl"] = {
        menu_plot_recap = "Fabuła do tej pory (skrót AI)",
        menu_plot_recap_settings = "Fabuła do tej pory (skrót AI)",
        plot_recap_auto_about = "Gdy otworzysz książkę (lub wybudzisz czytnik) po dłuższej przerwie w czytaniu, X-Ray zaproponuje krótki skrót fabuły AI do miejsca, w którym skończyłeś.\n\nNic nie jest wysyłane do AI, dopóki nie wyrazisz zgody. Każdy skrót to [B]jedno[/B] zapytanie do API AI.",
        plot_recap_auto_after_1_day = "Po 1 dniu przerwy",
        plot_recap_auto_after_days = "Po %d dniach przerwy",
        plot_recap_auto_notice = "Gdy wrócisz do książki po przerwie trwającej co najmniej %d dni, X-Ray zaproponuje krótki skrót dotychczasowej fabuły AI. Nic nie jest wysyłane do AI, dopóki nie wyrazisz zgody.\n\nAby to zmienić lub wyłączyć, przejdź do:\n%s",
        plot_recap_auto_notice_change = "Zmień ustawienie",
        plot_recap_auto_off = "Nigdy (tylko z menu)",
        plot_recap_auto_title = "Proponuj skrót po przerwie",
        plot_recap_generating = "Piszę skrót dotychczasowej fabuły…",
        plot_recap_length_about = "Określa długość skrótu fabuły AI. Dłuższe skróty obejmują więcej wątków pobocznych, ale generują się nieco dłużej.",
        plot_recap_length_long = "Szczegółowy (6-8 akapitów)",
        plot_recap_length_medium = "Średni (3-4 akapity)",
        plot_recap_length_short = "Krótki (1 akapit)",
        plot_recap_length_title = "Długość skrótu",
        plot_recap_no_text = "Nie udało się odczytać tekstu tej książki do streszczenia.",
        plot_recap_offer_disable = "Nie pytaj więcej",
        plot_recap_offer_no = "Nie, dziękuję",
        plot_recap_offer_text = "Nie czytałeś tej książki od %d dni. Chcesz krótki skrót dotychczasowej fabuły?",
        plot_recap_offer_title = "Witaj z powrotem!",
        plot_recap_offer_yes = "Pokaż skrót",
        plot_recap_position = "Do strony %d z %d",
        plot_recap_position_short = "Do strony %d",
        plot_recap_regenerate = "Wygeneruj ponownie",
        plot_recap_text_only_note = "Wskazówka: pobierz dane X-Ray dla tej książki, aby skrót korzystał z pełnej osi czasu rozdziałów, a nie tylko z ostatnio przeczytanych stron.",
        plot_recap_title = "Fabuła do tej pory",
        plot_recap_too_early = "Dopiero zacząłeś tę książkę. Nie ma jeszcze czego streszczać.",
    },
    ["pt_br"] = {
        menu_plot_recap = "A história até agora (resumo IA)",
        menu_plot_recap_settings = "A história até agora (resumo IA)",
        plot_recap_auto_about = "Quando você abrir um livro (ou despertar o dispositivo) depois de uma pausa longa, o X-Ray oferece um breve resumo com IA da história até onde você parou.\n\nNada é enviado à IA sem a sua permissão. Cada resumo usa [B]uma[/B] chamada à API de IA.",
        plot_recap_auto_after_1_day = "Após 1 dia sem ler",
        plot_recap_auto_after_days = "Após %d dias sem ler",
        plot_recap_auto_notice = "Quando você voltar a um livro depois de uma pausa de %d dias ou mais, o X-Ray oferece um breve resumo com IA da história até agora. Nada é enviado à IA sem a sua permissão.\n\nPara alterar ou desativar, vá em:\n%s",
        plot_recap_auto_notice_change = "Alterar configuração",
        plot_recap_auto_off = "Nunca (somente pelo menu)",
        plot_recap_auto_title = "Oferecer resumo após uma pausa",
        plot_recap_generating = "Escrevendo a história até agora…",
        plot_recap_length_about = "Controla o tamanho do resumo com IA. Resumos mais longos cobrem mais tramas secundárias, mas demoram um pouco mais.",
        plot_recap_length_long = "Detalhado (6-8 parágrafos)",
        plot_recap_length_medium = "Médio (3-4 parágrafos)",
        plot_recap_length_short = "Curto (1 parágrafo)",
        plot_recap_length_title = "Tamanho do resumo",
        plot_recap_no_text = "Não foi possível ler o texto deste livro para resumir.",
        plot_recap_offer_disable = "Não perguntar novamente",
        plot_recap_offer_no = "Não, obrigado",
        plot_recap_offer_text = "Você não lê este livro há %d dias. Quer um breve resumo da história até agora?",
        plot_recap_offer_title = "Bem-vindo de volta!",
        plot_recap_offer_yes = "Mostrar resumo",
        plot_recap_position = "Até a página %d de %d",
        plot_recap_position_short = "Até a página %d",
        plot_recap_regenerate = "Gerar novamente",
        plot_recap_text_only_note = "Dica: busque os dados do X-Ray deste livro para que o resumo use a linha do tempo completa dos capítulos, e não só as páginas mais recentes.",
        plot_recap_title = "A história até agora",
        plot_recap_too_early = "Você acabou de começar este livro. Ainda não há nada para resumir.",
    },
    ["ru"] = {
        menu_plot_recap = "Сюжет до текущего места (пересказ ИИ)",
        menu_plot_recap_settings = "Сюжет до текущего места (пересказ ИИ)",
        plot_recap_auto_about = "Когда вы открываете книгу (или выводите устройство из сна) после долгого перерыва в чтении, X-Ray предложит краткий пересказ сюжета от ИИ до того места, где вы остановились.\n\nБез вашего согласия ничего не отправляется ИИ. Каждый пересказ использует [B]один[/B] запрос к API ИИ.",
        plot_recap_auto_after_1_day = "После 1 дня перерыва",
        plot_recap_auto_after_days = "После перерыва (дней: %d)",
        plot_recap_auto_notice = "Если вы вернётесь к книге после перерыва от %d дн., X-Ray предложит краткий пересказ сюжета от ИИ до текущего места. Без вашего согласия ничего не отправляется ИИ.\n\nИзменить или отключить это можно здесь:\n%s",
        plot_recap_auto_notice_change = "Изменить настройку",
        plot_recap_auto_off = "Никогда (только из меню)",
        plot_recap_auto_title = "Предлагать пересказ после перерыва",
        plot_recap_generating = "Пишу пересказ сюжета…",
        plot_recap_length_about = "Определяет длину пересказа ИИ. Более длинные пересказы охватывают больше побочных линий, но создаются немного дольше.",
        plot_recap_length_long = "Подробный (6-8 абзацев)",
        plot_recap_length_medium = "Средний (3-4 абзаца)",
        plot_recap_length_short = "Краткий (1 абзац)",
        plot_recap_length_title = "Длина пересказа",
        plot_recap_no_text = "Не удалось прочитать текст этой книги для пересказа.",
        plot_recap_offer_disable = "Больше не спрашивать",
        plot_recap_offer_no = "Нет, спасибо",
        plot_recap_offer_text = "Вы не открывали эту книгу уже %d дн. Хотите краткий пересказ сюжета до текущего места?",
        plot_recap_offer_title = "С возвращением!",
        plot_recap_offer_yes = "Показать пересказ",
        plot_recap_position = "До страницы %d из %d",
        plot_recap_position_short = "До страницы %d",
        plot_recap_regenerate = "Создать заново",
        plot_recap_text_only_note = "Совет: загрузите данные X-Ray для этой книги, чтобы пересказ использовал полную хронологию глав, а не только последние прочитанные страницы.",
        plot_recap_title = "Сюжет до текущего места",
        plot_recap_too_early = "Вы только начали эту книгу. Пересказывать пока нечего.",
    },
    ["sk"] = {
        menu_plot_recap = "Dej doteraz (zhrnutie AI)",
        menu_plot_recap_settings = "Dej doteraz (zhrnutie AI)",
        plot_recap_auto_about = "Keď otvoríte knihu (alebo zobudíte čítačku) po dlhšej prestávke v čítaní, X-Ray ponúkne krátke zhrnutie deja pomocou AI až po miesto, kde ste skončili.\n\nBez vášho súhlasu sa nič neodosiela. Každé zhrnutie spotrebuje [B]jedno[/B] volanie AI API.",
        plot_recap_auto_after_1_day = "Po 1 dni prestávky",
        plot_recap_auto_after_days = "Po %d dňoch prestávky",
        plot_recap_auto_notice = "Keď sa ku knihe vrátite po prestávke %d a viac dní, X-Ray ponúkne krátke zhrnutie doterajšieho deja pomocou AI. Bez vášho súhlasu sa nič neodosiela.\n\nZmeniť alebo vypnúť to môžete v:\n%s",
        plot_recap_auto_notice_change = "Zmeniť nastavenie",
        plot_recap_auto_off = "Nikdy (len z ponuky)",
        plot_recap_auto_title = "Ponúknuť zhrnutie po prestávke",
        plot_recap_generating = "Píšem zhrnutie doterajšieho deja…",
        plot_recap_length_about = "Určuje dĺžku zhrnutia AI. Dlhšie zhrnutia pokrývajú viac vedľajších línií, ale generujú sa o niečo dlhšie.",
        plot_recap_length_long = "Podrobné (6-8 odsekov)",
        plot_recap_length_medium = "Stredné (3-4 odseky)",
        plot_recap_length_short = "Krátke (1 odsek)",
        plot_recap_length_title = "Dĺžka zhrnutia",
        plot_recap_no_text = "Z tejto knihy sa nepodarilo načítať žiadny text na zhrnutie.",
        plot_recap_offer_disable = "Už sa nepýtať",
        plot_recap_offer_no = "Nie, ďakujem",
        plot_recap_offer_text = "Túto knihu ste nečítali %d dní. Chcete krátke zhrnutie doterajšieho deja?",
        plot_recap_offer_title = "Vitajte späť!",
        plot_recap_offer_yes = "Zobraziť zhrnutie",
        plot_recap_position = "Po stranu %d z %d",
        plot_recap_position_short = "Po stranu %d",
        plot_recap_regenerate = "Vygenerovať znova",
        plot_recap_text_only_note = "Tip: stiahnite údaje X-Ray pre túto knihu, aby zhrnutie využilo celú časovú os kapitol, nielen naposledy prečítané strany.",
        plot_recap_title = "Dej doteraz",
        plot_recap_too_early = "Túto knihu ste práve začali čítať. Zatiaľ nie je čo zhrnúť.",
    },
    ["sr"] = {
        menu_plot_recap = "Радња до сада (резиме ВИ)",
        menu_plot_recap_settings = "Радња до сада (резиме ВИ)",
        plot_recap_auto_about = "Када отворите књигу (или пробудите уређај) након дуже паузе у читању, X-Ray ће понудити кратак резиме радње помоћу ВИ до места где сте стали.\n\nНишта се не шаље ВИ без вашег пристанка. Сваки резиме користи [B]један[/B] позив ВИ API-ја.",
        plot_recap_auto_after_1_day = "После 1 дана паузе",
        plot_recap_auto_after_days = "После паузе (дана: %d)",
        plot_recap_auto_notice = "Када се вратите књизи након паузе од %d или више дана, X-Ray ће понудити кратак резиме досадашње радње помоћу ВИ. Ништа се не шаље ВИ без вашег пристанка.\n\nОво можете променити или искључити у:\n%s",
        plot_recap_auto_notice_change = "Промени подешавање",
        plot_recap_auto_off = "Никад (само из менија)",
        plot_recap_auto_title = "Понуди резиме након паузе",
        plot_recap_generating = "Пишем резиме досадашње радње…",
        plot_recap_length_about = "Одређује дужину резимеа ВИ. Дужи резимеи обухватају више споредних токова, али се генеришу нешто дуже.",
        plot_recap_length_long = "Детаљан (6-8 пасуса)",
        plot_recap_length_medium = "Средњи (3-4 пасуса)",
        plot_recap_length_short = "Кратак (1 пасус)",
        plot_recap_length_title = "Дужина резимеа",
        plot_recap_no_text = "Није могуће прочитати текст ове књиге за резиме.",
        plot_recap_offer_disable = "Не питај више",
        plot_recap_offer_no = "Не, хвала",
        plot_recap_offer_text = "Нисте читали ову књигу већ %d дана. Желите ли кратак резиме досадашње радње?",
        plot_recap_offer_title = "Добро дошли назад!",
        plot_recap_offer_yes = "Прикажи резиме",
        plot_recap_position = "До стране %d од %d",
        plot_recap_position_short = "До стране %d",
        plot_recap_regenerate = "Генериши поново",
        plot_recap_text_only_note = "Савет: преузмите X-Ray податке за ову књигу како би резиме користио целу хронологију поглавља, а не само недавно прочитане стране.",
        plot_recap_title = "Радња до сада",
        plot_recap_too_early = "Тек сте почели ову књигу. Још нема шта да се резимира.",
    },
    ["tr"] = {
        menu_plot_recap = "Şimdiye Kadarki Hikâye (YZ Özeti)",
        menu_plot_recap_settings = "Şimdiye Kadarki Hikâye (YZ Özeti)",
        plot_recap_auto_about = "Uzun bir okuma arasından sonra bir kitabı açtığınızda (veya cihazınızı uyandırdığınızda), X-Ray kaldığınız yere kadar hikâyenin kısa bir YZ özetini önerir.\n\nSiz onaylamadan YZ'ye hiçbir şey gönderilmez. Her özet [B]bir[/B] YZ API çağrısı kullanır.",
        plot_recap_auto_after_1_day = "1 günlük aradan sonra",
        plot_recap_auto_after_days = "%d günlük aradan sonra",
        plot_recap_auto_notice = "Bir kitaba en az %d günlük bir aradan sonra döndüğünüzde, X-Ray şimdiye kadarki hikâyenin kısa bir YZ özetini önerir. Siz onaylamadan YZ'ye hiçbir şey gönderilmez.\n\nBunu değiştirmek veya kapatmak için şuraya gidin:\n%s",
        plot_recap_auto_notice_change = "Ayarı değiştir",
        plot_recap_auto_off = "Asla (yalnızca menüden)",
        plot_recap_auto_title = "Aradan Sonra Özet Öner",
        plot_recap_generating = "Şimdiye kadarki hikâye yazılıyor…",
        plot_recap_length_about = "YZ özetinin uzunluğunu belirler. Daha uzun özetler daha fazla yan olayı kapsar ancak oluşturulması biraz daha uzun sürer.",
        plot_recap_length_long = "Ayrıntılı (6-8 paragraf)",
        plot_recap_length_medium = "Orta (3-4 paragraf)",
        plot_recap_length_short = "Kısa (1 paragraf)",
        plot_recap_length_title = "Özet Uzunluğu",
        plot_recap_no_text = "Bu kitaptan özetlenecek metin okunamadı.",
        plot_recap_offer_disable = "Bir daha sorma",
        plot_recap_offer_no = "Hayır, teşekkürler",
        plot_recap_offer_text = "Bu kitabı %d gündür okumadınız. Şimdiye kadarki hikâyenin kısa bir özetini ister misiniz?",
        plot_recap_offer_title = "Tekrar hoş geldiniz!",
        plot_recap_offer_yes = "Özeti göster",
        plot_recap_position = "Sayfa %d / %d'e kadar",
        plot_recap_position_short = "Sayfa %d'e kadar",
        plot_recap_regenerate = "Yeniden oluştur",
        plot_recap_text_only_note = "İpucu: Özetin yalnızca son okunan sayfaları değil, tüm bölüm zaman çizelgesini kullanması için bu kitabın X-Ray verilerini getirin.",
        plot_recap_title = "Şimdiye Kadarki Hikâye",
        plot_recap_too_early = "Bu kitaba yeni başladınız. Henüz özetlenecek bir şey yok.",
    },
    ["uk"] = {
        menu_plot_recap = "Сюжет дотепер (переказ ШІ)",
        menu_plot_recap_settings = "Сюжет дотепер (переказ ШІ)",
        plot_recap_auto_about = "Коли ви відкриваєте книгу (або виводите пристрій зі сну) після тривалої перерви в читанні, X-Ray запропонує короткий переказ сюжету від ШІ до місця, де ви зупинилися.\n\nБез вашої згоди нічого не надсилається ШІ. Кожен переказ використовує [B]один[/B] запит до API ШІ.",
        plot_recap_auto_after_1_day = "Після 1 дня перерви",
        plot_recap_auto_after_days = "Після перерви (днів: %d)",
        plot_recap_auto_notice = "Якщо ви повернетеся до книги після перерви від %d дн., X-Ray запропонує короткий переказ сюжету від ШІ дотепер. Без вашої згоди нічого не надсилається ШІ.\n\nЗмінити або вимкнути це можна тут:\n%s",
        plot_recap_auto_notice_change = "Змінити налаштування",
        plot_recap_auto_off = "Ніколи (лише з меню)",
        plot_recap_auto_title = "Пропонувати переказ після перерви",
        plot_recap_generating = "Пишу переказ сюжету…",
        plot_recap_length_about = "Визначає довжину переказу ШІ. Довші перекази охоплюють більше побічних ліній, але створюються трохи довше.",
        plot_recap_length_long = "Докладний (6-8 абзаців)",
        plot_recap_length_medium = "Середній (3-4 абзаци)",
        plot_recap_length_short = "Короткий (1 абзац)",
        plot_recap_length_title = "Довжина переказу",
        plot_recap_no_text = "Не вдалося прочитати текст цієї книги для переказу.",
        plot_recap_offer_disable = "Більше не питати",
        plot_recap_offer_no = "Ні, дякую",
        plot_recap_offer_text = "Ви не відкривали цю книгу вже %d дн. Бажаєте короткий переказ сюжету дотепер?",
        plot_recap_offer_title = "З поверненням!",
        plot_recap_offer_yes = "Показати переказ",
        plot_recap_position = "До сторінки %d з %d",
        plot_recap_position_short = "До сторінки %d",
        plot_recap_regenerate = "Створити знову",
        plot_recap_text_only_note = "Порада: завантажте дані X-Ray для цієї книги, щоб переказ використовував повну хронологію розділів, а не лише останні прочитані сторінки.",
        plot_recap_title = "Сюжет дотепер",
        plot_recap_too_early = "Ви щойно почали цю книгу. Переказувати поки нічого.",
    },
    ["zh_CN"] = {
        menu_plot_recap = "前情提要（AI 摘要）",
        menu_plot_recap_settings = "前情提要（AI 摘要）",
        plot_recap_auto_about = "当你在较长时间未阅读后打开一本书（或唤醒设备）时，X-Ray 会提供一份截至你上次停下位置的简短 AI 剧情摘要。\n\n未经你同意，不会向 AI 发送任何内容。每次摘要使用 [B]一次[/B] AI API 调用。",
        plot_recap_auto_after_1_day = "间隔 1 天后",
        plot_recap_auto_after_days = "间隔 %d 天后",
        plot_recap_auto_notice = "当你在间隔 %d 天或更久后回到一本书时，X-Ray 会提供一份简短的 AI 前情提要。未经你同意，不会向 AI 发送任何内容。\n\n如需更改或关闭，请前往：\n%s",
        plot_recap_auto_notice_change = "更改设置",
        plot_recap_auto_off = "从不（仅从菜单）",
        plot_recap_auto_title = "间隔后提供前情提要",
        plot_recap_generating = "正在撰写前情提要…",
        plot_recap_length_about = "控制 AI 前情提要的长度。较长的摘要涵盖更多支线情节，但生成时间稍长。",
        plot_recap_length_long = "详细（6-8 段）",
        plot_recap_length_medium = "中等（3-4 段）",
        plot_recap_length_short = "简短（1 段）",
        plot_recap_length_title = "摘要长度",
        plot_recap_no_text = "无法从本书读取可供摘要的文本。",
        plot_recap_offer_disable = "不再询问",
        plot_recap_offer_no = "不用了",
        plot_recap_offer_text = "你已有 %d 天没有阅读这本书了。需要看看前情提要吗？",
        plot_recap_offer_title = "欢迎回来！",
        plot_recap_offer_yes = "显示摘要",
        plot_recap_position = "截至第 %d 页（共 %d 页）",
        plot_recap_position_short = "截至第 %d 页",
        plot_recap_regenerate = "重新生成",
        plot_recap_text_only_note = "提示：获取本书的 X-Ray 数据后，摘要将使用完整的章节时间线，而不仅仅是最近阅读的页面。",
        plot_recap_title = "前情提要",
        plot_recap_too_early = "你才刚开始读这本书，暂时没有可摘要的内容。",
    },
}
-- END GENERATED TRANSLATIONS

-- ── Small helpers ───────────────────────────────────────────────────────────

-- Translated text for key, or default when the key has no translation
-- (Localization:t returns the key itself for a missing key).
local function L(self, key, default)
    if self and self.loc and self.loc.t then
        local ok, res = pcall(self.loc.t, self.loc, key)
        if ok and type(res) == "string" and res ~= "" and res ~= key then return res end
    end
    return default
end

local function isCallable(v)
    if type(v) == "function" then return true end
    local mt = type(v) == "table" and getmetatable(v)
    return mt and type(mt.__call) == "function" or false
end

-- ── Recap mixin ─────────────────────────────────────────────────────────────
-- Ported from xray_plot_recap.lua of the Pepe-PL/xray.koplugin fork. Built
-- lazily because it needs the plugin's modules, which can only be required
-- once KOReader has loaded the plugin (its folder is then on package.path).

local function buildRecapMixin()
    local UIManager = require("ui/uimanager")
    local utils = require("xray_utils")

    local M = {}

    local DEFAULT_LENGTH = "medium"
    local DEFAULT_AUTO_DAYS = 3
    local DAY_SECONDS = 24 * 60 * 60
    -- Text budgets (characters) for the raw-text part of the prompt
    local TEXT_BUDGET_WITH_TIMELINE = 40000
    local TEXT_BUDGET_TEXT_ONLY = 60000
    -- A cached recap is reused while the reader is at most this many pages past it
    local CACHE_REUSE_PAGES = 3
    -- Below this page the book has barely started and a recap makes no sense
    local MIN_RECAP_PAGE = 3
    -- Seconds after ReaderReady before the break offer / first-run notice
    local OFFER_DELAY_OPEN = 6
    local OFFER_DELAY_RESUME = 3
    local NOTICE_DELAY = 8

    local LENGTH_GUIDANCE = {
        short = "1 short paragraph (about 80-120 words).",
        medium = "3-4 paragraphs (about 250-350 words).",
        long = "6-8 paragraphs (about 600-800 words), covering every significant plot thread.",
    }

    local function getSettings(self)
        return (self.ai_helper and self.ai_helper.settings) or {}
    end

    local function hasApiKey(self)
        return self.ai_helper and self.ai_helper.hasApiKey and self.ai_helper:hasApiKey() and true or false
    end

    local function aiBusy(self)
        return self._active_ai_cancel or (self.ai_helper and self.ai_helper._async_child_pid) and true or false
    end

    function M:getPlotRecapLength()
        local len = getSettings(self).plot_recap_length
        if LENGTH_GUIDANCE[len] then return len end
        return DEFAULT_LENGTH
    end

    -- Days of inactivity before a recap is offered; 0 disables the offer
    function M:getPlotRecapAutoDays()
        local days = tonumber(getSettings(self).plot_recap_auto_days)
        if days == nil then return DEFAULT_AUTO_DAYS end
        return math.max(0, days)
    end

    -- Flat TOC as a list of { title, page, depth } sorted by page, parents first
    local function getFlatToc(self)
        local raw_toc
        pcall(function()
            if self.ui and self.ui.document and self.ui.document.getToc then
                raw_toc = self.ui.document:getToc()
            end
        end)
        local flat = utils:flattenTOC(raw_toc) or {}
        local toc = {}
        for _, ch in ipairs(flat) do
            local p = tonumber(ch.page)
            if not p and ch.xpointer and self.ui.document.getPageFromXPointer then
                pcall(function() p = self.ui.document:getPageFromXPointer(ch.xpointer) end)
            end
            if p then table.insert(toc, { title = ch.title, page = p, depth = tonumber(ch.depth) or 1 }) end
        end
        table.sort(toc, function(a, b)
            if a.page ~= b.page then return a.page < b.page end
            return a.depth < b.depth
        end)
        return toc, raw_toc
    end

    local function normTitle(s)
        if type(s) ~= "string" then return "" end
        return (s:lower():gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
    end

    --[[
        First page after the TOC section a timeline event summarizes, or nil
        when that section runs to the end of the book (or the book has no TOC).
        The section is the TOC entry at the event's page whose title matches
        the event; otherwise the outermost entry there, which is the safe
        choice: in a nested TOC ("Part 2" > "Chapter 5") the event may cover
        the whole part.
    --]]
    local function sectionEndPage(toc, ev_page, ev_title)
        local anchor = nil
        local want = normTitle(ev_title)
        for _, ch in ipairs(toc) do
            if ch.page == ev_page then
                if want ~= "" and normTitle(ch.title) == want then anchor = ch; break end
                if not anchor or ch.depth < anchor.depth then anchor = ch end
            end
        end
        if not anchor then
            -- Event page is not a TOC start: use the section it falls into
            for _, ch in ipairs(toc) do
                if ch.page < ev_page then anchor = ch else break end
            end
        end
        if not anchor then return nil end
        for _, ch in ipairs(toc) do
            if ch.page > ev_page and ch.depth <= anchor.depth then return ch.page end
        end
        return nil
    end

    --[[
        Timeline events the reader has fully read: the TOC section each event
        summarizes must end at or before the current page. The event of the
        section being read is excluded on purpose because it summarizes pages
        that are still ahead.
        Returns the event lines and the page where uncovered text begins.
    --]]
    function M:collectPlotRecapEvents(current_page, toc, raw_toc, cur_story)
        local lines = {}
        local covered_until = nil
        if not self.timeline or #self.timeline == 0 then return lines, nil end

        if self.assignTimelinePages and raw_toc then
            pcall(function() self:assignTimelinePages(self.timeline, raw_toc, false) end)
        end

        for _, ch in ipairs(toc) do ch.depth = ch.depth or 1 end
        local cur_chapter_idx = self.getCurrentChapterIndex and self:getCurrentChapterIndex(current_page)

        local events = {}
        for _, ev in ipairs(self.timeline) do
            local text = type(ev) == "table" and (ev.event or ev.description)
            local is_prior_book = type(ev) == "table" and (ev.source == "series_prior" or ev.source_book ~= nil)
            if type(text) == "string" and text ~= "" and text ~= "---" and not is_prior_book then
                local pg = tonumber(ev.page)
                local finished, section_end
                if pg then
                    section_end = sectionEndPage(toc, pg, ev.chapter)
                    finished = section_end ~= nil and section_end <= current_page
                else
                    local ci = tonumber(ev.chapter_index)
                    finished = ci ~= nil and cur_chapter_idx ~= nil and ci < cur_chapter_idx
                end
                if finished and cur_story and self.isEntityInCurrentStory then
                    finished = self:isEntityInCurrentStory(ev, cur_story)
                end
                if finished then
                    table.insert(events, { ev = ev, section_end = section_end })
                end
            end
        end

        table.sort(events, function(a, b)
            local pa, pb = tonumber(a.ev.page) or 0, tonumber(b.ev.page) or 0
            if pa ~= pb then return pa < pb end
            return (tonumber(a.ev.chapter_index) or 0) < (tonumber(b.ev.chapter_index) or 0)
        end)

        for _, item in ipairs(events) do
            local ev = item.ev
            local chapter = (type(ev.chapter) == "string" and ev.chapter ~= "") and ev.chapter or nil
            local text = (ev.event or ev.description):gsub("%s+", " ")
            table.insert(lines, chapter and ("- " .. chapter .. ": " .. text) or ("- " .. text))
            local e = item.section_end
            if e and (not covered_until or e > covered_until) then covered_until = e end
        end
        return lines, covered_until
    end

    --[[
        Builds the prompt context for the recap. Returns nil plus an error key
        when there is nothing to summarize.
    --]]
    function M:buildPlotRecapContext(current_page)
        if not self.ui or not self.ui.document then return nil, "plot_recap_no_text" end
        current_page = current_page or self:getCurrentDocPage()

        local cur_story = nil
        if self.isAnthologyMode and self:isAnthologyMode() and self.getCurrentStory then
            local ok, story = pcall(function() return self:getCurrentStory(current_page) end)
            if ok and type(story) == "table" then cur_story = story end
        end

        local toc, raw_toc = getFlatToc(self)
        local event_lines, covered_until = self:collectPlotRecapEvents(current_page, toc, raw_toc, cur_story)

        -- Raw text starts where the timeline coverage ends, so chapters read
        -- since the last X-Ray fetch are not lost. Without a timeline it starts
        -- at the beginning of the book (getTextForAnalysis keeps the most
        -- recent part).
        local text_start = nil
        local budget = TEXT_BUDGET_TEXT_ONLY
        if #event_lines > 0 then
            budget = TEXT_BUDGET_WITH_TIMELINE
            text_start = covered_until
        end

        if not self.chapter_analyzer then
            local ChapterAnalyzer = require("xray_chapteranalyzer")
            self.chapter_analyzer = ChapterAnalyzer:new{ plugin = self }
        end
        local story_text = nil
        pcall(function()
            story_text = self.chapter_analyzer:getTextForAnalysis(self.ui, budget, nil, current_page, text_start, nil, cur_story)
        end)
        if type(story_text) ~= "string" then story_text = "" end
        story_text = story_text:gsub("^%s+", ""):gsub("%s+$", "")

        if #event_lines == 0 and #story_text < 200 then
            return nil, "plot_recap_no_text"
        end

        return {
            recap_events = (#event_lines > 0) and table.concat(event_lines, "\n") or "None available. Rely on the story text below.",
            recap_text = (story_text ~= "") and story_text or "None available.",
            recap_length = LENGTH_GUIDANCE[self:getPlotRecapLength()],
            story_title = cur_story and cur_story.story_title or nil,
            used_timeline = #event_lines > 0,
        }
    end

    local function closeDialog(dlg)
        if dlg then
            dlg.tap_close_callback = nil
            UIManager:close(dlg)
        end
    end

    local function showMessageDialog(self, text)
        local ButtonDialog = require("ui/widget/buttondialog")
        local dlg
        dlg = ButtonDialog:new{
            modal = true,
            title = text,
            buttons = {{{ text = L(self, "ok", "OK"), callback = function() UIManager:close(dlg) end }}},
        }
        UIManager:show(dlg)
    end

    -- Entry point from the menu: shows a fresh cached recap or generates a new one
    function M:showPlotRecap(force_refresh)
        if self.destroyed or not self.ui or not self.ui.document then return end
        local current_page = self:getCurrentDocPage()
        local cached = (self.book_data and self.book_data.plot_recap) or self._plot_recap_session
        if not force_refresh and type(cached) == "table" and type(cached.text) == "string" and cached.text ~= "" then
            local cp = tonumber(cached.page)
            -- Never reuse a recap written further into the book than the reader is now
            if cp and current_page and cp <= current_page and current_page - cp <= CACHE_REUSE_PAGES
                and cached.length == self:getPlotRecapLength() then
                self:displayPlotRecap(cached)
                return
            end
        end
        self:fetchPlotRecap(current_page)
    end

    function M:fetchPlotRecap(current_page)
        if self.destroyed or not self.ui or not self.ui.document then return end

        if aiBusy(self) and self.cancelActiveAIRequest then
            self:cancelActiveAIRequest("Previous AI request replaced by plot recap")
        end
        if not self.ai_helper then
            local AIHelper = require("xray_aihelper")
            self.ai_helper = AIHelper
            self.ai_helper:init(self.path)
        end
        if self.applyLanguageLogic then pcall(function() self:applyLanguageLogic() end) end
        if not self.ai_helper:hasApiKey() then
            showMessageDialog(self, L(self, "error_no_api_key", "API Key Required"))
            return
        end

        current_page = current_page or self:getCurrentDocPage() or 1
        if current_page < MIN_RECAP_PAGE then
            showMessageDialog(self, L(self, "plot_recap_too_early", "You have only just started this book. There is nothing to recap yet."))
            return
        end

        local props = self.ui.document:getProps() or {}
        local title = utils:sanitizeMetadata(props.title)
        local author = utils:sanitizeMetadata(props.authors)
        local ButtonDialog = require("ui/widget/buttondialog")
        local wait_msg, request_pid, result_file
        local is_cancelled = false

        local function cancelRequest(reason)
            if is_cancelled then return end
            is_cancelled = true
            if request_pid and self.ai_helper and self.ai_helper.cancelAsyncChild then
                self.ai_helper:cancelAsyncChild(request_pid)
            end
            if result_file then pcall(os.remove, result_file) end
            if self._active_ai_dialog == wait_msg then self._active_ai_dialog = nil end
            closeDialog(wait_msg)
            wait_msg = nil
            if self._active_ai_cancel == cancelRequest then self._active_ai_cancel = nil end
            if self.log then self:log("XRayPlugin: " .. (reason or "Plot recap cancelled")) end
        end

        local function finishRequest()
            if self._active_ai_dialog == wait_msg then self._active_ai_dialog = nil end
            if self._active_ai_cancel == cancelRequest then self._active_ai_cancel = nil end
            closeDialog(wait_msg)
            wait_msg = nil
            if result_file then pcall(os.remove, result_file) end
        end

        local function showError(err_code, err_msg)
            local friendly_title, friendly_text = utils:getFriendlyError(err_code, err_msg, self.loc)
            local msg = friendly_title or L(self, "error", "Error")
            if friendly_text and friendly_text ~= "" then msg = msg .. "\n\n" .. friendly_text end
            showMessageDialog(self, msg)
        end

        wait_msg = ButtonDialog:new{
            modal = true,
            title = L(self, "plot_recap_generating", "Writing the story so far…") .. "\n\n" .. tostring(title or ""),
            tap_close_callback = function() cancelRequest("Plot recap cancelled by user") end,
            buttons = {{{
                text = L(self, "cancel", "Cancel"),
                is_enter_default = true,
                callback = function() cancelRequest("Plot recap cancelled by user") end,
            }}},
        }
        self._active_ai_dialog = wait_msg
        self._active_ai_cancel = cancelRequest
        UIManager:show(wait_msg)

        -- Let the wait dialog paint before the (blocking) text extraction runs
        UIManager:scheduleIn(0.5, function()
            if is_cancelled then return end
            if self.destroyed or not self.ui or not self.ui.document then
                cancelRequest("Plot recap stopped because the document closed")
                return
            end

            local context = self:buildPlotRecapContext(current_page)
            if is_cancelled then return end
            if not context then
                finishRequest()
                showMessageDialog(self, L(self, "plot_recap_no_text", "Could not read any text from this book to summarize."))
                return
            end

            local pid, res_file_or_err, err_msg = self.ai_helper:startAIRequest(title, author, context, "plot_recap")
            if not pid then
                finishRequest()
                showError(res_file_or_err, err_msg)
                return
            end
            request_pid = pid
            result_file = res_file_or_err

            local started_at = os.time()
            local timeout = 600
            local function poll()
                if is_cancelled then return end
                if self.destroyed or not self.ui or not self.ui.document then
                    cancelRequest("Plot recap stopped because the document closed")
                    return
                end
                if os.time() - started_at > timeout then
                    cancelRequest("Plot recap timed out")
                    showMessageDialog(self, L(self, "error_timeout", "Request timed out"))
                    return
                end
                local res, err_code, res_err = self.ai_helper:checkAsyncResult(result_file, request_pid)
                if res == nil then -- still pending (errors return false)
                    UIManager:scheduleIn(1, poll)
                    return
                end
                if is_cancelled then return end
                finishRequest()

                local text = type(res) == "table" and (res.recap or res.summary or res.plot_recap)
                if type(text) ~= "string" or text:match("^%s*$") then
                    showError(err_code or "error_parse", res_err)
                    return
                end
                text = text:gsub("\\n", "\n"):gsub("^%s+", ""):gsub("%s+$", "")

                local recap = {
                    text = text,
                    page = current_page,
                    length = self:getPlotRecapLength(),
                    generated_at = os.time(),
                    used_timeline = context.used_timeline,
                }
                self:storePlotRecap(recap)
                self:displayPlotRecap(recap)
            end
            UIManager:scheduleIn(1, poll)
        end)
    end

    function M:storePlotRecap(recap)
        if not self.ui or not self.ui.document or not self.ui.document.file then return end
        -- Without an X-Ray cache the recap stays in memory for this session, so
        -- a cache file holding nothing but a recap is never created.
        self._plot_recap_session = recap
        if not self.cache_manager then
            self.cache_manager = require("xray_cachemanager"):new()
        end
        if not self.book_data then
            self.book_data = self.cache_manager:loadCache(self.ui.document.file)
            if not self.book_data then return end
        end
        self.book_data.plot_recap = recap
        if self.saveCurrentBookCache then
            self:saveCurrentBookCache(self.book_data)
        else
            self.cache_manager:asyncSaveCache(self.ui.document.file, self.book_data)
        end
    end

    function M:displayPlotRecap(recap)
        if not recap or type(recap.text) ~= "string" then return end
        local TextViewer = require("ui/widget/textviewer")

        local total_pages = nil
        pcall(function() total_pages = self.ui.document:getPageCount() end)
        local header
        if total_pages then
            header = L(self, "plot_recap_position", "Up to page %d of %d"):format(recap.page or 0, total_pages)
        else
            header = L(self, "plot_recap_position_short", "Up to page %d"):format(recap.page or 0)
        end
        local body = header .. "\n\n" .. recap.text
        if recap.used_timeline == false then
            body = body .. "\n\n" .. L(self, "plot_recap_text_only_note", "Tip: fetch X-Ray data for this book to give the recap the full chapter timeline, not just the most recent pages.")
        end

        local viewer
        viewer = TextViewer:new{
            modal = true,
            title = L(self, "plot_recap_title", "Story So Far"),
            text = body,
            buttons_table = {{
                {
                    text = L(self, "plot_recap_regenerate", "Regenerate"),
                    callback = function()
                        UIManager:close(viewer)
                        UIManager:nextTick(function() self:showPlotRecap(true) end)
                    end,
                },
                {
                    text = L(self, "close", "Close"),
                    is_enter_default = true,
                    callback = function() UIManager:close(viewer) end,
                },
            }},
        }
        UIManager:show(viewer)
    end

    -- ── Automatic offer after a reading break ────────────────────────────────

    -- Called once per document open: remembers when the book was last read
    function M:capturePlotRecapReadTime()
        local ds = self.ui and self.ui.doc_settings
        if not ds or type(ds.readSetting) ~= "function" then return end
        if not self._plot_recap_read_time_captured then
            self._plot_recap_prev_read_time = tonumber(ds:readSetting("xray_last_read_time"))
            self._plot_recap_read_time_captured = true
        end
    end

    -- Called on SaveSettings (autosave, suspend, close)
    function M:recordPlotRecapReadTime()
        local ds = self.ui and self.ui.doc_settings
        if not ds or type(ds.saveSetting) ~= "function" then return end
        if not self._plot_recap_read_time_captured then self:capturePlotRecapReadTime() end
        ds:saveSetting("xray_last_read_time", os.time())
    end

    function M:shouldOfferPlotRecap(last_read_time, now)
        local days = self:getPlotRecapAutoDays()
        if days <= 0 or not last_read_time then return false end
        now = now or os.time()
        if now - last_read_time < days * DAY_SECONDS then return false end
        if not hasApiKey(self) then return false end
        if (self:getCurrentDocPage() or 1) < MIN_RECAP_PAGE then return false end
        -- Do not interrupt an AI request the plugin is already running
        if aiBusy(self) then return false end
        return true
    end

    function M:offerPlotRecap(last_read_time)
        if self.destroyed or not self.ui or not self.ui.document then return end
        if not self:shouldOfferPlotRecap(last_read_time) then return end

        local days_away = math.floor((os.time() - last_read_time) / DAY_SECONDS)
        local ButtonDialog = require("ui/widget/buttondialog")
        local dlg
        dlg = ButtonDialog:new{
            modal = true,
            title = L(self, "plot_recap_offer_title", "Welcome back!") .. "\n\n"
                .. L(self, "plot_recap_offer_text", "You haven't read this book for %d days. Want a quick recap of the story so far?"):format(days_away),
            buttons = {
                {
                    { text = L(self, "plot_recap_offer_no", "No thanks"), callback = function() UIManager:close(dlg) end },
                    {
                        text = L(self, "plot_recap_offer_yes", "Show recap"),
                        is_enter_default = true,
                        callback = function()
                            UIManager:close(dlg)
                            UIManager:nextTick(function() self:showPlotRecap() end)
                        end,
                    },
                },
                {
                    {
                        text = L(self, "plot_recap_offer_disable", "Don't ask again"),
                        callback = function()
                            UIManager:close(dlg)
                            if self.ai_helper then self.ai_helper:saveSettings({ plot_recap_auto_days = 0 }) end
                        end,
                    },
                },
            },
        }
        UIManager:show(dlg)
    end

    -- ── One-time notice that the break offer is on ───────────────────────────
    -- The offer is enabled by default, so the first time the patch can use it
    -- (an API key is set) it says so once and points to the setting. It is
    -- skipped for users who already chose a value (e.g. coming from the fork).

    function M:shouldShowPlotRecapNotice()
        local s = getSettings(self)
        if s.plot_recap_notice_shown or s.plot_recap_auto_days ~= nil then return false end
        if self:getPlotRecapAutoDays() <= 0 then return false end
        if not hasApiKey(self) then return false end
        if aiBusy(self) then return false end
        return true
    end

    function M:getPlotRecapSettingsPath()
        local sep = " › "
        return table.concat({
            L(self, "menu_xray", "X-Ray"),
            L(self, "menu_settings", "Settings"),
            L(self, "menu_content_fetch_settings", "Content & Fetch Settings"),
            L(self, "menu_plot_recap_settings", "Story So Far (AI Recap)"),
            L(self, "plot_recap_auto_title", "Offer Recap After a Break"),
        }, sep)
    end

    function M:showPlotRecapNotice()
        if self.destroyed or not self.ui or not self.ui.document then return end
        if not self:shouldShowPlotRecapNotice() then return end
        -- Remember first, so the notice really appears only once
        if self.ai_helper and self.ai_helper.saveSettings then
            self.ai_helper:saveSettings({ plot_recap_notice_shown = true })
        end

        local text = L(self, "plot_recap_auto_notice",
            "When you return to a book after a break of %d days or more, X-Ray offers a short AI recap of the story so far. Nothing is sent to the AI unless you accept.\n\nTo change this or turn it off, go to:\n%s")
        local ok, body = pcall(string.format, text, self:getPlotRecapAutoDays(), self:getPlotRecapSettingsPath())
        if not ok then body = text end

        local ButtonDialog = require("ui/widget/buttondialog")
        local dlg
        dlg = ButtonDialog:new{
            modal = true,
            title = L(self, "menu_plot_recap", "Story So Far (AI Recap)") .. "\n\n" .. body,
            buttons = {{
                {
                    text = L(self, "plot_recap_auto_notice_change", "Change setting"),
                    callback = function()
                        UIManager:close(dlg)
                        UIManager:nextTick(function() self:showPlotRecapAutoSettings() end)
                    end,
                },
                {
                    text = L(self, "ok", "OK"),
                    is_enter_default = true,
                    callback = function() UIManager:close(dlg) end,
                },
            }},
        }
        UIManager:show(dlg)
    end

    -- Book opened: compare with the time stored when it was last read
    function M:checkPlotRecapOnOpen()
        self:capturePlotRecapReadTime()
        local prev = self._plot_recap_prev_read_time
        if prev and self:getPlotRecapAutoDays() > 0 then
            UIManager:scheduleIn(OFFER_DELAY_OPEN, function()
                if self.destroyed or not self.ui or not self.ui.document then return end
                self:offerPlotRecap(prev)
            end)
            return
        end
        if self:shouldShowPlotRecapNotice() then
            UIManager:scheduleIn(NOTICE_DELAY, function()
                if self.destroyed or not self.ui or not self.ui.document then return end
                self:showPlotRecapNotice()
            end)
        end
    end

    function M:notePlotRecapSuspend()
        self._plot_recap_suspend_time = os.time()
    end

    -- Device woke up with the book still open
    function M:checkPlotRecapOnResume()
        local suspended_at = self._plot_recap_suspend_time
        self._plot_recap_suspend_time = nil
        if not suspended_at or self:getPlotRecapAutoDays() <= 0 then return end
        UIManager:scheduleIn(OFFER_DELAY_RESUME, function()
            if self.destroyed or not self.ui or not self.ui.document then return end
            self:offerPlotRecap(suspended_at)
        end)
    end

    -- ── Settings cards ───────────────────────────────────────────────────────

    function M:showPlotRecapLengthSettings()
        local XRaySettingsCard = require("xray_settings_card")
        XRaySettingsCard.show(self, {
            title = L(self, "plot_recap_length_title", "Recap Length"),
            options = {
                { text = L(self, "plot_recap_length_short", "Short (1 paragraph)"), value = "short" },
                { text = L(self, "plot_recap_length_medium", "Medium (3-4 paragraphs)"), value = "medium" },
                { text = L(self, "plot_recap_length_long", "Detailed (6-8 paragraphs)"), value = "long" },
            },
            get_current_func = function() return self:getPlotRecapLength() end,
            save_func = function(val)
                self.ai_helper:saveSettings({ plot_recap_length = val })
                UIManager:setDirty(nil, "ui")
            end,
            about_text = L(self, "plot_recap_length_about", "Controls how long the AI plot recap is. Longer recaps cover more side plots but take a bit longer to generate."),
        })
    end

    function M:showPlotRecapAutoSettings()
        local XRaySettingsCard = require("xray_settings_card")
        local days_fmt = L(self, "plot_recap_auto_after_days", "After %d days away")
        XRaySettingsCard.show(self, {
            title = L(self, "plot_recap_auto_title", "Offer Recap After a Break"),
            options = {
                { text = L(self, "plot_recap_auto_off", "Never (menu only)"), value = 0 },
                { text = L(self, "plot_recap_auto_after_1_day", "After 1 day away"), value = 1 },
                { text = days_fmt:format(3), value = 3 },
                { text = days_fmt:format(7), value = 7 },
                { text = days_fmt:format(14), value = 14 },
            },
            get_current_func = function() return self:getPlotRecapAutoDays() end,
            save_func = function(val)
                self.ai_helper:saveSettings({ plot_recap_auto_days = val })
                UIManager:setDirty(nil, "ui")
            end,
            about_text = L(self, "plot_recap_auto_about", "When you open a book (or wake your device) after not reading it for a while, X-Ray offers a short AI recap of the story up to where you stopped.\n\nNothing is sent to the AI unless you accept. Each recap uses [B]one[/B] AI API call."),
        })
    end

    return M
end

local recap_mixin = nil
function Patch.getRecapMixin()
    if not recap_mixin then recap_mixin = buildRecapMixin() end
    return recap_mixin
end

-- ── Prompt ──────────────────────────────────────────────────────────────────

function Patch.buildRecapPrompt(helper, sanitize, title, author, context)
    context = type(context) == "table" and context or {}
    local prompt = string.format(Patch.PROMPT_TEMPLATE,
        tostring(title or "Unknown"), tostring(author or "Unknown"),
        tostring(context.recap_length or "3-4 paragraphs."),
        tostring(context.recap_events or "None available."),
        tostring(context.recap_text or "None available."))
    if type(context.story_title) == "string" and context.story_title ~= "" then
        prompt = prompt .. string.format(Patch.ANTHOLOGY_NOTE, context.story_title)
    end
    if helper and isCallable(helper.getTargetLanguageMandate) then
        local ok, mandate = pcall(helper.getTargetLanguageMandate, helper)
        if ok and type(mandate) == "string" and mandate ~= "" then
            prompt = prompt .. "\n\n" .. mandate
        end
    end
    -- Strip invalid UTF-8 left by byte-based truncation of multi-byte text
    if sanitize then
        local ok, clean = pcall(sanitize, prompt)
        if ok and type(clean) == "string" then prompt = clean end
    end
    return prompt
end

local function patchAIHelper(AIHelper)
    if rawget(AIHelper, PATCH_FLAG) then return end
    local orig_createPrompt = AIHelper.createPrompt
    -- sanitize_utf8 is a method in current versions of the plugin and was a
    -- local function (an upvalue of createPrompt) in older ones
    local sanitize_upvalue = nil
    if not isCallable(AIHelper.sanitize_utf8) then
        local ok, userpatch = pcall(require, "userpatch")
        if ok and type(userpatch) == "table" and userpatch.getUpValue then
            local ok2, fn = pcall(userpatch.getUpValue, orig_createPrompt, "sanitize_utf8")
            if ok2 and isCallable(fn) then sanitize_upvalue = fn end
        end
    end

    AIHelper.createPrompt = function(self, title, author, context, section_name, ...)
        if section_name == "plot_recap" then
            local sanitize = sanitize_upvalue
            if isCallable(self.sanitize_utf8) then
                sanitize = function(s) return self:sanitize_utf8(s) end
            end
            return Patch.buildRecapPrompt(self, sanitize, title, author, context)
        end
        return orig_createPrompt(self, title, author, context, section_name, ...)
    end
    AIHelper[PATCH_FLAG] = true
end

-- ── Localization ────────────────────────────────────────────────────────────

local function patchLocalization(Localization)
    if rawget(Localization, PATCH_FLAG) then return end
    local orig_t = Localization.t
    local own = Patch.TRANSLATIONS.en or {}

    Localization.t = function(self, key, ...)
        if own[key] ~= nil then
            local existing = type(self) == "table" and type(self.translations) == "table" and self.translations[key]
            -- The plugin's own translation wins (e.g. a future official version)
            if not (type(existing) == "string" and existing ~= "") then
                local lang = type(self) == "table" and self.current_language or "en"
                local by_lang = Patch.TRANSLATIONS[lang]
                local text = (by_lang and by_lang[key]) or own[key]
                if select("#", ...) == 0 then return text end
                if type(self) == "table" and isCallable(self.format) then
                    return self:format(text, key, ...)
                end
                local ok, res = pcall(string.format, text, ...)
                return ok and res or text
            end
        end
        return orig_t(self, key, ...)
    end
    Localization[PATCH_FLAG] = true
end

-- ── Menu ────────────────────────────────────────────────────────────────────

local MENU_MARK = "_xray_story_so_far"

-- Finds the item whose text equals text, depth first. Returns the list that
-- holds it and its index.
local function findMenuItem(items, text, depth)
    depth = depth or 0
    if type(items) ~= "table" or depth > 8 or type(text) ~= "string" then return nil end
    for i, item in ipairs(items) do
        if type(item) == "table" then
            if item.text == text then return items, i end
            if type(item.sub_item_table) == "table" then
                local list, idx = findMenuItem(item.sub_item_table, text, depth + 1)
                if list then return list, idx end
            end
        end
    end
    return nil
end

local function hasMarkedItem(items, mark, depth)
    depth = depth or 0
    if type(items) ~= "table" or depth > 8 then return false end
    for _, item in ipairs(items) do
        if type(item) == "table" then
            if item[MENU_MARK] == mark then return true end
            if hasMarkedItem(item.sub_item_table, mark, depth + 1) then return true end
        end
    end
    return false
end

-- Index of the "About X-Ray" entry in the top-level menu, or nil
local function aboutIndex(self, items)
    local about = L(self, "menu_about", "About X-Ray")
    for i, item in ipairs(items) do
        if type(item) == "table" and item.text == about then return i end
    end
    return nil
end

local function insertAfterOrFallback(self, items, anchor_text, entry)
    local list, idx = findMenuItem(items, anchor_text)
    if list then
        table.insert(list, idx + 1, entry)
        return true
    end
    local about = aboutIndex(self, items)
    if about then
        table.insert(items, about, entry)
    else
        table.insert(items, entry)
    end
    return false
end

function Patch.injectMenuItems(self, items)
    if type(items) ~= "table" then return items end

    if not hasMarkedItem(items, "recap") then
        insertAfterOrFallback(self, items, self.loc:t("menu_images"), {
            [MENU_MARK] = "recap",
            text = L(self, "menu_plot_recap", "Story So Far (AI Recap)"),
            keep_menu_open = true,
            callback = function() if self.showPlotRecap then self:showPlotRecap() end end,
        })
    end

    if not hasMarkedItem(items, "settings") then
        insertAfterOrFallback(self, items, self.loc:t("menu_series_context"), {
            [MENU_MARK] = "settings",
            text = L(self, "menu_plot_recap_settings", "Story So Far (AI Recap)"),
            keep_menu_open = true,
            sub_item_table = {
                {
                    text = L(self, "plot_recap_length_title", "Recap Length"),
                    keep_menu_open = true,
                    callback = function() if self.showPlotRecapLengthSettings then self:showPlotRecapLengthSettings() end end,
                },
                {
                    text = L(self, "plot_recap_auto_title", "Offer Recap After a Break"),
                    keep_menu_open = true,
                    callback = function() if self.showPlotRecapAutoSettings then self:showPlotRecapAutoSettings() end end,
                },
            },
        })
    end
    return items
end

-- ── Event handlers ──────────────────────────────────────────────────────────

-- Wraps handler `name` on the plugin class. hook(self) runs before or after
-- the original handler, protected by pcall; the original always runs and its
-- return value is passed through (true would stop the event propagating).
local function wrapHandler(Plugin, name, method, when)
    local orig = Plugin[name]
    Plugin[name] = function(self, ...)
        if when == "before" and self[method] then
            local ok, err = pcall(self[method], self)
            if not ok then logWarn(name, "hook failed:", err) end
        end
        local ret
        if orig then ret = orig(self, ...) end
        if when == "after" and self[method] then
            local ok, err = pcall(self[method], self)
            if not ok then logWarn(name, "hook failed:", err) end
        end
        return ret
    end
end

-- ── Requirements ────────────────────────────────────────────────────────────

-- Every plugin function the patch relies on: { module, field, description }.
-- "plugin" means the X-Ray plugin class itself.
Patch.REQUIREMENTS = {
    { "plugin", "getSubMenuItems" },
    { "plugin", "getCurrentDocPage" },
    { "plugin", "cancelActiveAIRequest" },
    { "plugin", "onReaderReady" },
    { "plugin", "onSuspend" },
    { "plugin", "onResume" },
    { "localization_xray", "t" },
    { "xray_aihelper", "createPrompt" },
    { "xray_aihelper", "getTargetLanguageMandate" },
    { "xray_aihelper", "startAIRequest" },
    { "xray_aihelper", "checkAsyncResult" },
    { "xray_aihelper", "hasApiKey" },
    { "xray_aihelper", "saveSettings" },
    { "xray_aihelper", "init" },
    { "xray_utils", "flattenTOC" },
    { "xray_utils", "sanitizeMetadata" },
    { "xray_utils", "getFriendlyError" },
    { "xray_chapteranalyzer", "new" },
    { "xray_chapteranalyzer", "getTextForAnalysis" },
    { "xray_cachemanager", "new" },
    { "xray_cachemanager", "loadCache" },
    { "xray_cachemanager", "asyncSaveCache" },
    { "xray_settings_card", "show" },
}

-- Returns the loaded modules, or nil plus a list of what is missing
function Patch.checkRequirements(Plugin)
    local modules = { plugin = Plugin }
    local missing = {}
    for _, req in ipairs(Patch.REQUIREMENTS) do
        local mod_name, field = req[1], req[2]
        if modules[mod_name] == nil then
            local ok, mod = pcall(require, mod_name)
            modules[mod_name] = (ok and type(mod) == "table") and mod or false
        end
        local mod = modules[mod_name]
        if not mod then
            table.insert(missing, mod_name)
        elseif not isCallable(mod[field]) then
            table.insert(missing, mod_name .. "." .. field)
        end
    end
    if #missing > 0 then return nil, missing end
    return modules
end

-- ── Entry point ─────────────────────────────────────────────────────────────

-- Returns "applied", "already", "native" or "incompatible" (plus details)
function Patch.patchXRay(Plugin)
    if type(Plugin) ~= "table" then return "incompatible", { "plugin class" } end
    if rawget(Plugin, PATCH_FLAG) then return "already" end
    if Plugin.showPlotRecap ~= nil then
        Plugin[PATCH_FLAG] = "native"
        logInfo("the X-Ray plugin already has a plot recap; the patch stays inactive")
        return "native"
    end

    local modules, missing = Patch.checkRequirements(Plugin)
    if not modules then
        Plugin[PATCH_FLAG] = "incompatible"
        logWarn("this X-Ray version is not supported, the patch stays inactive. Missing: "
            .. table.concat(missing, ", "))
        return "incompatible", missing
    end

    local mixin = Patch.getRecapMixin()

    -- 1. Recap methods (never replacing what the plugin defines)
    for k, v in pairs(mixin) do
        if Plugin[k] == nil then Plugin[k] = v end
    end

    -- 2. Prompt and texts
    patchAIHelper(modules.xray_aihelper)
    patchLocalization(modules.localization_xray)

    -- 3. Menu
    local orig_getSubMenuItems = Plugin.getSubMenuItems
    Plugin.getSubMenuItems = function(self, ...)
        local items = orig_getSubMenuItems(self, ...)
        local ok, err = pcall(Patch.injectMenuItems, self, items)
        if not ok then logWarn("could not add menu items:", err) end
        return items
    end

    -- 4. Events
    wrapHandler(Plugin, "onReaderReady", "checkPlotRecapOnOpen", "after")
    wrapHandler(Plugin, "onSuspend", "notePlotRecapSuspend", "before")
    wrapHandler(Plugin, "onResume", "checkPlotRecapOnResume", "before")
    wrapHandler(Plugin, "onSaveSettings", "recordPlotRecapReadTime", "after")

    Plugin[PATCH_FLAG] = "applied"
    logInfo("applied, version " .. PATCH_VERSION)
    return "applied"
end

-- ── Registration ────────────────────────────────────────────────────────────

local up_ok, userpatch = pcall(require, "userpatch")
if up_ok and type(userpatch) == "table" and type(userpatch.registerPatchPluginFunc) == "function" then
    userpatch.registerPatchPluginFunc("xray", function(plugin)
        -- KOReader does not protect patch functions: an error here would
        -- break loading the plugin, so everything runs under pcall.
        local ok, err = pcall(Patch.patchXRay, plugin)
        if not ok then logWarn("failed, the X-Ray plugin runs without it:", err) end
    end)
else
    logWarn("this KOReader version has no userpatch.registerPatchPluginFunc; the patch is inactive")
end

return Patch
