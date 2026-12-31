# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * The slideshow's own words, in the deck's language.
 *
 * The help panel, the touch bar, the overview, the notes panel and the
 * accessible names of the slides speak the language the deck's `lang:` names,
 * in the eleven languages Grimoire's interface has. Only the primary subtag
 * counts (`pt-BR` is Portuguese), and a language without a table falls back to
 * English, as a page with no `lang:` does.
 *
 * The words are plain text, without `<`, `>` or `&`, because some of them go
 * into the page as they are.
 * @module locale
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */
use strings;
use lists;

/**
 * The slideshow's words in one language.
 * @field slide {string} a slide without a heading is named this, then its number
 * @field overview {string} the accessible name of the slide overview
 * @field shortcuts {string} the accessible name of the keyboard help
 * @field nextSlide {string} help: the next-slide keys
 * @field previousSlide {string} help: the previous-slide keys
 * @field firstLast {string} help: home and end
 * @field jump {string} help: a number, then enter
 * @field overviewKey {string} help: the overview key
 * @field notesKey {string} help: the speaker-notes key
 * @field modeKey {string} help: the light / dark key
 * @field fullscreenKey {string} help: the fullscreen key
 * @field helpKey {string} help: the help key itself
 * @field escKey {string} help: escape
 * @field controls {string} the accessible name of the touch bar
 * @field overviewButton {string} the touch bar's overview button
 * @field notes {string} the notes panel's heading, and its touch-bar button
 * @field modeButton {string} the touch bar's light / dark button
 * @field fullscreenButton {string} the touch bar's fullscreen button
 * @field noNotes {string} what the notes panel shows for a slide without notes
 * @field untitled {string} the page title of a deck with no title at all
 * @field notesMoveKey {string} help: the key that moves the speaker notes
 * @field clockKey {string} help: the key that restarts the clock in the notes panel,
 *     and the clock's tooltip
 * @field blackKey {string} help: the keys that black the screen out
 * @field presenterKey {string} help: the key that opens the presenter window
 * @field nextUp {string} presenter window: above the next slide
 * @field lastSlide {string} presenter window: in place of the next slide, on the last one
 * @field unlinked {string} presenter window: no window with the slides answers
 * @field blocked {string} the browser refused to open the presenter window
 * @field pressAgain {string} the browser wants the key pressed again
 * @field notesSizeKey {string} help: the keys for the size of the notes there
 */
export def struct Words {
    slide as string,
    overview as string,
    shortcuts as string,
    nextSlide as string,
    previousSlide as string,
    firstLast as string,
    jump as string,
    overviewKey as string,
    notesKey as string,
    modeKey as string,
    fullscreenKey as string,
    helpKey as string,
    escKey as string,
    controls as string,
    overviewButton as string,
    notes as string,
    modeButton as string,
    fullscreenButton as string,
    noNotes as string,
    untitled as string,
    notesMoveKey as string,
    clockKey as string,
    blackKey as string,
    presenterKey as string,
    nextUp as string,
    lastSlide as string,
    unlinked as string,
    blocked as string,
    pressAgain as string,
    notesSizeKey as string
};

/**
 * The languages with a table of their own, by primary subtag.
 * @return {list of string} the codes `words` knows
 */
export func languages() as list of string {
    return ["en", "de", "es", "fr", "it", "ja", "nl", "pl", "pt", "ru", "zh"];
}

/**
 * The primary subtag of a language tag, lower-cased: `pt-BR` gives `pt`.
 * @param tag {string} a BCP 47 tag, as a deck's `lang:` writes it
 * @return {string} the language code, "" for an empty tag
 */
export func primary(tag as string) as string {
    def bare as string init strings.lower(strings.trim($tag));
    def cut as string init strings.replace($bare, "_", "-");
    def parts as list of string init strings.split($cut, "-");
    return $parts[0];
}

# one builds a table from its words, in the field order of `Words`.
func one(w as list of string) {
    return Words{
        slide: $w[0],
        overview: $w[1],
        shortcuts: $w[2],
        nextSlide: $w[3],
        previousSlide: $w[4],
        firstLast: $w[5],
        jump: $w[6],
        overviewKey: $w[7],
        notesKey: $w[8],
        modeKey: $w[9],
        fullscreenKey: $w[10],
        helpKey: $w[11],
        escKey: $w[12],
        controls: $w[13],
        overviewButton: $w[14],
        notes: $w[15],
        modeButton: $w[16],
        fullscreenButton: $w[17],
        noNotes: $w[18],
        untitled: $w[19],
        notesMoveKey: $w[20],
        clockKey: $w[21],
        blackKey: $w[22],
        presenterKey: $w[23],
        nextUp: $w[24],
        lastSlide: $w[25],
        unlinked: $w[26],
        blocked: $w[27],
        pressAgain: $w[28],
        notesSizeKey: $w[29]
    };
}

/**
 * The slideshow's words for a deck's `lang:`.
 * @param tag {string} the deck's language tag, "" for none
 * @return {Words} that language's words, or English
 */
export func words(tag as string) as Words {
    match (primary($tag)) {
        when "de" {
            return one([
                "Folie",
                "Folienübersicht",
                "Tastenkürzel",
                "nächste Folie",
                "vorige Folie",
                "erste / letzte Folie",
                "zu einer Folie springen",
                "Übersicht",
                "Sprechernotizen",
                "heller / dunkler Modus",
                "Vollbild",
                "diese Hilfe",
                "Overlay schließen oder zurück",
                "Steuerung der Präsentation",
                "Übersicht",
                "Sprechernotizen",
                "Hell oder dunkel",
                "Vollbild",
                "Keine Notizen zu dieser Folie.",
                "Folien",
                "Sprechernotizen verschieben",
                "Vortragsuhr neu starten",
                "schwarzer Bildschirm",
                "Vortragsfenster für einen zweiten Bildschirm",
                "Nächste Folie",
                "Ende der Folien",
                "Kein Folienfenster verbunden",
                "Der Browser hat das Vortragsfenster blockiert. Erlaube Pop-ups für diese Seite.",
                "Drücke w noch einmal, um das Vortragsfenster zu öffnen.",
                "größere / kleinere Notizen im Vortragsfenster"
            ]);
        }
        when "es" {
            return one([
                "Diapositiva",
                "Vista general de las diapositivas",
                "Atajos de teclado",
                "diapositiva siguiente",
                "diapositiva anterior",
                "primera / última diapositiva",
                "ir a una diapositiva",
                "vista general",
                "notas del orador",
                "modo claro / oscuro",
                "pantalla completa",
                "esta ayuda",
                "cerrar un panel o volver",
                "Controles de la presentación",
                "Vista general",
                "Notas del orador",
                "Modo claro u oscuro",
                "Pantalla completa",
                "No hay notas para esta diapositiva.",
                "Diapositivas",
                "mover las notas del orador",
                "reiniciar el reloj de la presentación",
                "pantalla en negro",
                "ventana del orador para una segunda pantalla",
                "Diapositiva siguiente",
                "Fin de las diapositivas",
                "No hay ninguna ventana de diapositivas conectada",
                "El navegador bloqueó la ventana del orador. " +
                    "Permite las ventanas emergentes en esta página.",
                "Pulsa w otra vez para abrir la ventana del orador.",
                "notas más grandes / pequeñas en la ventana del orador"
            ]);
        }
        when "fr" {
            return one([
                "Diapositive",
                "Vue d'ensemble des diapositives",
                "Raccourcis clavier",
                "diapositive suivante",
                "diapositive précédente",
                "première / dernière diapositive",
                "aller à une diapositive",
                "vue d'ensemble",
                "notes de l'orateur",
                "mode clair / sombre",
                "plein écran",
                "cette aide",
                "fermer un panneau ou revenir",
                "Commandes du diaporama",
                "Vue d'ensemble",
                "Notes de l'orateur",
                "Mode clair ou sombre",
                "Plein écran",
                "Pas de notes pour cette diapositive.",
                "Diapositives",
                "déplacer les notes de l'orateur",
                "relancer le chronomètre de l'exposé",
                "écran noir",
                "fenêtre de l'orateur pour un second écran",
                "Diapositive suivante",
                "Fin des diapositives",
                "Aucune fenêtre de diapositives connectée",
                "Le navigateur a bloqué la fenêtre de l'orateur. " +
                    "Autorisez les pop-ups pour cette page.",
                "Appuyez encore une fois sur w pour ouvrir la fenêtre de l'orateur.",
                "notes plus grandes / petites dans la fenêtre de l'orateur"
            ]);
        }
        when "it" {
            return one([
                "Diapositiva",
                "Panoramica delle diapositive",
                "Scorciatoie da tastiera",
                "diapositiva successiva",
                "diapositiva precedente",
                "prima / ultima diapositiva",
                "vai a una diapositiva",
                "panoramica",
                "note del relatore",
                "modalità chiara / scura",
                "schermo intero",
                "questo aiuto",
                "chiudi un pannello o torna indietro",
                "Controlli della presentazione",
                "Panoramica",
                "Note del relatore",
                "Modalità chiara o scura",
                "Schermo intero",
                "Nessuna nota per questa diapositiva.",
                "Diapositive",
                "spostare le note del relatore",
                "riavviare il cronometro della presentazione",
                "schermo nero",
                "finestra del relatore per un secondo schermo",
                "Diapositiva successiva",
                "Fine delle diapositive",
                "Nessuna finestra delle diapositive collegata",
                "Il browser ha bloccato la finestra del relatore. " +
                    "Consenti i popup per questa pagina.",
                "Premi di nuovo w per aprire la finestra del relatore.",
                "note più grandi / piccole nella finestra del relatore"
            ]);
        }
        when "ja" {
            return one([
                "スライド",
                "スライド一覧",
                "キーボードショートカット",
                "次のスライド",
                "前のスライド",
                "最初 / 最後のスライド",
                "スライドへ移動",
                "一覧",
                "発表者ノート",
                "ライト / ダークモード",
                "全画面",
                "このヘルプ",
                "パネルを閉じる、または戻る",
                "スライドショーの操作",
                "一覧",
                "発表者ノート",
                "ライトまたはダークモード",
                "全画面",
                "このスライドにはノートがありません。",
                "スライド",
                "発表者ノートを移動",
                "経過時間をリセット",
                "画面を黒くする",
                "2 台目の画面用の発表者ウィンドウ",
                "次のスライド",
                "スライドの終わり",
                "スライドのウィンドウに接続されていません",
                "ブラウザーが発表者ウィンドウをブロックしました。このページのポップアップを許可してください。",
                "もう一度 w を押すと発表者ウィンドウが開きます。",
                "発表者ウィンドウのノートを大きく / 小さく"
            ]);
        }
        when "nl" {
            return one([
                "Dia",
                "Overzicht van de dia's",
                "Sneltoetsen",
                "volgende dia",
                "vorige dia",
                "eerste / laatste dia",
                "naar een dia springen",
                "overzicht",
                "sprekersnotities",
                "lichte / donkere modus",
                "volledig scherm",
                "deze hulp",
                "een paneel sluiten of teruggaan",
                "Bediening van de presentatie",
                "Overzicht",
                "Sprekersnotities",
                "Lichte of donkere modus",
                "Volledig scherm",
                "Geen notities bij deze dia.",
                "Dia's",
                "sprekersnotities verplaatsen",
                "presentatieklok opnieuw starten",
                "zwart scherm",
                "sprekersvenster voor een tweede scherm",
                "Volgende dia",
                "Einde van de dia's",
                "Geen diavenster verbonden",
                "De browser heeft het sprekersvenster geblokkeerd. " +
                    "Sta pop-ups toe voor deze pagina.",
                "Druk nog eens op w om het sprekersvenster te openen.",
                "grotere / kleinere notities in het sprekersvenster"
            ]);
        }
        when "pl" {
            return one([
                "Slajd",
                "Przegląd slajdów",
                "Skróty klawiszowe",
                "następny slajd",
                "poprzedni slajd",
                "pierwszy / ostatni slajd",
                "przejdź do slajdu",
                "przegląd",
                "notatki prelegenta",
                "tryb jasny / ciemny",
                "pełny ekran",
                "ta pomoc",
                "zamknij panel lub wróć",
                "Sterowanie prezentacją",
                "Przegląd",
                "Notatki prelegenta",
                "Tryb jasny lub ciemny",
                "Pełny ekran",
                "Brak notatek do tego slajdu.",
                "Slajdy",
                "przesuń notatki prelegenta",
                "uruchom ponownie zegar prezentacji",
                "czarny ekran",
                "okno prelegenta na drugi ekran",
                "Następny slajd",
                "Koniec slajdów",
                "Brak połączonego okna ze slajdami",
                "Przeglądarka zablokowała okno prelegenta. Zezwól tej stronie na wyskakujące okna.",
                "Naciśnij w jeszcze raz, aby otworzyć okno prelegenta.",
                "większe / mniejsze notatki w oknie prelegenta"
            ]);
        }
        when "pt" {
            return one([
                "Slide",
                "Visão geral dos slides",
                "Atalhos de teclado",
                "próximo slide",
                "slide anterior",
                "primeiro / último slide",
                "ir para um slide",
                "visão geral",
                "notas do apresentador",
                "modo claro / escuro",
                "tela cheia",
                "esta ajuda",
                "fechar um painel ou voltar",
                "Controles da apresentação",
                "Visão geral",
                "Notas do apresentador",
                "Modo claro ou escuro",
                "Tela cheia",
                "Sem notas para este slide.",
                "Slides",
                "mover as notas do apresentador",
                "reiniciar o relógio da apresentação",
                "tela preta",
                "janela do apresentador para uma segunda tela",
                "Próximo slide",
                "Fim dos slides",
                "Nenhuma janela de slides conectada",
                "O navegador bloqueou a janela do apresentador. Permita pop-ups para esta página.",
                "Pressione w outra vez para abrir a janela do apresentador.",
                "notas maiores / menores na janela do apresentador"
            ]);
        }
        when "ru" {
            return one([
                "Слайд",
                "Обзор слайдов",
                "Сочетания клавиш",
                "следующий слайд",
                "предыдущий слайд",
                "первый / последний слайд",
                "перейти к слайду",
                "обзор",
                "заметки докладчика",
                "светлый / тёмный режим",
                "полный экран",
                "эта справка",
                "закрыть панель или вернуться",
                "Управление презентацией",
                "Обзор",
                "Заметки докладчика",
                "Светлый или тёмный режим",
                "Полный экран",
                "Нет заметок к этому слайду.",
                "Слайды",
                "переместить заметки докладчика",
                "перезапустить таймер доклада",
                "чёрный экран",
                "окно докладчика для второго экрана",
                "Следующий слайд",
                "Конец слайдов",
                "Окно со слайдами не подключено",
                "Браузер заблокировал окно докладчика. " +
                    "Разрешите всплывающие окна для этой страницы.",
                "Нажмите w ещё раз, чтобы открыть окно докладчика.",
                "крупнее / мельче заметки в окне докладчика"
            ]);
        }
        when "zh" {
            return one([
                "幻灯片",
                "幻灯片概览",
                "键盘快捷键",
                "下一张幻灯片",
                "上一张幻灯片",
                "第一张 / 最后一张幻灯片",
                "跳转到幻灯片",
                "概览",
                "演讲者备注",
                "浅色 / 深色模式",
                "全屏",
                "此帮助",
                "关闭浮层或返回",
                "幻灯片控制",
                "概览",
                "演讲者备注",
                "浅色或深色模式",
                "全屏",
                "此幻灯片没有备注。",
                "幻灯片",
                "移动演讲者备注",
                "重新开始演讲计时",
                "黑屏",
                "用于第二屏幕的演讲者窗口",
                "下一张幻灯片",
                "幻灯片结束",
                "未连接幻灯片窗口",
                "浏览器阻止了演讲者窗口。请允许此页面弹出窗口。",
                "再按一次 w 打开演讲者窗口。",
                "放大 / 缩小演讲者窗口中的备注"
            ]);
        }
        else {
            return one([
                "Slide",
                "Slide overview",
                "Keyboard shortcuts",
                "next slide",
                "previous slide",
                "first / last slide",
                "jump to a slide",
                "overview",
                "speaker notes",
                "light / dark mode",
                "fullscreen",
                "this help",
                "close an overlay, or go back",
                "Slideshow controls",
                "Overview",
                "Speaker notes",
                "Light or dark mode",
                "Fullscreen",
                "No notes for this slide.",
                "Slides",
                "move the speaker notes",
                "restart the talk clock",
                "black screen",
                "presenter window for a second screen",
                "Next slide",
                "End of the slides",
                "No slide window is connected",
                "The browser blocked the presenter window. Allow pop-ups for this page.",
                "Press w again to open the presenter window.",
                "larger / smaller notes in the presenter window"
            ]);
        }
    }
}

/**
 * Whether a language has a table of its own rather than English.
 * @param tag {string} a language tag
 * @return {bool} true when `words` speaks it
 */
export func knows(tag as string) as bool {
    return lists.contains(languages(), primary($tag));
}
