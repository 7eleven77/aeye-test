import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

Item {
  id: root

  property var shell: null
  property var manifest: null
  property var service: null

  property bool windowOpen: false
  property string imagePath: ""
  property string answer: ""
  property string note: ""
  property string errorText: ""
  property string draft: ""
  property bool busy: false
  property bool userTyped: false

  property string provider: "agy"
  property string model: "gemini-3.8-flash-high"
  property bool autosend: false
  property bool minimizeOnSend: true
  property bool watch: false
  property string lang: "auto" // "auto" or locale code (en, no, sv, da, de, fr, es, pt, it, pl, ja, zh)
  property bool minimalMode: false
  property string hudPlacement: "bottom" // bottom | top | corner | dock-right | dock-left
  readonly property bool isDocked: hudPlacement === "dock-right" || hudPlacement === "dock-left"
  property bool fullscreen: false
  readonly property bool effectiveDocked: isDocked && !fullscreen
  property real imageZoom: 1.0
  property real customPreviewHeight: -1
  property bool modelPickerOpen: false
  property int imageVersion: 0
  property int editGen: 0
  property bool editChanged: false
  property string editUpdatedPath: ""
  property string lastEditedWatchPath: ""
  property double lastEditedWatchMs: 0
  property string lastComposedPath: ""
  property double lastComposedMs: 0
  property bool pendingEditedShot: false
  property string modelPickerVendorFilter: "all"
  property bool modelPickerAddOpen: false
  property string modelPickerNewId: ""
  property string modelPickerNewVendor: "gemini"
  readonly property bool isQuotaError: {
    if (!errorText) return false
    var low = errorText.toLowerCase()
    return low.indexOf("credit") !== -1 ||
           low.indexOf("quota") !== -1 ||
           low.indexOf("balance") !== -1 ||
           low.indexOf("rate limit") !== -1 ||
           low.indexOf("token") !== -1 ||
           low.indexOf("insufficient") !== -1
  }
  property bool remapping: false
  property bool focusPrimed: false
  property bool dragging: false
  property bool hasCustomPos: false
  property real customX: 0
  property real customY: 0
  property var customPrompts: []
  property string stickyPrompt: ""
  property var hiddenProviders: []
  property var customModels: []
  property var availableModels: ({})
  property bool loadingModels: false
  property var aiPrompts: []
  property int suggestionIdx: 0
  property int revealedActionsTurn: -2
  property int saveTargetTurn: -2
  property string saveTargetText: ""
  property bool promptsDrawerOpen: false
  property bool screenshotsDrawerOpen: false
  property string screenshotsDirDisplay: "~/Pictures/Aeye"
  property var recentScreenshots: []
  property bool loadingScreenshots: false
  property bool stealthPopupOpen: false
  property string stealthPopupAnswer: ""
  property bool stealthPopupError: false
  property bool capturingInChat: false
  property string lastInChatShotPath: ""
  property bool pendingNewShot: false

  property var pendingAsk: null
  property bool askStop: false
  property bool gotAnswerPath: false
  property int generation: 0
  property int answerGen: -1
  property string answerMode: ""
  property string inflight: ""
  property string tool: "arrow"
  property var marks: []
  property var cropNorm: null
  property bool marking: false
  property string resizeCorner: ""
  property var dragFrom: null
  property var dragTo: null
  property string hint: ""
  property string hoverTip: ""
  property var hoverItem: null
  property bool tooltipShown: false
  property real tooltipX: 0
  property real tooltipY: 0
  property bool showReason: false
  property bool systemDebug: false
  property bool agentMemory: false
  property bool autoDelegate: true
  property string sysLang: ""
  property bool compactChatMode: false
  property bool historyDrawerOpen: false
  property string currentSessionId: ""
  property string detectedCategory: ""
  property int hintModelIdx: -1
  property string hintCategory: ""
  property bool hintDismissed: false
  property string handoffFromLabel: ""
  property string activeTurnModelLabel: ""
  property var chatHistory: []
  property var sessionHistory: []
  property string customContext: ""
  property string contextFile: ""
  property var providerAuthMode: ({})
  property var modelAuthMode: ({})
  property var selectedTurns: []
  property int copiedTurnIdx: -1
  property bool copiedChatFeedback: false
  property bool pendingSendAfterCrop: false
  property bool pendingAutoReadAfterCrop: false
  property bool cropSucceeded: false
  property bool cropCancelled: false
  property string lastSaveDir: "~/Documents"
  property bool saveDrawerOpen: false
  property string savePathText: ""
  property string saveStatus: ""
  property string saveStatusMsg: ""
  property string lastPromptSent: ""
  property string reasoning: ""
  property string streamStep: ""
  property string streamRaw: ""
  property string liveThink: ""
  property var answerBlocks: []
  property int copiedBlockIdx: -1
  property real answerFade: 1
  onAnswerChanged: {
    if (answer === "") {
      streamParseTimer.stop()
      answerBlocks = []
    } else if (!windowOpen) {
      // Defer markdown layout until HUD window is actually visible
    } else if (inflight !== "") {
      if (!streamParseTimer.running) streamParseTimer.start()
    } else {
      streamParseTimer.stop()
      answerBlocks = parseMarkdownBlocks(answer)
    }
  }
  onWindowOpenChanged: {
    if (windowOpen && answer !== "") {
      streamParseTimer.stop()
      answerBlocks = parseMarkdownBlocks(answer)
    }
  }
  Timer {
    id: streamParseTimer
    interval: 34
    repeat: false
    onTriggered: {
      if (root.windowOpen && root.answer !== "")
        root.answerBlocks = root.parseMarkdownBlocks(root.answer)
    }
  }
  property string omarchyAgent: "grok"
  property string visionWhy: ""
  property bool paused: false
  property bool editing: false
  property bool previewOpen: true
  property bool userPickedModel: false
  property bool copiedFeedback: false
  property bool silentRun: false
  property bool backgroundRun: false
  property bool hasUnreadAnswer: false
  property var providerStatuses: []

  function mixOn(back, front, t) {
    if (!back || !front) return front || fg
    return Qt.rgba(
      front.r * t + back.r * (1 - t),
      front.g * t + back.g * (1 - t),
      front.b * t + back.b * (1 - t),
      1
    )
  }

  // Live theme colors read directly from Omarchy's active theme (zero hardcoded UI colors)
  property string themeYellowHex: ""
  property string themeGreenHex: ""

  readonly property color fg: Commons.Color.popups.text
  readonly property color bg: Commons.Color.popups.background
  readonly property color line: Commons.Color.popups.border
  readonly property bool isDarkBg: (bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114) < 0.5
  // High-contrast bold/heading & inline code colors so they stay crisp and never blend into theme colors
  readonly property color strongText: isDarkBg ? "#ffffff" : "#0b0f14"
  readonly property color bodyText: mixOn(bg, fg, 0.88)
  readonly property color codeInlineText: isDarkBg ? "#f5d782" : "#9a5b00"
  // Opaque secondary text. Commons.Color.muted is a surface on several themes
  // (Matte Black: #333333 on #121212) and cannot be read.
  readonly property color dim: mixOn(bg, fg, 0.78)
  readonly property color surface: Util.alpha(fg, 0.045)
  readonly property color surfaceHover: Util.alpha(fg, 0.09)
  readonly property color surfaceActive: Util.alpha(Commons.Color.accent, 0.18)

  readonly property color colAnalysing: themeYellowHex !== "" ? themeYellowHex : Commons.Color.accent
  readonly property color colSuccess: themeGreenHex !== "" ? themeGreenHex : Commons.Color.accent
  readonly property color colReady: Commons.Color.accent

  // Responsive autoscaling factor tied to active screen dimensions so the HUD stays proportional across monitors and never collapses in docked mode
  readonly property real uiScale: {
    var sw = (win.screen && win.screen.width > 0) ? win.screen.width : (Screen.width > 0 ? Screen.width : (winRoot.width > 0 ? winRoot.width : 1920))
    var sh = (win.screen && win.screen.height > 0) ? win.screen.height : (Screen.height > 0 ? Screen.height : (winRoot.height > 0 ? winRoot.height : 1080))
    var ratio = Math.min(sw / 1920.0, sh / 1080.0)
    return Math.max(0.88, Math.min(1.14, 0.98 + (ratio - 1.0) * 0.30))
  }
  function sp(n) { return Math.max(1, Math.round(Style.space(n) * uiScale)) }
  function fs(px) { return Math.max(10, Math.round(px * uiScale)) }

  readonly property int pad: sp(12)
  readonly property int radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, sp(11)) : sp(10)
  readonly property string face: Style.font.family

  // Unified inline gray ghost suggestions (AI follow-ups first, then saved prompts)
  readonly property var inlineSuggestions: {
    var out = []
    for (var i = 0; i < aiPrompts.length; i++) {
      var a = String(aiPrompts[i] || "").replace(/^\s+|\s+$/g, "")
      if (a.length > 0 && out.indexOf(a) < 0) out.push(a)
    }
    for (var j = 0; j < customPrompts.length; j++) {
      var c = String(customPrompts[j] || "").replace(/^\s+|\s+$/g, "")
      if (c.length > 0 && c !== stickyPrompt && out.indexOf(c) < 0) out.push(c)
    }
    return out
  }

  // On Turn 1 (no AI follow-ups yet), an armed sticky prompt owns empty-input Enter + gray preview
  readonly property bool showingStickyPlaceholder: aiPrompts.length === 0 && stickyPrompt !== ""

  readonly property string activeGhostSuggestion: {
    if (inlineSuggestions.length === 0) return ""
    var idx = ((suggestionIdx % inlineSuggestions.length) + inlineSuggestions.length) % inlineSuggestions.length
    return inlineSuggestions[idx]
  }

  readonly property string matchingGhostCompletion: {
    var typed = String(draft || "")
    if (typed.length === 0) return showingStickyPlaceholder ? "" : activeGhostSuggestion
    var low = typed.toLowerCase()
    var active = activeGhostSuggestion
    if (active.length > typed.length && active.toLowerCase().indexOf(low) === 0) return active
    for (var i = 0; i < inlineSuggestions.length; i++) {
      var s = inlineSuggestions[i]
      if (s.length > typed.length && s.toLowerCase().indexOf(low) === 0) return s
    }
    return ""
  }

  readonly property string matchingGhostSuffix: {
    var typed = String(draft || "")
    var full = matchingGhostCompletion
    if (typed.length === 0 || full.length <= typed.length) return ""
    return full.substring(typed.length)
  }

  // Støttede språk i Omarchy
  readonly property var supportedLocales: [
    { code: "auto", label: "Auto (System)" },
    { code: "en",   label: "English (EN)" },
    { code: "no",   label: "Norsk (NO)" },
    { code: "sv",   label: "Svenska (SV)" },
    { code: "da",   label: "Dansk (DA)" },
    { code: "de",   label: "Deutsch (DE)" },
    { code: "fr",   label: "Français (FR)" },
    { code: "es",   label: "Español (ES)" },
    { code: "pt",   label: "Português (PT)" },
    { code: "it",   label: "Italiano (IT)" },
    { code: "pl",   label: "Polski (PL)" },
    { code: "ja",   label: "日本語 (JA)" },
    { code: "zh",   label: "中文 (ZH)" }
  ]

  readonly property string activeLang: {
    if (lang !== "auto") return lang
    if (sysLang !== "") return sysLang
    var sys = String(Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "en").toLowerCase()
    if (sys.indexOf("nb") === 0 || sys.indexOf("nn") === 0 || sys.indexOf("no") === 0) return "no"
    var prefixes = ["sv", "da", "de", "fr", "es", "pt", "it", "pl", "ja", "zh"]
    for (var i = 0; i < prefixes.length; i++) {
      if (sys.indexOf(prefixes[i]) === 0) return prefixes[i]
    }
    if (/[æøåÆØÅ]/.test(customContext)) return "no"
    return "en"
  }

  readonly property string localeDisplayLabel: {
    for (var i = 0; i < supportedLocales.length; i++) {
      if (supportedLocales[i].code === lang) {
        if (lang === "auto") return "Auto (" + activeLang.toUpperCase() + ")"
        return supportedLocales[i].label
      }
    }
    return lang.toUpperCase()
  }

  readonly property var i18nTable: ({
    scanning:   { en: "SCANNING…", no: "ANALYSERER…", sv: "ANALYSERAR…", da: "ANALYSERER…", de: "ANALYSIERT…", fr: "ANALYSE…", es: "ANALIZANDO…", pt: "ANALISANDO…", it: "ANALISI…", pl: "ANALIZA…", ja: "解析中…", zh: "分析中…" },
    paused:     { en: "PAUSED", no: "PAUSET", sv: "PAUSAD", da: "PAUSET", de: "PAUSIERT", fr: "EN PAUSE", es: "PAUSADO", pt: "PAUSADO", it: "IN PAUSA", pl: "WSTRZYMANO", ja: "一時停止", zh: "已暂停" },
    answered:   { en: "DONE", no: "KLART", sv: "KLART", da: "KLAR", de: "FERTIG", fr: "PRÊT", es: "LISTO", pt: "PRONTO", it: "PRONTO", pl: "GOTOWE", ja: "完了", zh: "完成" },
    ready:      { en: "READY", no: "KLAR", sv: "REDO", da: "KLAR", de: "BEREIT", fr: "PRÊT", es: "LISTO", pt: "PRONTO", it: "PRONTO", pl: "GOTOWY", ja: "準備完了", zh: "就绪" },
    autoOn:     { en: "AUTO: ON", no: "AUTO: PÅ", sv: "AUTO: PÅ", da: "AUTO: TIL", de: "AUTO: AN", fr: "AUTO: ON", es: "AUTO: SÍ", pt: "AUTO: ON", it: "AUTO: ON", pl: "AUTO: WŁ", ja: "自動: ON", zh: "自动: 开" },
    autoOff:    { en: "AUTO: OFF", no: "AUTO: AV", sv: "AUTO: AV", da: "AUTO: FRA", de: "AUTO: AUS", fr: "AUTO: OFF", es: "AUTO: NO", pt: "AUTO: OFF", it: "AUTO: OFF", pl: "AUTO: WYŁ", ja: "自動: OFF", zh: "自动: 关" },
    resume:     { en: "Resume", no: "Fortsett", sv: "Fortsätt", da: "Fortsæt", de: "Weiter", fr: "Reprendre", es: "Reanudar", pt: "Retomar", it: "Riprendi", pl: "Wznów", ja: "再開", zh: "继续" },
    pause:      { en: "Pause", no: "Pause", sv: "Paus", da: "Pause", de: "Pause", fr: "Pause", es: "Pausa", pt: "Pausa", it: "Pausa", pl: "Pauza", ja: "停止", zh: "暂停" },
    stop:       { en: "Stop", no: "Stopp", sv: "Stopp", da: "Stop", de: "Stopp", fr: "Arrêter", es: "Detener", pt: "Parar", it: "Ferma", pl: "Stop", ja: "中止", zh: "停止" },
    image:      { en: "Image", no: "Bilde", sv: "Bild", da: "Billede", de: "Bild", fr: "Image", es: "Imagen", pt: "Imagem", it: "Immagine", pl: "Obraz", ja: "画像", zh: "图像" },
    hideImage:  { en: "Hide Image", no: "Skjul bilde", sv: "Dölj bild", da: "Skjul billede", de: "Bild ausblenden", fr: "Masquer", es: "Ocultar", pt: "Ocultar", it: "Nascondi", pl: "Ukryj", ja: "隠す", zh: "隐藏图像" },
    doneEdit:   { en: "Done Editing", no: "Ferdig med redigering", sv: "Klar med redigering", da: "Færdig", de: "Fertig", fr: "Terminé", es: "Listo", pt: "Concluído", it: "Fatto", pl: "Gotowe", ja: "編集完了", zh: "完成编辑" },
    editMsg:    { en: "Editing in Omasnap. Save there to update.", no: "Redigerer i Omasnap. Lagre der for å oppdatere.", sv: "Redigerar i Omasnap. Spara där för att uppdatera.", da: "Redigerer i Omasnap. Gem der for at opdatere.", de: "Bearbeitung in Omasnap. Speichern zum Aktualisieren.", fr: "Édition dans Omasnap. Enregistrez pour mettre à jour.", es: "Editando en Omasnap. Guarda allí para actualizar.", pt: "Editando no Omasnap. Salve lá para atualizar.", it: "Modifica in Omasnap. Salva per aggiornare.", pl: "Edycja w Omasnap. Zapisz, aby zaktualizować.", ja: "Omasnapで編集中。保存すると更新されます。", zh: "正在 Omasnap 中编辑，保存后自动更新。" },
    stealth:    { en: "Stealth", no: "Stille", sv: "Tyst", da: "Stille", de: "Still", fr: "Discret", es: "Sigilo", pt: "Discreto", it: "Silenzioso", pl: "Cichy", ja: "ステルス", zh: "静默" },
    stealthOn:  { en: "Stealth: ON", no: "Stille: PÅ", sv: "Tyst: PÅ", da: "Stille: TIL", de: "Still: AN", fr: "Discret: ON", es: "Sigilo: SÍ", pt: "Discreto: ON", it: "Silenzioso: ON", pl: "Cichy: WŁ", ja: "ステルス: ON", zh: "静默: 开" },
    noResponse: { en: "No response from model.", no: "Ingen respons fra modellen.", sv: "Inget svar från modellen.", da: "Intet svar fra modellen.", de: "Keine Antwort vom Modell.", fr: "Aucune réponse du modèle.", es: "Sin respuesta del modelo.", pt: "Sem resposta do modelo.", it: "Nessuna risposta dal modello.", pl: "Brak odpowiedzi od modelu.", ja: "モデルから応答がありませんでした。", zh: "模型未返回响应。" },
    reasonOn:   { en: "Reasoning: ON", no: "Resonnering: PÅ", sv: "Resonemang: PÅ", da: "Ræsonnement: TIL", de: "Begründung: AN", fr: "Raisonnement: ON", es: "Razonamiento: SÍ", pt: "Raciocínio: ON", it: "Ragionamento: ON", pl: "Tok myślenia: WŁ", ja: "推論表示: ON", zh: "推理过程: 开" },
    reasonOff:  { en: "Reasoning: OFF", no: "Resonnering: AV", sv: "Resonemang: AV", da: "Ræsonnement: FRA", de: "Begründung: AUS", fr: "Raisonnement: OFF", es: "Razonamiento: NO", pt: "Raciocínio: OFF", it: "Ragionamento: OFF", pl: "Tok myślenia: WYŁ", ja: "推論表示: OFF", zh: "推理过程: 关" },
    arrow:      { en: "Arrow", no: "Pil", sv: "Pil", da: "Pil", de: "Pfeil", fr: "Flèche", es: "Flecha", pt: "Seta", it: "Freccia", pl: "Strzałka", ja: "矢印", zh: "箭头" },
    box:        { en: "Box", no: "Boks", sv: "Ruta", da: "Boks", de: "Kasten", fr: "Boîte", es: "Caja", pt: "Caixa", it: "Riquadro", pl: "Ramka", ja: "枠", zh: "方框" },
    crop:       { en: "Crop", no: "Beskjær", sv: "Beskär", da: "Beskær", de: "Zuschneiden", fr: "Recadrer", es: "Recortar", pt: "Cortar", it: "Ritaglia", pl: "Przytnij", ja: "切り抜き", zh: "裁剪" },
    applyCrop:  { en: "Apply Crop", no: "Bruk utsnitt", sv: "Använd beskärning", da: "Brug udsnit", de: "Anwenden", fr: "Appliquer", es: "Aplicar", pt: "Aplicar", it: "Applica", pl: "Zastosuj", ja: "適用", zh: "应用裁剪" },
    clear:      { en: "Clear", no: "Nullstill", sv: "Rensa", da: "Nulstil", de: "Löschen", fr: "Effacer", es: "Limpiar", pt: "Limpar", it: "Cancella", pl: "Wyczyść", ja: "クリア", zh: "清除" },
    inspecting: { en: " is inspecting the screenshot…", no: " analyserer skjermbildet…", sv: " analyserar skärmbilden…", da: " analyserer skærmbilledet…", de: " analysiert das Bildschirmfoto…", fr: " analyse la capture d'écran…", es: " está analizando la captura…", pt: " está analisando a captura…", it: " sta analizzando lo screenshot…", pl: " analizuje zrzut ekranu…", ja: " がスクリーンショットを解析中…", zh: " 正在分析截图…" },
    copy:       { en: "Copy", no: "Kopier", sv: "Kopiera", da: "Kopiér", de: "Kopieren", fr: "Copier", es: "Copiar", pt: "Copiar", it: "Copia", pl: "Kopiuj", ja: "コピー", zh: "复制" },
    copied:     { en: "Copied", no: "Kopiert", sv: "Kopierad", da: "Kopieret", de: "Kopiert", fr: "Copié", es: "Copiado", pt: "Copiado", it: "Copiato", pl: "Skopiowano", ja: "コピー済", zh: "已复制" },
    save:       { en: "Save", no: "Lagre", sv: "Spara", da: "Gem", de: "Speichern", fr: "Enregistrer", es: "Guardar", pt: "Salvar", it: "Salva", pl: "Zapisz", ja: "保存", zh: "保存" },
    saved:      { en: "Saved", no: "Lagret", sv: "Sparad", da: "Gemt", de: "Gespeichert", fr: "Enregistré", es: "Guardado", pt: "Salvo", it: "Salvato", pl: "Zapisano", ja: "保存済", zh: "已保存" },
    savePathHint:{ en: "~/Documents/aeye-note.txt (or .md, .pdf, .html, .json, any path…)", no: "~/Documents/aeye-notat.txt (eller .md, .pdf, .html, .json, valgfri sti…)", sv: "~/Documents/aeye-note.txt (eller .md, .pdf, .html, .json…)", da: "~/Documents/aeye-note.txt (eller .md, .pdf, .html, .json…)", de: "~/Documents/aeye-note.txt (oder .md, .pdf, .html, .json…)", fr: "~/Documents/aeye-note.txt (ou .md, .pdf, .html, .json…)", es: "~/Documents/aeye-note.txt (o .md, .pdf, .html, .json…)", pt: "~/Documents/aeye-note.txt (ou .md, .pdf, .html, .json…)", it: "~/Documents/aeye-note.txt (o .md, .pdf, .html, .json…)", pl: "~/Documents/aeye-note.txt (lub .md, .pdf, .html, .json…)", ja: "~/Documents/aeye-note.txt（.md/.pdf/.html/.json等）", zh: "~/Documents/aeye-note.txt（支持 .md/.pdf/.html/.json 或任意路径…）" },
    tipSave:    { en: "Export answer to any file (.txt, .md, .pdf, .html, .json, or custom path)", no: "Eksporter svaret til valgfri fil (.txt, .md, .pdf, .html, .json eller egen sti)", sv: "Exportera svaret till valfri fil (.txt, .md, .pdf, .html, .json)", da: "Eksportér svaret til valgfri fil (.txt, .md, .pdf, .html, .json)", de: "Antwort in beliebige Datei exportieren (.txt, .md, .pdf, .html, .json)", fr: "Exporter la réponse vers un fichier (.txt, .md, .pdf, .html, .json)", es: "Exportar respuesta a cualquier archivo (.txt, .md, .pdf, .html, .json)", pt: "Exportar resposta para qualquer arquivo (.txt, .md, .pdf, .html, .json)", it: "Esporta la risposta in qualsiasi file (.txt, .md, .pdf, .html, .json)", pl: "Eksportuj odpowiedź do pliku (.txt, .md, .pdf, .html, .json)", ja: "回答を任意のファイル形式で保存（.txt/.md/.pdf/.html/.json）", zh: "导出回答到任意文件（.txt/.md/.pdf/.html/.json 等）" },
    fixCli:     { en: "Fix in CLI", no: "Fiks i CLI", sv: "Fixa i CLI", da: "Ret i CLI", de: "Im CLI fixen", fr: "Corriger en CLI", es: "Corregir en CLI", pt: "Corrigir no CLI", it: "Risolvi in CLI", pl: "Napraw w CLI", ja: "CLIで修正", zh: "在 CLI 中修复" },
    tipFixCli:  { en: "Hand off screenshot + System Debug diagnosis to interactive omarchy-agent to review and apply fixes", no: "Send skjermbildet og System Debug-analysen til interaktiv omarchy-agent for å gå gjennom og fikse", sv: "Skicka diagnosen till interaktiv omarchy-agent för åtgärd", da: "Send diagnosen til interaktiv omarchy-agent til rettelse", de: "Diagnose an interaktiven omarchy-agent zur Behebung übergeben", fr: "Transférer le diagnostic vers omarchy-agent pour corriger", es: "Enviar diagnóstico a omarchy-agent para revisar y corregir", pt: "Enviar diagnóstico para omarchy-agent revisar e corrigir", it: "Invia diagnosi a omarchy-agent per applicare le correzioni", pl: "Przekaż diagnozę do interaktywnego omarchy-agent", ja: "診断結果を対話型 omarchy-agent に渡して修正する", zh: "将截图和诊断交接给交互式 omarchy-agent 审查并修复" },
    tipSysDebugHud: { en: "System Debug ON — read-only diagnostics (journalctl, failed units, Hyprland, disk/RAM) attached. Click to disable.", no: "System Debug PÅ — lesebeskyttet diagnostikk (journalctl, feilede tjenester, Hyprland, disk/RAM) legges ved. Klikk for å slå av.", sv: "System Debug PÅ — skrivskyddad diagnostik bifogas. Klicka för att stänga av.", da: "System Debug TIL — skrivebeskyttet diagnostik vedhæftes. Klik for at slå fra.", de: "System-Debug AN — Nur-Lese-Diagnose wird angehängt. Klicken zum Ausschalten.", fr: "System Debug ON — diagnostic lecture seule joint. Cliquer pour désactiver.", es: "System Debug SÍ — diagnóstico de solo lectura adjunto. Clic para desactivar.", pt: "System Debug ON — diagnóstico somente leitura anexado. Clique para desativar.", it: "System Debug ON — diagnostica sola lettura allegata. Clicca per disattivare.", pl: "System Debug WŁ — diagnostyka tylko do odczytu. Kliknij, aby wyłączyć.", ja: "システムデバッグON — 読み取り専用診断を添付。クリックでOFF。", zh: "系统调试已开启 — 附加只读系统诊断。点击关闭。" },
    pin:        { en: "+ Pin", no: "+ Lagre", sv: "+ Fäst", da: "+ Fastgør", de: "+ Pin", fr: "+ Épingler", es: "+ Fijar", pt: "+ Fixar", it: "+ Fissa", pl: "+ Przypnij", ja: "+ 保存", zh: "+ 固定" },
    send:       { en: "Send", no: "Send", sv: "Skicka", da: "Send", de: "Senden", fr: "Envoyer", es: "Enviar", pt: "Enviar", it: "Invia", pl: "Wyślij", ja: "送信", zh: "发送" },
    placeholder:{ en: "Ask about screenshot…", no: "Spør om skjermbildet…", sv: "Fråga om bilden…", da: "Spørg om billedet…", de: "Frage zum Bild…", fr: "Question sur l'image…", es: "Pregunta sobre la captura…", pt: "Pergunte sobre a imagem…", it: "Chiedi dell'immagine…", pl: "Zapytaj o zrzut…", ja: "画像について質問…", zh: "询问关于截图的问题…" },
    defaultHint:{ en: "Tip: Use 📌 for sticky prompts, Tab to fill gray suggestions, or click a message for Select/Save/Copy.", no: "Tips: Bruk 📌 for sticky prompts, Tab for grå forslag, eller klikk en melding for Velg/Lagre/Kopier.", sv: "Tips: Använd 📌 för sticky prompts, Tab för grå förslag eller klicka på ett meddelande.", da: "Tip: Brug 📌 til sticky prompts, Tab til grå forslag eller klik på en besked.", de: "Tipp: 📌 für Sticky-Prompts, Tab für graue Vorschläge oder Nachricht anklicken.", fr: "Astuce : 📌 pour les prompts persistants, Tab pour les suggestions ou cliquez sur un message.", es: "Consejo: usa 📌 para prompts fijos, Tab para sugerencias o haz clic en un mensaje.", pt: "Dica: use 📌 para prompts fixos, Tab para sugestões ou clique na mensagem.", it: "Consiglio: usa 📌 per i prompt fissi, Tab per i suggerimenti o clicca sul messaggio.", pl: "Wskazówka: 📌 dla przypiętych promptów, Tab dla podpowiedzi lub kliknij wiadomość.", ja: "ヒント: 📌でスティッキー設定、Tabで候補入力、メッセージクリックで操作表示。", zh: "提示：📌 设置常驻提示词，Tab 补全灰色建议，点击消息显示操作。" },
    tipStatusReady:    { en: "Screenshot loaded — type a question or turn Auto ON to analyze", no: "Skjermbilde klart — skriv et spørsmål eller skru på Auto for analyse", sv: "Skärmbild klar — skriv en fråga eller slå på Auto för analys", da: "Skærmbillede klar — skriv et spørgsmål eller slå Auto til", de: "Screenshot bereit — Frage stellen oder Auto einschalten", fr: "Capture prête — posez une question ou activez Auto", es: "Captura lista — escribe una pregunta o activa Auto", pt: "Captura pronta — faça uma pergunta ou ative Auto", it: "Screenshot pronto — fai una domanda o attiva Auto", pl: "Zrzut gotowy — zadaj pytanie lub włącz Auto", ja: "準備完了 — 質問を入力するか自動解析をONにしてください", zh: "截图就绪 — 输入问题或开启自动分析" },
    tipStatusScanning: { en: "AI model is currently analyzing the screenshot", no: "AI-modellen analyserer skjermbildet nå", sv: "AI-modellen analyserar skärmbilden nu", da: "AI-modellen analyserer skærmbilledet nu", de: "Das KI-Modell analysiert das Bildschirmfoto", fr: "Le modèle IA analyse la capture d'écran", es: "El modelo de IA está analizando la captura", pt: "O modelo de IA está analisando a captura", it: "Il modello IA sta analizzando lo screenshot", pl: "Model AI analizuje zrzut ekranu", ja: "AIモデルがスクリーンショットを解析中です", zh: "AI模型正在分析截图" },
    tipStatusPaused:   { en: "Analysis is paused — click Resume to continue", no: "Analysen er pauset — trykk Fortsett for å kjøre videre", sv: "Analysen är pausad — klicka Fortsätt för att fortsätta", da: "Analysen er pauset — klik Fortsæt for at fortsætte", de: "Analyse pausiert — auf Weiter klicken zum Fortfahren", fr: "Analyse en pause — cliquez sur Reprendre", es: "Análisis pausado — pulsa Reanudar para continuar", pt: "Análise pausada — clique em Retomar", it: "Analisi in pausa — clicca Riprendi", pl: "Analiza wstrzymana — kliknij Wznów", ja: "解析を一時停止中 — 「再開」で続行します", zh: "分析已暂停 — 点击“继续”恢复" },
    tipStatusViewed:   { en: "Answer ready — ask a follow-up or copy the result", no: "Svar klart — still oppfølgingsspørsmål eller kopier svaret", sv: "Svar klart — ställ en följdfråga eller kopiera svaret", da: "Svar klar — stil et opfølgningsspørgsmål eller kopiér", de: "Antwort bereit — Rückfrage stellen oder kopieren", fr: "Réponse prête — posez une suite ou copiez", es: "Respuesta lista — pregunta más o copia el resultado", pt: "Resposta pronta — faça outra pergunta ou copie", it: "Risposta pronta — fai un'altra domanda o copia", pl: "Odpowiedź gotowa — dopytaj lub skopiuj wynik", ja: "回答完了 — 追加質問するか結果をコピーできます", zh: "回答就绪 — 可继续追问或复制结果" },
    tipStatusIdle:     { en: "No screenshot loaded — press Super+Shift+Print to capture", no: "Ingen skjermbilde lastet — trykk Super+Shift+Print for å ta ett", sv: "Ingen skärmbild — tryck Super+Shift+Print för att fånga", da: "Intet skærmbillede — tryk Super+Shift+Print", de: "Kein Bild geladen — Super+Shift+Print zum Aufnehmen", fr: "Aucune capture — appuyez sur Super+Shift+Print", es: "Sin captura — pulsa Super+Shift+Print", pt: "Sem captura — pressione Super+Shift+Print", it: "Nessuno screenshot — premi Super+Shift+Print", pl: "Brak zrzutu — naciśnij Super+Shift+Print", ja: "画像なし — Super+Shift+Print でキャプチャ", zh: "未加载截图 — 按 Super+Shift+Print 截取" },
    tipAuto:           { en: "Recommended for quick lookups: analyzes immediately on capture, gives a summary, and fills gray inline follow-up suggestions in the input bar (Tab to fill, ↑↓ to cycle). Turn OFF to annotate or type first.", no: "Smart for rask hjelp: analyserer bildet med én gang, gir en kort oppsummering og viser grå oppfølgingsforslag rett i skrivefeltet (Tab for å fylle inn, ↑↓ for å bla). Slå AV hvis du vil tegne eller spørre først.", sv: "Smart för snabb hjälp: analyserar direkt vid fångst, ger sammanfattning och visar grå följdfrågor i skrivfältet (Tab för att välja, ↑↓ för att bläddra). Stäng AV om du vill rita eller skriva först.", da: "Smart til hurtig hjælp: analyserer med det samme, giver et resumé og viser grå forslag i skrivefeltet (Tab for at udfylde, ↑↓ for at skifte). Slå FRA hvis du vil tegne eller skrive først.", de: "Empfohlen für schnelle Antworten: analysiert sofort, fasst zusammen und zeigt graue Rückfragen direkt im Eingabefeld (Tab übernimmt, ↑↓ wechselt). Ausschalten, um erst zu markieren oder zu fragen.", fr: "Idéal pour aller vite : analyse dès la capture, résume et affiche des suggestions grisées dans le champ (Tab pour remplir, ↑↓ pour changer). Désactivez pour annoter ou écrire d'abord.", es: "Ideal para consultas rápidas: analiza al instante, resume y muestra sugerencias en gris dentro del campo (Tab para rellenar, ↑↓ para cambiar). Desactívalo si prefieres anotar o escribir primero.", pt: "Ótimo para consultas rápidas: analisa na hora, resume e mostra sugestões em cinza no campo de texto (Tab preenche, ↑↓ alterna). Desative se preferir anotar ou perguntar antes.", it: "Consigliato per risposte rapide: analizza subito, riassume e mostra suggerimenti in grigio nel campo (Tab compila, ↑↓ cambia). Disattiva per annotare o scrivere prima.", pl: "Polecane do szybkiej pomocy: analizuje od razu, podsumowuje i pokazuje szare podpowiedzi w polu wpisu (Tab uzupełnia, ↑↓ przełącza). Wyłącz, jeśli wolisz najpierw zaznaczyć lub napisać.", ja: "素早い確認に便利：撮影直後に要約し、入力欄にグレーの追質問候補を表示します（Tabで確定・↑↓で切替）。先に矢印描画や入力をしたい場合はOFFにしてください。", zh: "适合快速查看：截图后立即总结，并在输入框内显示灰色追问建议（Tab 补全，↑↓ 切换）。如需先标注或手写问题可关闭。" },
    tipModelPill:      { en: "Click to cycle through available AI vision models", no: "Klikk for å bytte mellom tilgjengelige AI-modeller", sv: "Klicka för att växla mellan AI-modeller", da: "Klik for at skifte mellem AI-modeller", de: "Klicken, um zwischen den KI-Modellen zu wechseln", fr: "Cliquez pour changer de modèle IA", es: "Haz clic para cambiar entre modelos de IA", pt: "Clique para alternar entre os modelos de IA", it: "Clicca per cambiare modello IA", pl: "Kliknij, aby przełączyć model AI", ja: "クリックでAIビジョンモデルを切り替え", zh: "点击切换可用的 AI 视觉模型" },
    tipStealth:        { en: "Stealth mode: analyze silently in background and notify without opening HUD", no: "Stillemodus: analyser i bakgrunnen og vis svaret som varsel uten vindu", sv: "Tyst läge: analysera i bakgrunden och visa svar som notis utan fönster", da: "Stilletilstand: analysér i baggrunden og vis svar som notifikation", de: "Still-Modus: im Hintergrund analysieren und als Benachrichtigung anzeigen", fr: "Mode discret : analyser en arrière-plan et afficher une notification", es: "Modo sigilo: analiza en segundo plano y avisa sin abrir la ventana", pt: "Modo discreto: analisa em segundo plano e notifica sem abrir a janela", it: "Modalità silenziosa: analizza in background e notifica senza finestra", pl: "Tryb cichy: analizuj w tle i pokaż wynik jako powiadomienie", ja: "ステルスモード: ウィンドウを開かずバックグラウンド解析し通知で表示", zh: "静默模式：后台静默分析并通过通知显示结果" },
    tipImage:          { en: "Show or hide screenshot preview and arrow/box/crop tools", no: "Vis eller skjul forhåndsvisning og verktøy for pil, boks og beskjæring", sv: "Visa eller dölj förhandsvisning och rit-/beskärningsverktyg", da: "Vis eller skjul forhåndsvisning og tegne-/beskæringsværktøjer", de: "Vorschau sowie Pfeil-, Rahmen- und Zuschneidewerkzeuge ein-/ausblenden", fr: "Afficher ou masquer l'aperçu et les outils d'annotation/recadrage", es: "Mostrar u ocultar la vista previa y herramientas de anotación/recorte", pt: "Mostrar ou ocultar pré-visualização e ferramentas de anotação/recorte", it: "Mostra o nascondi l'anteprima e gli strumenti di annotazione/ritaglio", pl: "Pokaż lub ukryj podgląd oraz narzędzia strzałki, ramki i przycinania", ja: "プレビューと矢印・枠・切り抜きツールを表示/非表示", zh: "显示或隐藏截图预览与标注/裁剪工具" },
    tipOmasnap:        { en: "Open screenshot in Omasnap for full annotation editing", no: "Åpne skjermbildet i Omasnap for full redigering", sv: "Öppna skärmbilden i Omasnap för full redigering", da: "Åbn skærmbilledet i Omasnap til fuld redigering", de: "Screenshot in Omasnap für vollständige Bearbeitung öffnen", fr: "Ouvrir la capture dans Omasnap pour l'édition complète", es: "Abrir la captura en Omasnap para edición completa", pt: "Abrir a captura no Omasnap para edição completa", it: "Apri lo screenshot in Omasnap per la modifica completa", pl: "Otwórz zrzut ekranu w Omasnap do pełnej edycji", ja: "Omasnapで開いてフル編集する", zh: "在 Omasnap 中打开以进行完整编辑" },
    tipCli:            { en: "Hand off image & conversation to your terminal agent (omarchy-agent)", no: "Send bildet og samtalen videre til terminal-agenten (omarchy-agent)", sv: "Skicka vidare bild och konversation till terminal-agenten", da: "Send billede og samtale videre til terminal-agenten", de: "Bild und Verlauf an den Terminal-Agenten übergeben", fr: "Transférer l'image et le contexte vers l'agent terminal", es: "Continuar con la imagen y el contexto en el agente de terminal", pt: "Continuar a conversa com a imagem no agente de terminal", it: "Continua con immagine e contesto nell'agente da terminale", pl: "Przekaż obraz i rozmowę do agenta w terminalu", ja: "画像と会話履歴をターミナルエージェントに引き継ぐ", zh: "将图像和对话上下文交接给终端代理" },
    tipSettings:       { en: "Open settings for AI models, reasoning and language (Tab)", no: "Åpne innstillinger for AI-modell, resonnering og språk (Tab)", sv: "Öppna inställningar för modell, resonemang och språk (Tab)", da: "Åbn indstillinger for model, ræsonnement og sprog (Tab)", de: "Einstellungen für Modelle, Begründung und Sprache öffnen (Tab)", fr: "Ouvrir les paramètres de modèle, raisonnement et langue (Tab)", es: "Abrir ajustes de modelos, razonamiento e idioma (Tab)", pt: "Abrir configurações de modelos, raciocínio e idioma (Tab)", it: "Apri impostazioni per modelli, ragionamento e lingua (Tab)", pl: "Otwórz ustawienia modeli, toku myślenia i języka (Tab)", ja: "モデル・推論・言語設定を開く（Tab）", zh: "打开模型、推理与语言设置（Tab）" },
    tipClose:          { en: "Close Aeye HUD (Esc)", no: "Lukk Aeye-vinduet (Esc)", sv: "Stäng Aeye (Esc)", da: "Luk Aeye (Esc)", de: "Aeye schließen (Esc)", fr: "Fermer Aeye (Esc)", es: "Cerrar Aeye (Esc)", pt: "Fechar o Aeye (Esc)", it: "Chiudi Aeye (Esc)", pl: "Zamknij Aeye (Esc)", ja: "Aeye を閉じる（Esc）", zh: "关闭 Aeye（Esc）" },
    tipDoneEdit:       { en: "Return to Aeye and reload the edited screenshot", no: "Gå tilbake til Aeye og last inn det redigerte skjermbildet", sv: "Återgå till Aeye och ladda om den redigerade bilden", da: "Vend tilbage til Aeye og genindlæs det redigerede billede", de: "Zurück zu Aeye und bearbeitetes Bild neu laden", fr: "Revenir à Aeye et recharger l'image modifiée", es: "Volver a Aeye y recargar la imagen editada", pt: "Voltar ao Aeye e recarregar a imagem editada", it: "Torna a Aeye e ricarica l'immagine modificata", pl: "Wróć do Aeye i przeładuj edytowany zrzut", ja: "Aeyeに戻り編集後の画像を再読み込み", zh: "返回 Aeye 并重新加载编辑后的截图" },
    tipReason:         { en: "Ask the model to state which visual detail in the image drives its answer", no: "Be modellen forklare hvilken detalj i bildet svaret bygger på", sv: "Be modellen förklara vilken detalj i bilden svaret bygger på", da: "Bed modellen forklare hvilken detalje i billedet svaret bygger på", de: "Modell nennt zuerst das ausschlaggebende Bilddetail vor der Antwort", fr: "Demander au modèle d'indiquer quel détail visuel motive sa réponse", es: "Pedir al modelo que indique qué detalle visual fundamenta su respuesta", pt: "Pedir ao modelo para explicar qual detalhe visual motiva a resposta", it: "Chiedi al modello quale dettaglio visivo guida la risposta", pl: "Poproś model o wskazanie szczegółu obrazu, na którym opiera odpowiedź", ja: "回答の根拠となった画像上の箇所を1行で示させる", zh: "让模型先说明回答所依据的图像细节" },
    tipLocale:         { en: "Switch language for both the UI and AI responses", no: "Bytt språk for både grensesnittet og AI-svarene", sv: "Byt språk för både gränssnittet och AI-svaren", da: "Skift sprog for både brugerfladen og AI-svarene", de: "Sprache für Oberfläche und KI-Antworten wechseln", fr: "Changer la langue de l'interface et des réponses IA", es: "Cambiar el idioma de la interfaz y las respuestas de la IA", pt: "Alterar o idioma da interface e das respostas da IA", it: "Cambia la lingua dell'interfaccia e delle risposte IA", pl: "Zmień język interfejsu oraz odpowiedzi AI", ja: "UIとAI回答の言語を切り替える", zh: "切换界面和 AI 回复语言" },
    tipArrow:          { en: "Draw an arrow on the image — rendered onto the shot sent to the AI", no: "Tegn en pil på bildet — blir med på bildet som sendes til AI-en", sv: "Rita en pil på bilden — följer med till AI-modellen", da: "Tegn en pil på billedet — sendes med til AI-modellen", de: "Pfeil ins Bild zeichnen — wird für die KI mitgerendert", fr: "Dessiner une flèche — incluse dans l'image envoyée à l'IA", es: "Dibuja una flecha — se incluye en la imagen enviada a la IA", pt: "Desenhe uma seta — incluída na imagem enviada à IA", it: "Disegna una freccia — inclusa nell'immagine inviata all'IA", pl: "Narysuj strzałkę — zostanie wysłana razem z obrazem do AI", ja: "画像に矢印を描画（AIに送る画像に反映されます）", zh: "在图上画箭头（会一同渲染发送给 AI）" },
    tipBox:            { en: "Draw a highlight box on the image — rendered onto the shot sent to the AI", no: "Tegn en boks på bildet — blir med på bildet som sendes til AI-en", sv: "Rita en ram på bilden — följer med till AI-modellen", da: "Tegn en boks på billedet — sendes med til AI-modellen", de: "Rahmen ins Bild zeichnen — wird für die KI mitgerendert", fr: "Dessiner un cadre — inclus dans l'image envoyée à l'IA", es: "Dibuja un recuadro — se incluye en la imagen enviada a la IA", pt: "Desenhe um quadro — incluído na imagem enviada à IA", it: "Disegna un riquadro — incluso nell'immagine inviata all'IA", pl: "Narysuj ramkę — zostanie wysłana razem z obrazem do AI", ja: "画像に枠を描画（AIに送る画像に反映されます）", zh: "在图上画方框（会一同渲染发送给 AI）" },
    tipCrop:           { en: "Drag to select a smaller region to crop before asking", no: "Dra for å merke et mindre område du vil beskjære til", sv: "Dra för att markera ett mindre område att beskära till", da: "Træk for at markere et mindre område til beskæring", de: "Bereich aufziehen, um das Bild zuzuschneiden", fr: "Glissez pour sélectionner une zone à recadrer", es: "Arrastra para seleccionar una zona y recortarla", pt: "Arraste para selecionar uma região para recortar", it: "Trascina per selezionare un'area da ritagliare", pl: "Przeciągnij, aby zaznaczyć obszar do przycięcia", ja: "ドラッグして切り抜く範囲を選択", zh: "拖动选择要裁剪的区域" },
    tipApplyCrop:      { en: "Crop the screenshot to the selected rectangle", no: "Beskjær skjermbildet til det markerte området", sv: "Beskär skärmbilden till det markerade området", da: "Beskær skærmbilledet til det markerede område", de: "Ausgewählten Bereich jetzt zuschneiden", fr: "Appliquer le recadrage sélectionné", es: "Recortar la captura al área seleccionada", pt: "Aplicar o recorte selecionado", it: "Ritaglia lo screenshot all'area selezionata", pl: "Przytnij zrzut do zaznaczonego prostokąta", ja: "選択範囲でスクリーンショットを切り抜く", zh: "将截图裁剪为选定区域" },
    tipClearMarks:     { en: "Remove all drawn arrows, boxes and crop selection", no: "Fjern alle tegnede piler, bokser og utsnitt", sv: "Ta bort alla pilar, ramar och beskärningsval", da: "Fjern alle pile, bokse og beskæringsvalg", de: "Alle Pfeile, Rahmen und den Zuschnitt entfernen", fr: "Effacer toutes les flèches, cadres et le recadrage", es: "Eliminar todas las flechas, recuadros y recorte", pt: "Remover todas as setas, quadros e recorte", it: "Rimuovi tutte le frecce, riquadri e ritagli", pl: "Usuń wszystkie strzałki, ramki i zaznaczenie", ja: "描画した矢印・枠・切り抜き選択をすべて消去", zh: "清除所有绘制的箭头、方框和裁剪框" },
    tipPause:          { en: "Pause or resume the active AI analysis", no: "Sett pågående AI-analyse på pause eller fortsett", sv: "Pausa eller återuppta pågående analys", da: "Sæt analysen på pause eller genoptag", de: "Laufende Analyse pausieren oder fortsetzen", fr: "Mettre en pause ou reprendre l'analyse", es: "Pausar o reanudar el análisis actual", pt: "Pausar ou retomar a análise ativa", it: "Metti in pausa o riprendi l'analisi", pl: "Wstrzymaj lub wznów bieżącą analizę", ja: "実行中の解析を一時停止/再開", zh: "暂停或继续当前 AI 分析" },
    tipStop:           { en: "Cancel the active AI request (Esc)", no: "Avbryt pågående AI-forespørsel (Esc)", sv: "Avbryt pågående AI-förfrågan (Esc)", da: "Annuller den igangværende forespørgsel (Esc)", de: "Laufende KI-Anfrage abbrechen (Esc)", fr: "Annuler la requête IA en cours (Esc)", es: "Cancelar la solicitud actual (Esc)", pt: "Cancelar a solicitação atual (Esc)", it: "Annulla la richiesta IA attiva (Esc)", pl: "Anuluj bieżące zapytanie AI (Esc)", ja: "実行中のAIリクエストを中止（Esc）", zh: "取消当前 AI 请求（Esc）" },
    tipCopy:           { en: "Copy the AI answer to your clipboard", no: "Kopier AI-svaret til utklippstavlen", sv: "Kopiera svaret till urklipp", da: "Kopiér svaret til udklipsholderen", de: "Antwort in die Zwischenablage kopieren", fr: "Copier la réponse dans le presse-papiers", es: "Copiar la respuesta al portapapeles", pt: "Copiar a resposta para a área de transferência", it: "Copia la risposta negli appunti", pl: "Skopiuj odpowiedź do schowka", ja: "回答をクリップボードにコピー", zh: "复制回答到剪贴板" },
    tipAiChip:         { en: "Click to use this AI-suggested follow-up question", no: "Klikk for å fylle inn dette oppfølgingsforslaget", sv: "Klicka för att använda detta förslag", da: "Klik for at bruge dette forslag", de: "Klicken, um diese vorgeschlagene Rückfrage zu übernehmen", fr: "Cliquez pour utiliser cette suggestion", es: "Haz clic para usar esta pregunta sugerida", pt: "Clique para usar esta sugestão", it: "Clicca per usare questa domanda suggerita", pl: "Kliknij, aby użyć tej podpowiedzi", ja: "クリックしてAI提案の質問を入力欄にセット", zh: "点击使用此 AI 推荐追问" },
    tipCustomChip:     { en: "Click to use pinned prompt · Right-click or × to delete", no: "Klikk for å bruke lagret spørsmål · Høyreklikk eller × for å slette", sv: "Klicka för att använda · Högerklicka eller × för att ta bort", da: "Klik for at bruge · Højreklik eller × for at slette", de: "Klicken zum Verwenden · Rechtsklick oder × zum Löschen", fr: "Cliquez pour utiliser · Clic droit ou × pour supprimer", es: "Clic para usar · Clic derecho o × para eliminar", pt: "Clique para usar · Botão direito ou × para excluir", it: "Clicca per usare · Tasto destro o × per eliminare", pl: "Kliknij, aby użyć · PPM lub × aby usunąć", ja: "クリックで使用 · 右クリックまたは×で削除", zh: "点击使用固定提示 · 右键或 × 删除" },
    tipClearInput:     { en: "Clear the input field", no: "Tøm tekstfeltet", sv: "Rensa textfältet", da: "Ryd tekstfeltet", de: "Eingabefeld leeren", fr: "Vider le champ de saisie", es: "Borrar el campo de texto", pt: "Limpar o campo de texto", it: "Svuota il campo di testo", pl: "Wyczyść pole tekstowe", ja: "入力欄をクリア", zh: "清空输入框" },
    tipPin:            { en: "Save the typed question as a permanent quick-action button", no: "Lagre spørsmålet i feltet som en fast hurtigknapp", sv: "Spara frågan som en permanent snabbknapp", da: "Gem spørgsmålet som en fast genvejsknap", de: "Eingetippte Frage als dauerhaften Schnellbutton speichern", fr: "Enregistrer la question comme bouton rapide permanent", es: "Guardar la pregunta como botón rápido permanente", pt: "Salvar a pergunta como botão rápido permanente", it: "Salva la domanda come pulsante rapido permanente", pl: "Zapisz wpisane pytanie jako stały przycisk", ja: "入力中の質問を常設のクイックボタンとして保存", zh: "将输入的问题保存为永久快捷按钮" },
    tipSend:           { en: "Send your question and screenshot to the AI (Enter)", no: "Send spørsmålet og bildet til AI-en (Enter)", sv: "Skicka frågan och bilden till AI:n (Enter)", da: "Send spørgsmålet og billedet til AI'en (Enter)", de: "Frage und Screenshot an die KI senden (Enter)", fr: "Envoyer la question et l'image à l'IA (Entrée)", es: "Enviar la pregunta y la captura a la IA (Enter)", pt: "Enviar a pergunta e a captura para a IA (Enter)", it: "Invia la domanda e lo screenshot all'IA (Invio)", pl: "Wyślij pytanie i zrzut ekranu do AI (Enter)", ja: "質問とスクリーンショットをAIに送信（Enter）", zh: "将问题和截图发送给 AI（Enter）" },
    tipModelFlash:     { en: "Gemini Flash — fast everyday vision analysis", no: "Gemini Flash — rask bildeanalyse til hverdagsbruk", sv: "Gemini Flash — snabb vardagsanalys", da: "Gemini Flash — hurtig hverdagsanalyse", de: "Gemini Flash — schnelle Alltagsanalyse", fr: "Gemini Flash — analyse visuelle rapide", es: "Gemini Flash — análisis rápido para el día a día", pt: "Gemini Flash — análise rápida do dia a dia", it: "Gemini Flash — analisi rapida quotidiana", pl: "Gemini Flash — szybka codzienna analiza", ja: "Gemini Flash — 高速な普段使い向けモデル", zh: "Gemini Flash — 快速日常视觉分析" },
    tipModelArgon:     { en: "Gemini Argon — deeper visual reasoning for complex screens", no: "Gemini Argon — dypere resonnering for komplekse skjermbilder", sv: "Gemini Argon — djupare analys för komplexa bilder", da: "Gemini Argon — dybere analyse af komplekse billeder", de: "Gemini Argon — tiefere Analyse für komplexe Inhalte", fr: "Gemini Argon — raisonnement approfondi", es: "Gemini Argon — razonamiento profundo para pantallas complejas", pt: "Gemini Argon — raciocínio profundo para telas complexas", it: "Gemini Argon — ragionamento approfondito", pl: "Gemini Argon — głębsze rozumowanie wizualne", ja: "Gemini Argon — 複雑な画面向けの深い推論モデル", zh: "Gemini Argon — 适用于复杂画面的深度推理" },
    tipModelSonnet:    { en: "Claude Sonnet 5.5 — strong for code, logs & stacktraces", no: "Claude Sonnet 5.5 — sterk på kode, logger og feilmeldinger", sv: "Claude Sonnet 5.5 — stark på kod, loggar och fel", da: "Claude Sonnet 5.5 — stærk til kode, logs og fejl", de: "Claude Sonnet 5.5 — stark bei Code, Logs & Stacktraces", fr: "Claude Sonnet 5.5 — idéal pour code et erreurs", es: "Claude Sonnet 5.5 — ideal para código y errores", pt: "Claude Sonnet 5.5 — ótimo para código e logs", it: "Claude Sonnet 5.5 — ottimo per codice ed errori", pl: "Claude Sonnet 5.5 — świetny do kodu i logów", ja: "Claude Sonnet 5.5 — コード・ログ・エラー解析に強い", zh: "Claude Sonnet 5.5 — 擅长代码、日志和报错分析" },
    tipModelGrok:      { en: "Grok 4.7 — direct xAI vision model", no: "Grok 4.7 — direkte xAI-visjonsmodell", sv: "Grok 4.7 — direkt xAI-modell", da: "Grok 4.7 — direkte xAI-model", de: "Grok 4.7 — direktes xAI-Modell", fr: "Grok 4.7 — modèle vision direct de xAI", es: "Grok 4.7 — modelo directo de xAI", pt: "Grok 4.7 — modelo direto da xAI", it: "Grok 4.7 — modello diretto xAI", pl: "Grok 4.7 — bezpośredni model xAI", ja: "Grok 4.7 — xAIのダイレクトモデル", zh: "Grok 4.7 — xAI 直连视觉模型" },
    tipModelOpenai:    { en: "GPT-4o — OpenAI multimodal vision model", no: "GPT-4o — OpenAIs multimodale visjonsmodell", sv: "GPT-4o — OpenAIs multimodala modell", da: "GPT-4o — OpenAIs multimodale model", de: "GPT-4o — multimodales OpenAI-Modell", fr: "GPT-4o — modèle vision d'OpenAI", es: "GPT-4o — modelo visual de OpenAI", pt: "GPT-4o — modelo visual da OpenAI", it: "GPT-4o — modello visivo di OpenAI", pl: "GPT-4o — multimodalny model OpenAI", ja: "GPT-4o — OpenAIのマルチモーダルモデル", zh: "GPT-4o — OpenAI 多模态视觉模型" },
    tipModelQwen:      { en: "Qwen VL Max — Alibaba's vision model, strong OCR & UI understanding", no: "Qwen VL Max — Alibabas visjonsmodell, sterk OCR og UI-forståelse", sv: "Qwen VL Max — Alibabas visuella modell, stark OCR & UI-förståelse", da: "Qwen VL Max — Alibabas visuelle model, stærk OCR & UI-forståelse", de: "Qwen VL Max — Alibabas Visionsmodell, starke OCR & UI-Verständnis", fr: "Qwen VL Max — modèle vision d'Alibaba, fort OCR & compréhension UI", es: "Qwen VL Max — modelo visual de Alibaba, fuerte OCR y comprensión UI", pt: "Qwen VL Max — modelo visual da Alibaba, forte OCR e compreensão UI", it: "Qwen VL Max — modello visivo di Alibaba, forte OCR e comprensione UI", pl: "Qwen VL Max — model wizyjny Alibaba, mocny OCR i rozumienie UI", ja: "Qwen VL Max — Alibabaの視覚モデル、強力なOCR＆UI理解", zh: "Qwen VL Max — 阿里巴巴视觉模型，强大的OCR和UI理解能力" },
    tipMinimize:       { en: "Minimize to top bar — keep running in background and notify when ready", no: "Minimer til toppbaren — la analysen kjøre i bakgrunnen og få varsel når klar", sv: "Minimera till toppanelen — fortsätt i bakgrunden och avisera när klart", da: "Minimer til topbaren — fortsæt i baggrunden og giv besked når klar", de: "In die Top-Bar minimieren — läuft im Hintergrund weiter", fr: "Réduire dans la barre — continue en arrière-plan et notifie", es: "Minimizar a la barra — sigue en segundo plano y avisa al terminar", pt: "Minimizar para a barra — continua em segundo plano e notifica", it: "Riduci nella barra — continua in background e notifica", pl: "Minimalizuj do paska — działa w tle i powiadamia po zakończeniu", ja: "バーに最小化（バックグラウンド実行し完了時に通知）", zh: "最小化到顶栏（后台继续运行并在完成后通知）" },
    notifReadyTitle:   { en: "Answer ready", no: "Svar klart", sv: "Svar klart", da: "Svar klar", de: "Antwort bereit", fr: "Réponse prête", es: "Respuesta lista", pt: "Resposta pronta", it: "Risposta pronta", pl: "Odpowiedź gotowa", ja: "回答完了", zh: "回答就绪" },
    notifReadyBody:    { en: "Click to open Aeye and read the answer.", no: "Klikk for å åpne Aeye og lese svaret.", sv: "Klicka för att öppna Aeye och läsa svaret.", da: "Klik for at åbne Aeye og læse svaret.", de: "Klicken, um Aeye zu öffnen und die Antwort zu lesen.", fr: "Cliquez pour ouvrir Aeye et lire la réponse.", es: "Haz clic para abrir Aeye y leer la respuesta.", pt: "Clique para abrir o Aeye e ler a resposta.", it: "Clicca per aprire Aeye e leggere la risposta.", pl: "Kliknij, aby otworzyć Aeye i przeczytać odpowiedź.", ja: "クリックして Aeye を開き回答を表示します。", zh: "点击打开 Aeye 查看回答。" },
    notifOpenBtn:      { en: "View Answer", no: "Vis svar", sv: "Visa svar", da: "Vis svar", de: "Antwort ansehen", fr: "Voir la réponse", es: "Ver respuesta", pt: "Ver resposta", it: "Mostra risposta", pl: "Zobacz odpowiedź", ja: "回答を表示", zh: "查看回答" },
    tipFullscreen:     { en: "Toggle fullscreen mode (Esc to exit)", no: "Fullskjermmodus på/av (Esc for å gå ut)", sv: "Växla helskärmsläge", da: "Skift fuldskærm", de: "Vollbild umschalten", fr: "Basculer plein écran", es: "Pantalla completa", pt: "Tela cheia", it: "Schermo intero", pl: "Pełny ekran", ja: "全画面表示の切替", zh: "切换全屏模式" },
    tipZoomIn:         { en: "Zoom in screenshot (Ctrl+Scroll)", no: "Zoom inn på skjermbildet (Ctrl+Scroll)", sv: "Zooma in", da: "Zoom ind", de: "Vergrößern", fr: "Zoomer", es: "Acercar", pt: "Aproximar", it: "Ingrandisci", pl: "Powiększ", ja: "拡大", zh: "放大" },
    tipZoomOut:        { en: "Zoom out screenshot (Ctrl+Scroll)", no: "Zoom ut på skjermbildet (Ctrl+Scroll)", sv: "Zooma ut", da: "Zoom ud", de: "Verkleinern", fr: "Dézoomer", es: "Alejar", pt: "Afastar", it: "Rimpicciolisci", pl: "Pomniejsz", ja: "縮小", zh: "缩小" },
    tipZoomReset:      { en: "Reset zoom to 100%", no: "Nullstill zoom til 100 %", sv: "Återställ zoom", da: "Nulstil zoom", de: "Zoom zurücksetzen", fr: "Réinitialiser le zoom", es: "Restablecer zoom", pt: "Redefinir zoom", it: "Ripristina zoom", pl: "Resetuj powiększenie", ja: "ズームを100%に戻す", zh: "重置缩放为 100%" },
    openMainHud:       { en: "Open Main HUD", no: "Åpne hovedvindu", sv: "Öppna huvudfönster", da: "Åbn hovedvindue", de: "Haupt-HUD öffnen", fr: "Ouvrir le HUD", es: "Abrir HUD principal", pt: "Abrir HUD principal", it: "Apri HUD principale", pl: "Otwórz główne okno", ja: "メインHUDを開く", zh: "打开主窗口" },
    shotsTitle:        { en: "Aeye Screenshots", no: "Aeye-skjermbilder", sv: "Aeye-skärmbilder", da: "Aeye-skærmbilleder", de: "Aeye-Screenshots", fr: "Captures Aeye", es: "Capturas de Aeye", pt: "Capturas do Aeye", it: "Screenshot Aeye", pl: "Zrzuty Aeye", ja: "Aeye スクリーンショット", zh: "Aeye 截图文件夹" },
    shotsEmpty:        { en: "No Aeye screenshots saved yet", no: "Ingen Aeye-skjermbilder lagret ennå", sv: "Inga Aeye-skärmbilder sparade ännu", da: "Ingen Aeye-skærmbilleder gemt endnu", de: "Noch keine Aeye-Screenshots gespeichert", fr: "Aucune capture Aeye enregistrée", es: "Aún no hay capturas de Aeye", pt: "Nenhuma captura do Aeye ainda", it: "Nessuno screenshot Aeye salvato", pl: "Brak zapisanych zrzutów Aeye", ja: "保存されたAeyeスクリーンショットはありません", zh: "暂无已保存的 Aeye 截图" },
    openFolder:        { en: "Open folder", no: "Åpne mappe", sv: "Öppna mapp", da: "Åbn mappe", de: "Ordner öffnen", fr: "Ouvrir dossier", es: "Abrir carpeta", pt: "Abrir pasta", it: "Apri cartella", pl: "Otwórz folder", ja: "フォルダを開く", zh: "打开文件夹" },
    tipShotsFolder:    { en: "Browse previous Aeye screenshots · Right-click to open folder", no: "Bla i tidligere Aeye-skjermbilder · Høyreklikk for å åpne mappen", sv: "Bläddra i tidigare Aeye-skärmbilder · Högerklicka för att öppna mappen", da: "Gennemse tidligere Aeye-skærmbilleder · Højreklik for at åbne mappen", de: "Frühere Aeye-Screenshots durchsuchen · Rechtsklick öffnet Ordner", fr: "Parcourir les captures Aeye · Clic droit pour ouvrir le dossier", es: "Ver capturas previas de Aeye · Clic derecho para abrir la carpeta", pt: "Ver capturas anteriores do Aeye · Botão direito abre a pasta", it: "Sfoglia gli screenshot Aeye · Tasto destro per aprire la cartella", pl: "Przeglądaj poprzednie zrzuty Aeye · PPM otwiera folder", ja: "過去のAeyeスクリーンショットを表示 · 右クリックでフォルダを開く", zh: "浏览历史 Aeye 截图 · 右键打开文件夹" },
    noVisibleModels:   { en: "No active models — restore a provider below", no: "Ingen aktive modeller — gjenopprett en tilbyder under", sv: "Inga aktiva modeller — återställ en leverantör nedan", da: "Ingen aktive modeller — gendan en udbyder nedenfor", de: "Keine aktiven Modelle — Anbieter unten wiederherstellen", fr: "Aucun modèle actif — restaurez un fournisseur ci-dessous", es: "Sin modelos activos — restaura un proveedor abajo", pt: "Nenhum modelo ativo — restaure um provedor abaixo", it: "Nessun modello attivo — ripristina un provider sotto", pl: "Brak aktywnych modeli — przywróć dostawcę poniżej", ja: "有効なモデルがありません — 下からプロバイダーを復元", zh: "暂无可用模型 — 请在下方恢复服务商" },
    stickyTitle:       { en: "Sticky & Saved Prompts", no: "Sticky & lagrede prompts", sv: "Sticky & sparade prompts", da: "Sticky & gemte prompts", de: "Sticky & gespeicherte Prompts", fr: "Prompts épinglés & persistants", es: "Prompts fijos y guardados", pt: "Prompts fixos e salvos", it: "Prompt fissi e salvati", pl: "Przypięte i zapisane prompty", ja: "スティッキー・保存済みプロンプト", zh: "常驻与收藏提示词" },
    stickyOn:          { en: "Sticky", no: "Sticky", sv: "Sticky", da: "Sticky", de: "Sticky", fr: "Persistant", es: "Fijo", pt: "Fixo", it: "Fisso", pl: "Przypięty", ja: "常駐", zh: "常驻" },
    tipStickyBtn:      { en: "Manage sticky & saved prompts (sticks across screenshots)", no: "Administrer sticky & lagrede prompts (gjelder automatisk på nye skjermbilder)", sv: "Hantera sticky & sparade prompts", da: "Administrer sticky & gemte prompts", de: "Sticky- & gespeicherte Prompts verwalten", fr: "Gérer les prompts persistants et enregistrés", es: "Gestionar prompts fijos y guardados", pt: "Gerenciar prompts fixos e salvos", it: "Gestisci prompt fissi e salvati", pl: "Zarządzaj przypiętymi promptami", ja: "スティッキー・保存済みプロンプトを管理", zh: "管理常驻与收藏提示词" },
    tipStickyPill:     { en: "Active sticky prompt (auto-applied on send/capture) · Click × to clear", no: "Aktiv sticky prompt (brukes automatisk ved sending/skjermbilde) · Klikk × for å fjerne", sv: "Aktiv sticky prompt · Klicka × för att rensa", da: "Aktiv sticky prompt · Klik × for at rydde", de: "Aktiver Sticky-Prompt · × zum Entfernen", fr: "Prompt persistant actif · × pour effacer", es: "Prompt fijo activo · × para quitar", pt: "Prompt fixo ativo · × para limpar", it: "Prompt fisso attivo · × per rimuovere", pl: "Aktywny przypięty prompt · × aby usunąć", ja: "有効なスティッキープロンプト · ×で解除", zh: "当前常驻提示词 · 点击 × 清除" },
    tipGhostCycle:     { en: "Tab to fill · Enter to send · ↑↓ or click to switch suggestion", no: "Tab for å fylle inn · Enter for å sende · ↑↓ eller klikk for neste forslag", sv: "Tab för att fylla i · Enter för att skicka · ↑↓ eller klicka för nästa", da: "Tab for at udfylde · Enter for at sende · ↑↓ eller klik for næste", de: "Tab übernimmt · Enter sendet · ↑↓ oder Klick wechselt Vorschlag", fr: "Tab pour remplir · Entrée pour envoyer · ↑↓ ou clic pour changer", es: "Tab para rellenar · Enter para enviar · ↑↓ o clic para cambiar", pt: "Tab preenche · Enter envia · ↑↓ ou clique para trocar", it: "Tab compila · Invio invia · ↑↓ o clic per cambiare", pl: "Tab uzupełnia · Enter wysyła · ↑↓ lub klik zmienia podpowiedź", ja: "Tabで入力 · Enterで送信 · ↑↓またはクリックで候補切替", zh: "Tab 填充 · Enter 发送 · ↑↓ 或点击切换建议" },
    hideProvider:      { en: "Remove provider", no: "Fjern tilbyder", sv: "Ta bort leverantör", da: "Fjern udbyder", de: "Anbieter entfernen", fr: "Retirer fournisseur", es: "Quitar proveedor", pt: "Remover provedor", it: "Rimuovi provider", pl: "Usuń dostawcę", ja: "プロバイダーを削除", zh: "移除服务商" },
    restoreProviders:  { en: "Removed:", no: "Fjernet:", sv: "Borttagna:", da: "Fjernet:", de: "Entfernt:", fr: "Retirés :", es: "Quitados:", pt: "Removidos:", it: "Rimossi:", pl: "Usunięte:", ja: "削除済み:", zh: "已移除:" },
    tipClickMsgActions:{ en: "Click message to show/hide Select, Save & Copy", no: "Klikk på meldingen for å vise/skjule Velg, Lagre og Kopier", sv: "Klicka på meddelandet för Välj, Spara och Kopiera", da: "Klik på beskeden for Vælg, Gem og Kopiér", de: "Nachricht anklicken für Wählen, Speichern & Kopieren", fr: "Cliquez sur le message pour Sélectionner, Enregistrer et Copier", es: "Haz clic en el mensaje para Seleccionar, Guardar y Copiar", pt: "Clique na mensagem para Selecionar, Salvar e Copiar", it: "Clicca sul messaggio per Seleziona, Salva e Copia", pl: "Kliknij wiadomość, aby pokazać Wybierz, Zapisz i Kopiuj", ja: "メッセージをクリックして選択・保存・コピーを表示", zh: "点击消息显示/隐藏选择、保存与复制" },
    tipDragHud:        { en: "Drag header to move HUD anywhere · Double-click to snap back · Click outside to interact with other apps", no: "Dra i topplinjen for å flytte HUD-en fritt · Dobbelklikk for å nullstille · Klikk utenfor for å jobbe i andre vinduer", sv: "Dra i rubriken för att flytta · Dubbelklicka för att återställa · Klicka utanför för andra appar", da: "Træk i toppen for at flytte · Dobbeltklik for at nulstille · Klik udenfor for andre vinduer", de: "Leiste ziehen zum Verschieben · Doppelklick zum Zurücksetzen · Außerhalb klicken für andere Apps", fr: "Glissez l'en-tête pour déplacer · Double-clic pour réinitialiser · Cliquez hors du HUD pour vos apps", es: "Arrastra la barra para mover · Doble clic para restablecer · Haz clic fuera para usar otras apps", pt: "Arraste o topo para mover · Duplo clique para resetar · Clique fora para usar outros apps", it: "Trascina l'intestazione per spostare · Doppio clic per ripristinare · Clicca fuori per altre app", pl: "Przeciągnij nagłówek, aby przesunąć · Podwójny klik resetuje · Kliknij obok, aby używać innych okien", ja: "ヘッダーをドラッグで移動・ダブルクリックで位置リセット・外側クリックで他アプリを操作可能", zh: "拖动顶部移动窗口 · 双击复位 · 点击窗口外可直接操作其他应用" },
    tipCyclePlacement: { en: "Switch HUD layout: Bottom · Top · Corner · Hyprland Tiled Right · Hyprland Tiled Left", no: "Bytt HUD-plassering: Bunn · Topp · Hjørne · Hyprland Tiled Høyre · Hyprland Tiled Venstre", sv: "Växla layout: Botten · Topp · Hörn · Hyprland Tiled Höger · Vänster", da: "Skift placering: Bund · Top · Hjørne · Hyprland Tiled Højre · Venstre", de: "HUD-Layout wechseln: Unten · Oben · Ecke · Hyprland Tiled Rechts · Links", fr: "Changer la disposition : Bas · Haut · Coin · Hyprland Tiled Droite · Gauche", es: "Cambiar ubicación: Abajo · Arriba · Esquina · Hyprland Tiled Derecha · Izquierda", pt: "Trocar posição: Base · Topo · Canto · Hyprland Tiled Direita · Esquerda", it: "Cambia posizione: Basso · Alto · Angolo · Hyprland Tiled Destra · Sinistra", pl: "Zmień układ: Dół · Góra · Róg · Hyprland Tiled Prawy · Lewy", ja: "配置を切替：下・上・右下・Hyprlandタイル右・左", zh: "切换窗口位置：底部 · 顶部 · 右下角 · Hyprland 平铺右侧 · 左侧" },
    posBottomName:     { en: "Bottom", no: "Bunn", sv: "Botten", da: "Bund", de: "Unten", fr: "Bas", es: "Abajo", pt: "Base", it: "Basso", pl: "Dół", ja: "下", zh: "底部" },
    posTopName:        { en: "Top", no: "Topp", sv: "Topp", da: "Top", de: "Oben", fr: "Haut", es: "Arriba", pt: "Topo", it: "Alto", pl: "Góra", ja: "上", zh: "顶部" },
    posCornerName:     { en: "Corner", no: "Hjørne", sv: "Hörn", da: "Hjørne", de: "Ecke", fr: "Coin", es: "Esquina", pt: "Canto", it: "Angolo", pl: "Róg", ja: "右下", zh: "角落" },
    posDockRightName:  { en: "Hyprland Tile Right", no: "Hyprland Tile Høyre", sv: "Hyprland Tile Höger", da: "Hyprland Tile Højre", de: "Hyprland Tile Rechts", fr: "Hyprland Tile Droite", es: "Hyprland Tile Derecha", pt: "Hyprland Tile Direita", it: "Hyprland Tile Destra", pl: "Hyprland Tile Prawy", ja: "Hyprland 右タイル", zh: "Hyprland 右平铺" },
    posDockLeftName:   { en: "Hyprland Tile Left", no: "Hyprland Tile Venstre", sv: "Hyprland Tile Vänster", da: "Hyprland Tile Venstre", de: "Hyprland Tile Links", fr: "Hyprland Tile Gauche", es: "Hyprland Tile Izquierda", pt: "Hyprland Tile Esquerda", it: "Hyprland Tile Sinistra", pl: "Hyprland Tile Lewy", ja: "Hyprland 左タイル", zh: "Hyprland 左平铺" },
    moveHudTo:         { en: "Click to move to", no: "Klikk for å flytte til", sv: "Klicka för att flytta till", da: "Klik for at flytte til", de: "Klicken zum Wechseln zu", fr: "Cliquer pour déplacer vers", es: "Clic para mover a", pt: "Clique para mover para", it: "Clicca per spostare in", pl: "Kliknij, aby przenieść do", ja: "クリックで移動:", zh: "点击切换到" },
    inlineToolsHint:   { en: "↗ Draw arrows, boxes or crop directly on the image before sending", no: "↗ Tegn piler, bokser eller beskjær direkte på bildet før du sender", sv: "↗ Rita pilar, ramar eller beskär direkt på bilden innan du skickar", da: "↗ Tegn pile, bokse eller beskær direkte på billedet før afsendelse", de: "↗ Pfeile, Rahmen oder Zuschnitt direkt hier ins Bild zeichnen", fr: "↗ Dessinez flèches, cadres ou recadrez directement ici avant d'envoyer", es: "↗ Dibuja flechas, recuadros o recorta aquí mismo antes de enviar", pt: "↗ Desenhe setas, quadros ou recorte direto aqui antes de enviar", it: "↗ Disegna frecce, riquadri o ritaglia qui prima di inviare", pl: "↗ Rysuj strzałki, ramki lub przytnij obraz bezpośrednio tutaj", ja: "↗ 送信前にここで直接矢印・枠・切り抜きができます", zh: "↗ 发送前可直接在图上画箭头、框选或裁剪" },
    historyTitle:      { en: "Recent Screenshot Chats", no: "Siste skjermbilder & samtaler", sv: "Senaste skärmbilder & chattar", da: "Seneste skærmbilleder & chats", de: "Letzte Screenshot-Chats", fr: "Captures & discussions récentes", es: "Capturas y chats recientes", pt: "Capturas e chats recentes", it: "Catture e chat recenti", pl: "Ostatnie zrzuty i czaty", ja: "最近のスクリーンショット会話", zh: "最近的截图对话" },
    historyBtn:        { en: "History", no: "Historikk", sv: "Historik", da: "Historik", de: "Verlauf", fr: "Historique", es: "Historial", pt: "Histórico", it: "Cronologia", pl: "Historia", ja: "履歴", zh: "历史" },
    hideImgShort:      { en: "Hide", no: "Skjul", sv: "Dölj", da: "Skjul", de: "Ausblenden", fr: "Masquer", es: "Ocultar", pt: "Ocultar", it: "Nascondi", pl: "Ukryj", ja: "隠す", zh: "隐藏" },
    historyEmpty:      { en: "No previous screenshot sessions yet", no: "Ingen tidligere økter ennå", sv: "Inga tidigare sessioner ännu", da: "Ingen tidligere sessioner endnu", de: "Noch keine früheren Sitzungen", fr: "Aucune session précédente", es: "Aún no hay sesiones previas", pt: "Nenhuma sessão anterior ainda", it: "Nessuna sessione precedente", pl: "Brak wcześniejszych sesji", ja: "履歴はまだありません", zh: "暂无历史记录" },
    clearHistory:      { en: "Clear", no: "Tøm", sv: "Rensa", da: "Ryd", de: "Leeren", fr: "Vider", es: "Limpiar", pt: "Limpar", it: "Svuota", pl: "Wyczyść", ja: "消去", zh: "清空" },
    tipHistory:        { en: "Browse and reopen recent screenshots and chat threads", no: "Bla i og gjenåpne siste skjermbilder og samtaler", sv: "Bläddra bland senaste skärmbilder och samtal", da: "Gennemse og genåbn seneste skærmbilleder og samtaler", de: "Letzte Screenshots und Unterhaltungen wieder öffnen", fr: "Parcourir et rouvrir les captures et conversations récentes", es: "Explorar y reabrir capturas y conversaciones recientes", pt: "Navegar e reabrir capturas e conversas recentes", it: "Sfoglia e riapri catture e conversazioni recenti", pl: "Przeglądaj i otwieraj ostatnie zrzuty oraz rozmowy", ja: "最近のスクリーンショットと会話を再開", zh: "浏览并重新打开最近的截图与对话" },
    handoffFrom:       { en: "Handed off from", no: "Overtok fra", sv: "Tog över från", da: "Overtog fra", de: "Übernommen von", fr: "Relais depuis", es: "Relevo de", pt: "Assumiu de", it: "Passato da", pl: "Przejęto od", ja: "引き継ぎ元:", zh: "接力自" },
    thinking:          { en: "Thinking…", no: "Tenker…", sv: "Tänker…", da: "Tænker…", de: "Denkt…", fr: "Réflexion…", es: "Pensando…", pt: "Pensando…", it: "Elaborazione…", pl: "Myśli…", ja: "思考中…", zh: "思考中…" },
    newShotAttached:   { en: "New screenshot attached", no: "Nytt skjermbilde lagt til", sv: "Ny skärmbild bifogad", da: "Nyt skærmbillede vedhæftet", de: "Neuer Screenshot angehängt", fr: "Nouvelle capture jointe", es: "Nueva captura adjunta", pt: "Nova captura anexada", it: "Nuova cattura allegata", pl: "Dołączono nowy zrzut", ja: "新しいスクリーンショットを追加", zh: "已附加新截图" },
    tipCaptureInChat:  { en: "Take a new screenshot and add it to this conversation", no: "Ta et nytt skjermbilde og legg det til i denne samtalen", sv: "Ta en ny skärmbild och lägg till i detta samtal", da: "Tag et nyt skærmbillede og føj det til samtalen", de: "Neuen Screenshot aufnehmen und diesem Gespräch hinzufügen", fr: "Prendre une nouvelle capture et l'ajouter à cette conversation", es: "Tomar una nueva captura y añadirla a esta conversación", pt: "Tirar uma nova captura e adicioná-la a esta conversa", it: "Acquisisci una nuova cattura e aggiungila alla conversazione", pl: "Zrób nowy zrzut ekranu i dodaj do tej rozmowy", ja: "新しいスクリーンショットを撮ってこの会話に追加", zh: "截取新截图并添加到当前对话" },
    newShotPrompt:     { en: "Analyze this new screenshot in the context of our conversation.", no: "Se på dette nye skjermbildet i sammenheng med samtalen vår.", sv: "Analysera denna nya skärmbild i kontexten av vårt samtal.", da: "Analyser dette nye skærmbillede i sammenhæng med vores samtale.", de: "Analysiere diesen neuen Screenshot im Kontext unseres Gesprächs.", fr: "Analysez cette nouvelle capture dans le contexte de notre conversation.", es: "Analiza esta nueva captura en el contexto de nuestra conversación.", pt: "Analise esta nova captura no contexto da nossa conversa.", it: "Analizza questa nuova cattura nel contesto della nostra conversazione.", pl: "Przeanalizuj ten nowy zrzut ekranu w kontekście naszej rozmowy.", ja: "これまでの会話を踏まえてこの新しいスクリーンショットを分析してください。", zh: "结合我们的对话上下文分析这张新截图。" },
    editedShotAttached:{ en: "Edited screenshot", no: "Redigert skjermbilde", sv: "Redigerad skärmbild", da: "Redigeret skærmbillede", de: "Bearbeiteter Screenshot", fr: "Capture modifiée", es: "Captura editada", pt: "Captura editada", it: "Screenshot modificato", pl: "Edytowany zrzut", ja: "編集済みスクリーンショット", zh: "已编辑的截图" },
    editedShotPrompt:  { en: "Examine this edited screenshot and update your answer based on our conversation.", no: "Se på dette redigerte skjermbildet og oppdater svaret ditt basert på samtalen vår.", sv: "Granska denna redigerade skärmbild och uppdatera ditt svar utifrån vårt samtal.", da: "Gennemgå dette redigerede skærmbillede og opdater dit svar ud fra vores samtale.", de: "Prüfe diesen bearbeiteten Screenshot und aktualisiere deine Antwort im Kontext unseres Gesprächs.", fr: "Examinez cette capture modifiée et mettez à jour votre réponse selon notre conversation.", es: "Examina esta captura editada y actualiza tu respuesta según nuestra conversación.", pt: "Examine esta captura editada e atualize sua resposta com base na nossa conversa.", it: "Esamina questo screenshot modificato e aggiorna la risposta in base alla nostra conversazione.", pl: "Przeanalizuj ten edytowany zrzut ekranu i zaktualizuj odpowiedź na podstawie naszej rozmowy.", ja: "この編集済みスクリーンショットを確認し、会話の文脈に沿って回答を更新してください。", zh: "查看这张编辑后的截图，并结合我们的对话更新你的回答。" },
    copyChat:          { en: "Copy Chat", no: "Kopier alt", sv: "Kopiera allt", da: "Kopiér alt", de: "Chat kopieren", fr: "Tout copier", es: "Copiar todo", pt: "Copiar tudo", it: "Copia chat", pl: "Kopiuj czat", ja: "会話をコピー", zh: "复制对话" },
    copySelected:      { en: "Copy Selected", no: "Kopier valgte", sv: "Kopiera valda", da: "Kopiér valgte", de: "Auswahl kopieren", fr: "Copier la sélection", es: "Copiar selección", pt: "Copiar seleção", it: "Copia selezionati", pl: "Kopiuj wybrane", ja: "選択をコピー", zh: "复制所选" },
    selectTurn:        { en: "Select", no: "Velg", sv: "Välj", da: "Vælg", de: "Wählen", fr: "Sélect.", es: "Selec.", pt: "Selec.", it: "Selez.", pl: "Wybierz", ja: "選択", zh: "选择" },
    selectedTurn:      { en: "✓ Selected", no: "✓ Valgt", sv: "✓ Vald", da: "✓ Valgt", de: "✓ Gewählt", fr: "✓ Sélect.", es: "✓ Selec.", pt: "✓ Selec.", it: "✓ Selez.", pl: "✓ Wybrano", ja: "✓ 選択済", zh: "✓ 已选" },
    tipCopyChat:       { en: "Copy the entire conversation (or selected messages) to your clipboard", no: "Kopier hele samtalen (eller valgte meldinger) til utklippstavlen", sv: "Kopiera hela samtalet (eller valda meddelanden) till urklipp", da: "Kopiér hele samtalen (eller valgte beskeder) til udklipsholderen", de: "Gesamte Unterhaltung (oder ausgewählte Nachrichten) in die Zwischenablage kopieren", fr: "Copier toute la conversation (ou les messages sélectionnés)", es: "Copiar toda la conversación (o los mensajes seleccionados)", pt: "Copiar toda a conversa (ou as mensagens selecionadas)", it: "Copia l'intera conversazione (o i messaggi selezionati)", pl: "Skopiuj całą rozmowę (lub wybrane wiadomości) do schowka", ja: "会話全体（または選択したメッセージ）をクリップボードにコピー", zh: "将整个对话（或所选消息）复制到剪贴板" },
    tipSelectTurn:     { en: "Select multiple messages to copy them together", no: "Velg flere meldinger for å kopiere dem samlet", sv: "Välj flera meddelanden för att kopiera dem tillsammans", da: "Vælg flere beskeder for at kopiere dem samlet", de: "Mehrere Nachrichten auswählen, um sie zusammen zu kopieren", fr: "Sélectionner plusieurs messages pour les copier ensemble", es: "Seleccionar varios mensajes para copiarlos juntos", pt: "Selecionar várias mensagens para copiá-las juntas", it: "Seleziona più messaggi per copiarli insieme", pl: "Zaznacz wiele wiadomości, aby skopiować je razem", ja: "複数のメッセージを選択してまとめてコピー", zh: "选择多条消息以便一起复制" },
    undoMark:          { en: "Undo", no: "Angre", sv: "Ångra", da: "Fortryd", de: "Rückgängig", fr: "Annuler", es: "Deshacer", pt: "Desfazer", it: "Annulla", pl: "Cofnij", ja: "元に戻す", zh: "撤销" },
    tipUndoMark:       { en: "Undo the last drawn arrow or box", no: "Angre siste tegnede pil eller boks", sv: "Ångra senast ritade pil eller ruta", da: "Fortryd senest tegnede pil eller boks", de: "Letzten Pfeil oder Rahmen rückgängig machen", fr: "Annuler la dernière flèche ou boîte", es: "Deshacer la última flecha o recuadro", pt: "Desfazer a última seta ou caixa", it: "Annulla l'ultima freccia o riquadro", pl: "Cofnij ostatnią strzałkę lub ramkę", ja: "最後に描いた矢印または枠を取り消す", zh: "撤销最后绘制的箭头或方框" },
    panTool:           { en: "Pan", no: "Panorer", sv: "Panorera", da: "Panorer", de: "Schwenken", fr: "Déplacer", es: "Mover", pt: "Mover", it: "Sposta", pl: "Przesuń", ja: "移動", zh: "平移" },
    tipPanTool:        { en: "Drag to pan the zoomed screenshot (or right-click drag anytime)", no: "Dra for å panorere i zoomet bilde (eller høyreklikk-dra når som helst)", sv: "Dra för att panorera i zoomad bild (eller högerklick-dra)", da: "Træk for at panorere i zoomet billede (eller højreklik-træk)", de: "Ziehen zum Schwenken im gezoomten Bild (oder Rechtsklick-Ziehen)", fr: "Faire glisser pour déplacer l'image zoomée (ou clic droit-glisser)", es: "Arrastrar para mover la imagen con zoom (o clic derecho-arrastrar)", pt: "Arrastar para mover a imagem ampliada (ou botão direito-arrastar)", it: "Trascina per spostare l'immagine ingrandita (o tasto destro-trascina)", pl: "Przeciągnij, aby przesunąć powiększony obraz (lub PPM-przeciągnij)", ja: "ドラッグして拡大画像を移動（または右ドラッグ）", zh: "拖动以平移放大后的截图（或随时右键拖动）" },
    hintBetterCode:    { en: "is better for code", no: "er bedre på kode", sv: "är bättre på kod", da: "er bedre til kode", de: "ist besser für Code", fr: "est meilleur pour le code", es: "es mejor para código", pt: "é melhor para código", it: "è migliore per il codice", pl: "jest lepszy do kodu", ja: "はコードに最適です", zh: "更擅长代码" },
    hintBetterDeep:    { en: "is stronger for deep analysis", no: "er sterkere på dybdeanalyse", sv: "är starkare på djupanalys", da: "er stærkere til dybdeanalyse", de: "ist stärker für Tiefenanalyse", fr: "est plus fort en analyse approfondie", es: "es más fuerte en análisis profundo", pt: "é mais forte em análise profunda", it: "è più forte nell'analisi approfondita", pl: "jest lepszy do głębokiej analizy", ja: "は深い分析に最適です", zh: "更擅长深度分析" },
    hintBetterRealtime:{ en: "is better for live info", no: "er bedre på sanntidsinfo", sv: "är bättre på realtidsinfo", da: "er bedre til realtidsinfo", de: "ist besser für aktuelle Infos", fr: "est meilleur pour l'info en direct", es: "es mejor para datos en tiempo real", pt: "é melhor para tempo real", it: "è migliore per dati in tempo reale", pl: "jest lepszy do danych na żywo", ja: "は最新情報に最適です", zh: "更擅长实时信息" },
    hintBetterGeneral: { en: "may give a stronger reply", no: "kan gi et sterkere svar", sv: "kan ge ett starkare svar", da: "kan give et stærkere svar", de: "kann eine stärkere Antwort geben", fr: "peut donner une meilleure réponse", es: "puede dar una mejor respuesta", pt: "pode dar uma resposta melhor", it: "può dare una risposta migliore", pl: "może dać lepszą odpowiedź", ja: "の方が精度が高い場合があります", zh: "可能效果更好" },
    hintSwitch:        { en: "Switch", no: "Bytt", sv: "Byt", da: "Skift", de: "Wechseln", fr: "Changer", es: "Cambiar", pt: "Trocar", it: "Cambia", pl: "Zmień", ja: "切替", zh: "切换" }
  })

  function t(key) {
    var entry = i18nTable[key]
    if (!entry) return key
    return entry[activeLang] || entry["en"] || key
  }

  readonly property var baseModelChoices: [
    { provider: "agy", vendorKey: "gemini", id: "gemini-3.8-flash-high", label: "Flash", vendor: "Gemini", badge: "Fast", tipKey: "tipModelFlash", custom: false, reasoning: false },
    { provider: "agy", vendorKey: "gemini", id: "gemini-4-argon-high", label: "Argon", vendor: "Gemini", badge: "Deep", tipKey: "tipModelArgon", custom: false, reasoning: true },
    { provider: "agy", vendorKey: "anthropic", id: "claude-sonnet-5-5-medium", label: "Sonnet 5.5", vendor: "Anthropic", badge: "Code", tipKey: "tipModelSonnet", custom: false, reasoning: true },
    { provider: "grok", vendorKey: "xai", id: "grok-4.7", label: "Grok 4.7", vendor: "xAI", badge: "Direct", tipKey: "tipModelGrok", custom: false, reasoning: true },
    { provider: "openai", vendorKey: "openai", id: "gpt-4o", label: "GPT-4o", vendor: "OpenAI", badge: "Vision", tipKey: "tipModelOpenai", custom: false, reasoning: true },
    { provider: "qwen", vendorKey: "qwen", id: "qwen-vl-max", label: "Qwen VL Max", vendor: "Qwen", badge: "Vision", tipKey: "tipModelQwen", custom: false, reasoning: false }
  ]

  property string preSysDebugModelId: ""
  property string preSysDebugProvider: ""

  function isModelReasoning(modelId) {
    var id = String(modelId || "")
    for (var i = 0; i < modelChoices.length; i++) {
      if (modelChoices[i].id === id && modelChoices[i].reasoning !== undefined)
        return modelChoices[i].reasoning === true
    }
    var low = id.toLowerCase()
    if (/^o[134](-|$)/.test(low)) return true
    if (low.indexOf("non-reasoning") >= 0 || low.indexOf("lite") >= 0 || low.indexOf("mini") >= 0 || low.indexOf("fast") >= 0 || low.indexOf("flash") >= 0)
      return false
    return true
  }

  function bestReadyReasoningModel() {
    var preferred = ["claude-sonnet-5-5-medium", "gemini-4-argon-high", "grok-4.7", "gpt-4o"]
    for (var p = 0; p < preferred.length; p++) {
      for (var i = 0; i < modelChoices.length; i++) {
        if (modelChoices[i].id === preferred[p] && isModelReady(modelChoices[i]))
          return modelChoices[i]
      }
    }
    for (var j = 0; j < modelChoices.length; j++) {
      if (isModelReady(modelChoices[j]) && isModelReasoning(modelChoices[j].id))
        return modelChoices[j]
    }
    return null
  }

  readonly property var modelChoices: {
    var out = []
    for (var i = 0; i < baseModelChoices.length; i++) out.push(baseModelChoices[i])
    for (var j = 0; j < customModels.length; j++) {
      var cm = customModels[j]
      if (cm && cm.id) out.push(cm)
    }
    return out
  }

  function inferVendorForModel(modelId, fallbackVendor) {
    var id = String(modelId || "").replace(/^\s+|\s+$/g, "").toLowerCase()
    var fb = String(fallbackVendor || "").replace(/^\s+|\s+$/g, "").toLowerCase()
    if (fb === "local" || fb === "ollama") return "local"
    if (fb === "opencode") return "opencode"
    if (id.indexOf("/") > 0) {
      if (providerStatusFor("opencode") !== null) return "opencode"
      return fb !== "" && fb !== "agy" ? fb : "local"
    }
    if (id.indexOf("qwen") === 0 || id.indexOf("qwq") === 0) return "qwen"
    if (id.indexOf("claude") === 0 || id.indexOf("sonnet") >= 0 || id.indexOf("opus") >= 0 || id.indexOf("haiku") >= 0) return "anthropic"
    if (id.indexOf("grok") === 0) return "xai"
    if (id.indexOf("gpt") === 0 || /^o[134](-|$)/.test(id) || id.indexOf("codex") === 0) return "openai"
    if (id.indexOf("gemini") === 0) return "gemini"
    if (/^(llama|llava|mistral|pixtral|deepseek|gemma|minicpm|internvl|moondream|smolvlm|phi)/.test(id)) return "local"
    if (fb !== "" && fb !== "agy") return fb
    return "gemini"
  }

  function vendorMeta(vendorKey) {
    var vk = String(vendorKey || "gemini").toLowerCase()
    if (vk === "anthropic" || vk === "claude") return { provider: "agy", vendorKey: "anthropic", vendor: "Anthropic" }
    if (vk === "xai" || vk === "grok") return { provider: "grok", vendorKey: "xai", vendor: "xAI" }
    if (vk === "openai" || vk === "codex") return { provider: "openai", vendorKey: "openai", vendor: "OpenAI" }
    if (vk === "qwen") return { provider: "qwen", vendorKey: "qwen", vendor: "Qwen" }
    if (vk === "local" || vk === "ollama") return { provider: "local", vendorKey: "local", vendor: "Local LLM" }
    if (vk === "opencode") return { provider: "opencode", vendorKey: "opencode", vendor: "OpenCode" }
    if (vk === "gemini" || vk === "agy") return { provider: "agy", vendorKey: "gemini", vendor: "Gemini" }
    var st = providerStatusFor(vk)
    return { provider: vk, vendorKey: vk, vendor: st && st.label ? String(st.label) : vk }
  }

  function addCustomModel(vendorKey, rawId, rawLabel) {
    var id = String(rawId || "").replace(/^\s+|\s+$/g, "")
    if (id.length === 0) return
    var resolvedVk = inferVendorForModel(id, vendorKey)
    var meta = vendorMeta(resolvedVk)
    var lbl = String(rawLabel || "").replace(/^\s+|\s+$/g, "")
    if (lbl.length === 0) lbl = id
    for (var i = 0; i < modelChoices.length; i++) {
      if (modelChoices[i].id === id) {
        if (modelChoices[i].custom === true && modelChoices[i].vendorKey !== meta.vendorKey) {
          var repaired = []
          for (var k = 0; k < customModels.length; k++) {
            if (customModels[k] && customModels[k].id === id) {
              repaired.push({
                provider: meta.provider,
                vendorKey: meta.vendorKey,
                id: id,
                label: lbl,
                vendor: meta.vendor,
                badge: customModels[k].badge || "Custom",
                tipKey: "tipModelPill",
                custom: true
              })
            } else if (customModels[k]) {
              repaired.push(customModels[k])
            }
          }
          customModels = repaired
          saveConfig("customModels", JSON.stringify(repaired), "json")
        }
        pickModelAt(i)
        return
      }
    }
    var entry = {
      provider: meta.provider,
      vendorKey: meta.vendorKey,
      id: id,
      label: lbl,
      vendor: meta.vendor,
      badge: "Custom",
      tipKey: "tipModelPill",
      custom: true
    }
    var next = customModels.concat([entry])
    customModels = next
    saveConfig("customModels", JSON.stringify(next), "json")
    pickModelAt(baseModelChoices.length + next.length - 1)
  }

  function removeCustomModel(modelId) {
    var id = String(modelId || "")
    var next = []
    for (var i = 0; i < customModels.length; i++) {
      if (customModels[i] && customModels[i].id !== id) next.push(customModels[i])
    }
    customModels = next
    saveConfig("customModels", JSON.stringify(next), "json")
    if (model === id) {
      var active = activeModelIndices()
      if (active.length > 0) pickModelAt(active[0])
      else if (baseModelChoices.length > 0) pickModelAt(0)
    }
  }

  function providerStatusFor(vendorKey) {
    for (var i = 0; i < providerStatuses.length; i++) {
      if (providerStatuses[i] && providerStatuses[i].vendor === vendorKey)
        return providerStatuses[i]
    }
    return null
  }

  function isModelApiOnly(modelId, vendorKey) {
    var id = String(modelId || "").toLowerCase()
    var vk = String(vendorKey || "").toLowerCase()
    if (vk === "local") return false
    if (/^(grok-4\.20-|grok-4-1-|grok-4\.6|grok-4\.5|grok-4\.3|gemini-2\.5-)/.test(id)) return true
    if (vk === "openai" && id.indexOf("gpt-oss-") !== 0) {
      var stOai = providerStatusFor("openai")
      return !(stOai !== null && stOai.hasCli === true)
    }
    if (vk === "qwen") {
      var stQwen = providerStatusFor("qwen")
      return !(stQwen !== null && stQwen.hasCli === true)
    }
    return false
  }

  function isProviderHidden(vendorKey) {
    var vk = String(vendorKey || "").toLowerCase()
    if (vk.length === 0 || !Array.isArray(hiddenProviders)) return false
    for (var i = 0; i < hiddenProviders.length; i++) {
      if (String(hiddenProviders[i] || "").toLowerCase() === vk) return true
    }
    return false
  }

  function blockHiddenActiveProvider() {
    var vendor = vendorMeta(inferVendorForModel(model, provider)).vendorKey
    if (!isProviderHidden(vendor)) return false
    errorText = t("noVisibleModels")
    return true
  }

  function providerDisplayLabel(vendorKey) {
    var vk = String(vendorKey || "").toLowerCase()
    if (vk === "gemini") return "Gemini"
    if (vk === "anthropic") return "Claude"
    if (vk === "xai") return "Grok"
    if (vk === "openai") return "OpenAI"
    if (vk === "qwen") return "Qwen"
    if (vk === "local") return "Local"
    if (vk === "opencode") return "OpenCode"
    var st = providerStatusFor(vk)
    return st && st.label ? String(st.label) : vk
  }

  function ensureActiveModelReady() {
    var cur = modelChoices[modelIndex()]
    if (cur && !isModelReady(cur)) {
      var active = activeModelIndices()
      if (active.length > 0) {
        var fallback = modelChoices[active[0]]
        provider = fallback.provider
        model = fallback.id
      }
    }
    if (isProviderHidden(modelPickerNewVendor)) {
      for (var i = 0; i < visibleProviderTabs.length; i++) {
        if (visibleProviderTabs[i].id !== "all") {
          modelPickerNewVendor = visibleProviderTabs[i].id
          break
        }
      }
    }
    if (hintCategory !== "") updateSpecialistHint(hintCategory)
  }

  function setProviderHidden(vendorKey, hidden) {
    var vk = String(vendorKey || "").toLowerCase()
    if (vk.length === 0) return
    var next = []
    for (var i = 0; i < hiddenProviders.length; i++) {
      var v = String(hiddenProviders[i] || "").toLowerCase()
      if (v.length > 0 && v !== vk && next.indexOf(v) < 0) next.push(v)
    }
    if (hidden === true) next.push(vk)
    hiddenProviders = next
    saveConfig("hiddenProviders", JSON.stringify(next), "json")
    if (hidden === true && modelPickerVendorFilter === vk) {
      modelPickerVendorFilter = "all"
    }
    if (hidden === true) {
      var cur = modelChoices[modelIndex()]
      if (cur && !isModelReady(cur)) {
        var active = activeModelIndices()
        if (active.length > 0) pickModelAt(active[0])
      }
      if (modelPickerNewVendor === vk) {
        for (var t = 0; t < visibleProviderTabs.length; t++) {
          if (visibleProviderTabs[t].id !== "all") {
            modelPickerNewVendor = visibleProviderTabs[t].id
            break
          }
        }
      }
    }
    if (hintCategory !== "") updateSpecialistHint(hintCategory)
  }

  readonly property var visibleProviderTabs: {
    var out = [{ id: "all", label: activeLang === "no" ? "Alle" : "All" }]
    var seen = ({ "all": true })
    if (Array.isArray(providerStatuses) && providerStatuses.length > 0) {
      for (var i = 0; i < providerStatuses.length; i++) {
        var st = providerStatuses[i]
        if (!st || !st.vendor) continue
        var vk = String(st.vendor).toLowerCase()
        if (seen[vk] || isProviderHidden(vk)) continue
        seen[vk] = true
        out.push({ id: vk, label: providerDisplayLabel(vk) })
      }
      return out
    }
    var fallback = ["gemini", "anthropic", "xai", "openai", "qwen", "local"]
    for (var f = 0; f < fallback.length; f++) {
      if (!isProviderHidden(fallback[f])) out.push({ id: fallback[f], label: providerDisplayLabel(fallback[f]) })
    }
    return out
  }

  function isModelReady(m) {
    if (!m) return false
    var id = String(m.id || "").toLowerCase()
    var vk = String(m.vendorKey || "").toLowerCase()
    if (isProviderHidden(vk)) return false
    var st = providerStatusFor(vk)
    if (id.indexOf("gpt-oss-") === 0) {
      var gem = providerStatusFor("gemini")
      return (!isProviderHidden("gemini") && gem !== null && gem.hasCli === true) || (st !== null && st.hasApi === true)
    }
    if (!st) return false
    if (isModelApiOnly(id, vk)) return st.hasApi === true
    return st.ready === true
  }

  function isVendorReady(vendorKey) {
    var st = providerStatusFor(vendorKey)
    return st !== null && st.ready === true
  }

  function activeModelIndices() {
    var out = []
    for (var i = 0; i < modelChoices.length; i++) {
      if (isModelReady(modelChoices[i])) out.push(i)
    }
    return out
  }

  function cycleActiveModel() {
    var active = activeModelIndices()
    if (active.length === 0) return
    var cur = modelIndex()
    var pos = active.indexOf(cur)
    var nextIdx = pos >= 0 ? active[(pos + 1) % active.length] : active[0]
    pickModelAt(nextIdx)
  }

  readonly property string modelLabel: {
    for (var i = 0; i < modelChoices.length; i++)
      if (modelChoices[i].id === model) return modelChoices[i].label
    return model
  }

  readonly property string stage: {
    if (imagePath === "") return "idle"
    if (inflight !== "" || busy) return "analysing"
    if (answer !== "") return "viewed"
    return "ready"
  }

  readonly property color stageColor: {
    if (stage === "analysing") return colAnalysing
    if (stage === "viewed") return colSuccess
    if (stage === "ready") return colReady
    return dim
  }

  readonly property string stageLabel: {
    if (stage === "analysing") return paused ? t("paused") : t("scanning")
    if (stage === "viewed") return t("answered")
    return t("ready")
  }

  readonly property string stageTip: {
    if (stage === "analysing") return paused ? t("tipStatusPaused") : t("tipStatusScanning")
    if (stage === "viewed") return t("tipStatusViewed")
    if (stage === "ready") return t("tipStatusReady")
    return t("tipStatusIdle")
  }

  function setHover(item, active, text) {
    if (active && text !== "") {
      hoverTip = text
      hoverItem = item
      tooltipShown = false
      tooltipDelay.restart()
    } else if (!active && hoverItem === item) {
      clearHover()
    }
  }

  function clearHover() {
    hoverTip = ""
    hoverItem = null
    tooltipShown = false
    tooltipDelay.stop()
  }

  function positionTooltip() {
    if (!hoverItem || hoverTip === "" || !windowOpen) {
      tooltipShown = false
      return
    }
    var topCenter = hoverItem.mapToItem(mainCard, hoverItem.width / 2, 0)
    var bottomPos = hoverItem.mapToItem(mainCard, 0, hoverItem.height)
    var tw = tooltipBox.implicitWidth
    var th = tooltipBox.implicitHeight
    var margin = Style.space(10)
    var tx = Math.max(margin, Math.min(mainCard.width - tw - margin, topCenter.x - tw / 2))
    var ty = bottomPos.y + Style.space(6)
    if (ty + th + Style.space(6) > mainCard.height) {
      ty = Math.max(Style.space(6), topCenter.y - th - Style.space(6))
    }
    tooltipX = tx
    tooltipY = ty
    tooltipShown = true
  }

  readonly property string producerKind: {
    var p = String(provider || "").toLowerCase()
    var m = String(model || "").toLowerCase()
    if (p === "local" || p === "ollama") return "local"
    if (p === "opencode") return "opencode"
    if (p === "qwen" || m.indexOf("qwen") === 0 || m.indexOf("qwq") === 0) return "qwen"
    if (p === "openai" || p === "codex" || m.indexOf("gpt") === 0 || /^o[134](-|$)/.test(m)) return "openai"
    if (p === "grok" || p === "xai" || m.indexOf("grok") === 0) return "xai"
    if (p === "anthropic" || p === "claude" || m.indexOf("claude") >= 0) return "anthropic"
    if (p !== "" && p !== "agy" && p !== "gemini") return p
    return "gemini"
  }

  readonly property string producerName: {
    if (producerKind === "local") return "Local"
    if (producerKind === "opencode") return "OpenCode"
    if (producerKind === "openai") return "OpenAI"
    if (producerKind === "xai") return "xAI"
    if (producerKind === "anthropic") return "Anthropic"
    if (producerKind === "qwen") return "Qwen"
    if (producerKind === "gemini") return "Gemini"
    var st = providerStatusFor(producerKind)
    return st && st.label ? String(st.label) : producerKind
  }

  function applyThemeColors(raw) {
    var lines = String(raw || "").split("\n")
    var y = ""
    var g = ""
    var c3 = ""
    var c2 = ""
    for (var i = 0; i < lines.length; i++) {
      var m = lines[i].match(/^\s*([A-Za-z0-9_-]+)\s*=\s*["']?(#[0-9A-Fa-f]{6})/)
      if (!m) continue
      if (m[1] === "yellow") y = m[2]
      else if (m[1] === "green") g = m[2]
      else if (m[1] === "color3") c3 = m[2]
      else if (m[1] === "color2") c2 = m[2]
    }
    themeYellowHex = y || c3
    themeGreenHex = g || c2
  }

  function loadProviders() {
    if (providersProc.running) return
    providersProc.command = [binPath(), "providers"]
    providersProc.running = true
  }

  function loadAvailableModels(force) {
    if (modelsProc.running) return
    loadingModels = true
    var cmd = [binPath(), "models", "--lang", activeLang]
    if (force === true) cmd.push("--refresh")
    modelsProc.command = cmd
    modelsProc.running = true
  }

  function applyAvailableModels(raw) {
    loadingModels = false
    try {
      var obj = JSON.parse(String(raw || "{}"))
      if (obj && typeof obj === "object") availableModels = obj
    } catch (e) {}
  }

  function applyProviders(raw) {
    try {
      var arr = JSON.parse(String(raw || "[]"))
      if (Array.isArray(arr)) {
        providerStatuses = arr
        ensureActiveModelReady()
      }
    } catch (e) {}
  }

  function setApiKey(vendor, apiKey) {
    if (!vendor) return
    keySetProc.command = [binPath(), "key-set", String(vendor), String(apiKey || "")]
    keySetProc.running = true
  }

  function pluginDir() {
    var dir = manifest && manifest.__sourceDir ? String(manifest.__sourceDir) : ""
    if (dir.length > 0) return dir.replace(/\/$/, "")
    return Quickshell.env("HOME") + "/.config/omarchy/plugins/io.github.7eleven77.aeye"
  }

  function binPath() {
    return pluginDir() + "/bin/aeye"
  }

  function fileUrl(path, version) {
    if (!path) return ""
    var base = "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F")
    var ver = version !== undefined ? version : imageVersion
    return ver > 0 ? (base + "?v=" + ver) : base
  }

  function applyConfig(raw) {
    var obj
    try { obj = JSON.parse(String(raw || "{}")) } catch (e) { return }
    if (obj.visionOverride === true && obj.provider && obj.model) {
      userPickedModel = true
      var savedProv = String(obj.provider)
      var savedMod = String(obj.model)
      if (savedProv === "agy") {
        var infVk = inferVendorForModel(savedMod, "gemini")
        if (infVk !== "gemini" && infVk !== "anthropic") {
          savedProv = vendorMeta(infVk).provider
        }
      }
      provider = savedProv
      model = savedMod
    }
    if (obj.autosend !== undefined && obj.autosend !== null) {
      autosend = obj.autosend === true
      minimalMode = autosend
    } else if (obj.minimalMode !== undefined && obj.minimalMode !== null) {
      autosend = obj.minimalMode === true
      minimalMode = autosend
    }
    if (obj.minimizeOnSend !== undefined && obj.minimizeOnSend !== null) minimizeOnSend = obj.minimizeOnSend === true
    if (obj.showReason !== undefined && obj.showReason !== null) showReason = obj.showReason === true
    if (obj.systemDebug !== undefined && obj.systemDebug !== null) systemDebug = obj.systemDebug === true
    if (obj.agentMemory !== undefined && obj.agentMemory !== null) agentMemory = obj.agentMemory === true
    if (obj.autoDelegate !== undefined && obj.autoDelegate !== null) autoDelegate = obj.autoDelegate !== false
    if (obj.customContext !== undefined && obj.customContext !== null) customContext = String(obj.customContext)
    if (obj.contextFile !== undefined && obj.contextFile !== null) contextFile = String(obj.contextFile)
    if (obj.providerAuthMode && typeof obj.providerAuthMode === "object") providerAuthMode = obj.providerAuthMode
    if (obj.modelAuthMode && typeof obj.modelAuthMode === "object") modelAuthMode = obj.modelAuthMode
    if (Array.isArray(obj.sessionHistory)) sessionHistory = obj.sessionHistory
    if (obj.lastSaveDir && String(obj.lastSaveDir).length > 0) lastSaveDir = String(obj.lastSaveDir)
    if (obj.watch !== undefined && obj.watch !== null) watch = obj.watch === true
    if (obj.lang && String(obj.lang).length > 0) lang = String(obj.lang)
    if (obj.hudPlacement && String(obj.hudPlacement).length > 0) {
      var hp = String(obj.hudPlacement)
      if (hp === "bottom" || hp === "top" || hp === "corner" || hp === "dock-right" || hp === "dock-left")
        hudPlacement = hp
    }
    if (Array.isArray(obj.customPrompts)) {
      var clean = []
      for (var i = 0; i < obj.customPrompts.length; i++) {
        var p = String(obj.customPrompts[i] || "").replace(/^\s+|\s+$/g, "")
        if (p.length > 0 && clean.indexOf(p) < 0) clean.push(p)
      }
      customPrompts = clean
    }
    if (obj.stickyPrompt !== undefined && obj.stickyPrompt !== null) {
      stickyPrompt = String(obj.stickyPrompt).replace(/^\s+|\s+$/g, "")
    }
    if (Array.isArray(obj.hiddenProviders)) {
      var cleanHid = []
      for (var h = 0; h < obj.hiddenProviders.length; h++) {
        var hv = String(obj.hiddenProviders[h] || "").replace(/^\s+|\s+$/g, "").toLowerCase()
        if (hv.length > 0 && cleanHid.indexOf(hv) < 0) cleanHid.push(hv)
      }
      hiddenProviders = cleanHid
    }
    if (Array.isArray(obj.customModels)) {
      var cleanMods = []
      for (var m = 0; m < obj.customModels.length; m++) {
        var cm = obj.customModels[m]
        if (cm && cm.id && String(cm.id).length > 0) {
          var resolvedVk = inferVendorForModel(cm.id, cm.vendorKey || cm.provider)
          var meta = vendorMeta(resolvedVk)
          cleanMods.push({
            provider: meta.provider,
            vendorKey: meta.vendorKey,
            id: String(cm.id),
            label: String(cm.label || cm.id),
            vendor: meta.vendor,
            badge: String(cm.badge || "Custom"),
            tipKey: "tipModelPill",
            custom: true
          })
        }
      }
      customModels = cleanMods
    }
    ensureActiveModelReady()
  }

  property bool suppressConfigReload: false

  function saveConfig(key, value, type) {
    suppressConfigReload = true
    configReloadCooldown.stop()
    var cmd = [binPath(), "config-set", key, String(value), type || "string"]
    if (configProc.running) configProc.queue = configProc.queue.concat([cmd])
    else {
      configProc.command = cmd
      configProc.running = true
    }
  }

  function saveConfigPatch(obj) {
    suppressConfigReload = true
    configReloadCooldown.stop()
    var cmd = [binPath(), "config-patch", JSON.stringify(obj)]
    if (configProc.running) configProc.queue = configProc.queue.concat([cmd])
    else {
      configProc.command = cmd
      configProc.running = true
    }
  }

  function pickAutosend(on) {
    autosend = on
    minimalMode = on
    saveConfigPatch({ autosend: on, minimalMode: on })
    if (on && windowOpen && imagePath !== "" && answer === "" && note === "" && !busy && inflight === "") {
      startInitialAnalyze("")
    }
  }

  function setProviderAuthMode(vendor, mode) {
    var v = String(vendor || "").toLowerCase()
    var m = String(mode || "cli").toLowerCase() === "api" ? "api" : "cli"
    if (v.length === 0) return
    var next = {}
    var keys = Object.keys(providerAuthMode || {})
    for (var i = 0; i < keys.length; i++) next[keys[i]] = providerAuthMode[keys[i]]
    next[v] = m
    providerAuthMode = next
    configProc.reloadProvidersAfter = true
    saveConfig("providerAuthMode", JSON.stringify(next), "json")
  }

  function setModelAuthMode(modelId, mode) {
    var id = String(modelId || "")
    var m = String(mode || "cli").toLowerCase() === "api" ? "api" : "cli"
    if (id.length === 0) return
    var next = {}
    var keys = Object.keys(modelAuthMode || {})
    for (var i = 0; i < keys.length; i++) next[keys[i]] = modelAuthMode[keys[i]]
    next[id] = m
    modelAuthMode = next
    configProc.reloadProvidersAfter = true
    saveConfig("modelAuthMode", JSON.stringify(next), "json")
  }

  function toggleFullscreen() {
    fullscreen = !fullscreen
    if (isDocked) {
      remapping = true
      remapTimer.restart()
    }
  }

  function pickMinimizeOnSend(on) {
    minimizeOnSend = on
    saveConfig("minimizeOnSend", on ? "true" : "false", "bool")
  }

  function pickShowReason(on) {
    showReason = on
    saveConfig("showReason", on ? "true" : "false", "bool")
  }

  function pickSystemDebug(on) {
    systemDebug = on
    if (on) {
      if (!isModelReasoning(model)) {
        var best = bestReadyReasoningModel()
        if (best && best.id !== model) {
          preSysDebugModelId = model
          preSysDebugProvider = provider
          provider = best.provider
          model = best.id
          saveConfigPatch({ systemDebug: true, visionOverride: true, provider: best.provider, model: best.id })
          return
        }
      }
      saveConfig("systemDebug", "true", "bool")
    } else {
      if (preSysDebugModelId !== "") {
        var restoreId = preSysDebugModelId
        var restoreProv = preSysDebugProvider
        preSysDebugModelId = ""
        preSysDebugProvider = ""
        model = restoreId
        provider = restoreProv
        saveConfigPatch({ systemDebug: false, provider: restoreProv, model: restoreId })
        return
      }
      saveConfig("systemDebug", "false", "bool")
    }
  }

  function pickMinimalMode(on) {
    minimalMode = on
    saveConfig("minimalMode", on ? "true" : "false", "bool")
  }

  function pickAgentMemory(on) {
    agentMemory = on
    saveConfig("agentMemory", on ? "true" : "false", "bool")
  }

  function pickAutoDelegate(on) {
    autoDelegate = on
    saveConfig("autoDelegate", on ? "true" : "false", "bool")
  }

  function bestSpecialistFor(cat) {
    var prefs = []
    if (cat === "code" || cat === "grammar") {
      prefs = ["claude-opus-5-5-high", "claude-opus-5-5-medium", "claude-sonnet-5-5-high", "claude-sonnet-5-5-medium", "gemini-4-neon-high", "gemini-4-argon-high", "gpt-4.1", "gpt-4o", "grok-4.7"]
    } else if (cat === "deep") {
      prefs = ["gemini-4-neon-xhigh", "gemini-4-neon-high", "gemini-4-argon-high", "claude-opus-5-5-high", "claude-sonnet-5-5-medium", "o4-mini", "gpt-4o", "grok-4.20-0309-reasoning", "grok-4.7"]
    } else if (cat === "realtime") {
      prefs = ["grok-4.7", "grok-4.20-0309-reasoning", "gemini-4-neon-high", "gemini-3.8-flash-high"]
    } else {
      prefs = ["grok-4.7", "claude-sonnet-5-5-medium", "gemini-4-argon-high", "gemini-4-neon-high", "gpt-4o"]
    }
    for (var p = 0; p < prefs.length; p++) {
      for (var i = 0; i < modelChoices.length; i++) {
        var mc = modelChoices[i]
        if (mc.id === prefs[p] && !isProviderHidden(mc.vendorKey) && isModelReady(mc))
          return mc
      }
    }
    return null
  }

  function updateSpecialistHint(cat) {
    var cleanCat = String(cat || "").toLowerCase()
    if (cleanCat !== "code" && cleanCat !== "grammar" && cleanCat !== "deep" && cleanCat !== "realtime") {
      hintModelIdx = -1
      hintCategory = ""
      return
    }
    var best = bestSpecialistFor(cleanCat)
    if (!best || best.id === model) {
      hintModelIdx = -1
      hintCategory = ""
      return
    }
    var idx = -1
    for (var i = 0; i < modelChoices.length; i++) {
      if (modelChoices[i].id === best.id) { idx = i; break }
    }
    hintModelIdx = idx
    hintCategory = idx >= 0 ? cleanCat : ""
    hintDismissed = false
  }

  function specialistHintReason(cat) {
    if (cat === "code" || cat === "grammar") return t("hintBetterCode")
    if (cat === "deep") return t("hintBetterDeep")
    if (cat === "realtime") return t("hintBetterRealtime")
    return t("hintBetterGeneral")
  }

  function scrollToBottom() {
    if (middleScroll && middleScroll.contentHeight > middleScroll.height) {
      middleScroll.contentY = Math.max(0, middleScroll.contentHeight - middleScroll.height)
    }
  }

  function classifyFollowup(question, fallbackCat) {
    var q = String(question || "").toLowerCase()
    if (/(kode|code|repo|git|github|script|terminal|bash|python|qml|json|api|cli|bug|feil|error|stack|kompil|build|test)/.test(q))
      return "code"
    if (/(dybde|depth|detalj|forklar|explain|hvorfor|why|hvordan|how|analyser|analyze|oppsummer|summarize|sammenlign|compare)/.test(q))
      return "deep"
    if (fallbackCat && fallbackCat.length > 0)
      return fallbackCat
    return "general"
  }

  function buildPriorTranscript() {
    var lines = []
    var turnNum = 0
    var shotNum = 1
    var perTurnLimit = chatHistory.length > 10 ? 900 : 1800
    for (var i = 0; i < chatHistory.length; i++) {
      var m = chatHistory[i]
      if (!m) continue
      if (m.role === "screenshot") {
        shotNum += 1
        var p = String(m.imagePath || "")
        var fname = p.lastIndexOf("/") >= 0 ? p.substring(p.lastIndexOf("/") + 1) : p
        if (m.edited === true) {
          lines.push("[System: The user edited and saved shot.png (" + fname + "). From this point onward, shot.png shows this updated edited image, while earlier turns above discussed the previous version.]")
        } else {
          lines.push("[System: The user captured and attached NEW screenshot #" + shotNum + " (" + fname + "). From this point onward, shot.png shows this new screenshot, while earlier turns above discussed the previous screenshot(s).]")
        }
        continue
      }
      if (!m.text) continue
      turnNum += 1
      var tag = m.role === "user" ? ("Turn " + turnNum + " - User") : ("Turn " + turnNum + " - Assistant (" + (m.model || "AI") + ")")
      var txt = String(m.text)
      if (m.role !== "user" && txt.length > perTurnLimit) {
        txt = txt.substring(0, perTurnLimit) + "…"
      }
      lines.push(tag + ": " + txt)
    }
    var full = lines.join("\n\n")
    return full.length > 14000 ? full.substring(0, 14000) : full
  }

  function saveCurrentSession() {
    if (!imagePath || (answer === "" && chatHistory.length === 0)) return
    var d = new Date()
    var tLbl = pad2(d.getHours()) + ":" + pad2(d.getMinutes())
    var sid = currentSessionId !== "" ? currentSessionId : (String(d.getTime()))
    currentSessionId = sid

    var serialTurns = []
    for (var i = 0; i < chatHistory.length; i++) {
      var c = chatHistory[i]
      if (c && (c.text || c.role === "screenshot")) {
        serialTurns.push({
          role: c.role,
          text: String(c.text || "").substring(0, 2000),
          imagePath: c.imagePath || "",
          edited: c.edited === true,
          model: c.model || "",
          handoffFrom: c.handoffFrom || ""
        })
      }
    }

    var firstText = serialTurns.length > 0 ? serialTurns[0].text : answer
    var oneLine = String(firstText || "").replace(/\s+/g, " ").replace(/^\s+|\s+$/g, "").substring(0, 75)
    var entry = {
      id: sid,
      timeLabel: tLbl,
      imagePath: imagePath,
      title: oneLine !== "" ? oneLine : imagePath.substring(imagePath.lastIndexOf("/") + 1),
      category: detectedCategory,
      provider: provider,
      model: model,
      activeTurnModelLabel: activeTurnModelLabel,
      handoffFromLabel: handoffFromLabel,
      answer: String(answer || "").substring(0, 3000),
      chatHistory: serialTurns,
      aiPrompts: aiPrompts
    }

    var next = [entry]
    for (var j = 0; j < sessionHistory.length && next.length < 12; j++) {
      if (sessionHistory[j] && sessionHistory[j].id !== sid) next.push(sessionHistory[j])
    }
    sessionHistory = next
    saveConfig("sessionHistory", JSON.stringify(next), "json")
  }

  function restoreSession(sess) {
    if (!sess) return
    generation += 1
    cancelInflightAsk()
    cancelInflightCrop()
    cancelInflightEdit()
    historyDrawerOpen = false
    currentSessionId = String(sess.id || "")
    imagePath = String(sess.imagePath || "")
    detectedCategory = String(sess.category || "")
    hintModelIdx = -1
    hintCategory = ""
    hintDismissed = false
    if (sess.provider) provider = String(sess.provider)
    if (sess.model) model = String(sess.model)
    activeTurnModelLabel = String(sess.activeTurnModelLabel || (producerName + " " + modelLabel))
    handoffFromLabel = String(sess.handoffFromLabel || "")
    aiPrompts = Array.isArray(sess.aiPrompts) ? sess.aiPrompts : []
    var turns = []
    if (Array.isArray(sess.chatHistory)) {
      for (var i = 0; i < sess.chatHistory.length; i++) {
        var t = sess.chatHistory[i]
        if (t && (t.text || t.role === "screenshot")) {
          turns.push({
            role: t.role,
            text: t.text || "",
            imagePath: t.imagePath || "",
            edited: t.edited === true,
            model: t.model || "",
            handoffFrom: t.handoffFrom || "",
            blocks: t.role === "assistant" ? parseMarkdownBlocks(t.text) : []
          })
        }
      }
    }
    chatHistory = turns
    answer = String(sess.answer || "")
    note = answer
    reasoning = ""
    liveThink = ""
    streamRaw = ""
    marks = []
    cropNorm = null
    imageZoom = 1.0
    selectedTurns = []
    copiedTurnIdx = -1
    copiedChatFeedback = false
    revealedActionsTurn = -2
    saveTargetText = ""
    suggestionIdx = 0
    saveDrawerOpen = false
    saveTargetTurn = -2
    saveStatus = ""
    saveStatusMsg = ""
    savePathText = ""
    errorText = ""
    lastPromptSent = ""
    editChanged = false
    editUpdatedPath = ""
    pendingEditedShot = false
    pendingNewShot = false
    compactChatMode = false
    if (typeof markCanvas !== "undefined" && markCanvas) markCanvas.requestPaint()
  }

  function clearSessionHistory() {
    sessionHistory = []
    historyDrawerOpen = false
    saveConfig("sessionHistory", "[]", "json")
  }

  function pickHudPlacement(mode) {
    var allowed = ["bottom", "top", "corner", "dock-right", "dock-left"]
    if (allowed.indexOf(mode) < 0) mode = "bottom"
    var prev = hudPlacement
    var wasDocked = prev === "dock-right" || prev === "dock-left"
    var willDock = mode === "dock-right" || mode === "dock-left"
    hudPlacement = mode
    hasCustomPos = false
    saveConfig("hudPlacement", mode, "string")
    // Brief surface remap when entering/leaving/flipping Hyprland tiled dock so
    // Hyprland immediately recalculates exclusiveZone and tiles windows cleanly.
    if (windowOpen && (wasDocked !== willDock || (willDock && prev !== mode))) {
      remapping = true
      remapTimer.restart()
    }
  }

  function nextHudPlacement() {
    var order = ["bottom", "top", "corner", "dock-right", "dock-left"]
    var idx = order.indexOf(hudPlacement)
    return order[(idx + 1) % order.length]
  }

  function placementIcon(mode) {
    if (mode === "top") return "⬆"
    if (mode === "corner") return "⬊"
    if (mode === "dock-right") return "◨"
    if (mode === "dock-left") return "◧"
    return "⬇"
  }

  function placementLabel(mode) {
    if (mode === "top") return t("posTopName")
    if (mode === "corner") return t("posCornerName")
    if (mode === "dock-right") return t("posDockRightName")
    if (mode === "dock-left") return t("posDockLeftName")
    return t("posBottomName")
  }

  function cycleHudPlacement() {
    pickHudPlacement(nextHudPlacement())
  }

  function cycleLocale(dir) {
    var idx = 0
    for (var i = 0; i < supportedLocales.length; i++) {
      if (supportedLocales[i].code === lang) { idx = i; break }
    }
    var nextIdx = (idx + (dir < 0 ? -1 : 1) + supportedLocales.length) % supportedLocales.length
    lang = supportedLocales[nextIdx].code
    saveConfig("lang", lang, "string")
    hint = "Locale: " + localeDisplayLabel
    if (availableModels && Object.keys(availableModels).length > 0) loadAvailableModels(false)
  }

  function addCustomPromptText(rawText) {
    var text = String(rawText || "").replace(/^\s+|\s+$/g, "")
    if (text.length === 0) return false
    if (customPrompts.indexOf(text) >= 0) return false
    var next = customPrompts.concat([text])
    customPrompts = next
    saveConfig("customPrompts", JSON.stringify(next), "json")
    return true
  }

  function addCustomPrompt() {
    if (addCustomPromptText(draft)) draft = ""
  }

  function removeCustomPrompt(phrase) {
    var next = []
    for (var i = 0; i < customPrompts.length; i++) {
      if (customPrompts[i] !== phrase) next.push(customPrompts[i])
    }
    customPrompts = next
    saveConfig("customPrompts", JSON.stringify(next), "json")
    if (stickyPrompt === phrase) setStickyPrompt("")
  }

  function setStickyPrompt(rawText) {
    var txt = String(rawText || "").replace(/^\s+|\s+$/g, "")
    stickyPrompt = txt
    saveConfig("stickyPrompt", txt, "string")
    if (txt.length > 0 && customPrompts.indexOf(txt) < 0) {
      addCustomPromptText(txt)
    }
  }

  function toggleStickyPrompt(phrase) {
    var txt = String(phrase || "").replace(/^\s+|\s+$/g, "")
    if (txt.length === 0) return
    if (stickyPrompt === txt) setStickyPrompt("")
    else setStickyPrompt(txt)
  }

  function cycleSuggestion(dir) {
    if (inlineSuggestions.length <= 1) return
    var d = dir < 0 ? -1 : 1
    suggestionIdx = (suggestionIdx + d + inlineSuggestions.length) % inlineSuggestions.length
  }

  function acceptGhostSuggestion() {
    var full = matchingGhostCompletion
    if (full.length === 0) return false
    draft = full
    userTyped = true
    Qt.callLater(function() {
      draftInput.forceActiveFocus()
      draftInput.cursorPosition = draftInput.text.length
    })
    return true
  }

  function toggleMessageActions(turnId) {
    revealedActionsTurn = (revealedActionsTurn === turnId) ? -2 : turnId
  }

  function loadScreenshotsDir() {
    if (screenshotsDirProc.running) return
    screenshotsDirProc.command = [binPath(), "screenshots-dir"]
    screenshotsDirProc.running = true
  }

  function applyScreenshotsDir(raw) {
    var dir = String(raw || "").replace(/\r?\n$/, "").replace(/^\s+|\s+$/g, "")
    if (dir.length === 0) return
    var home = String(Quickshell.env("HOME") || "").replace(/\/+$/, "")
    if (home !== "" && (dir === home || dir.indexOf(home + "/") === 0)) {
      dir = "~" + dir.substring(home.length)
    }
    screenshotsDirDisplay = dir
  }

  function loadRecentScreenshots() {
    loadScreenshotsDir()
    if (screenshotsProc.running) return
    loadingScreenshots = true
    screenshotsProc.command = [binPath(), "list-screenshots", "24"]
    screenshotsProc.running = true
  }

  function applyRecentScreenshots(raw) {
    loadingScreenshots = false
    try {
      var arr = JSON.parse(String(raw || "[]"))
      if (Array.isArray(arr)) recentScreenshots = arr
    } catch (e) {}
  }

  function openScreenshotsDir() {
    Quickshell.execDetached([binPath(), "open-screenshots-dir"])
  }

  function openPreviousScreenshot(path) {
    var p = String(path || "").replace(/^\s+|\s+$/g, "")
    if (p.length === 0) return
    screenshotsDrawerOpen = false
    compose(JSON.stringify({ path: p, forceOpen: true }))
  }

  function setCustomContext(rawText) {
    var txt = String(rawText || "").replace(/^\s+|\s+$/g, "")
    customContext = txt
    saveConfig("customContext", txt, "string")
  }

  function setContextFile(rawPath) {
    var p = String(rawPath || "").replace(/^\s+|\s+$/g, "")
    contextFile = p
    saveConfig("contextFile", p, "string")
  }

  function editContextFile(rawPath) {
    var p = String(rawPath || "").replace(/^\s+|\s+$/g, "")
    if (contextToolProc.running) contextToolProc.running = false
    contextToolProc.command = p.length > 0 ? [binPath(), "edit-context", p] : [binPath(), "edit-context"]
    contextToolProc.running = true
  }

  function pickContextFile() {
    if (contextToolProc.running) contextToolProc.running = false
    contextToolProc.command = [binPath(), "pick-context"]
    contextToolProc.running = true
  }

  function onContextToolLine(line) {
    var parts = String(line || "").split("\t")
    if (parts[0] === "OK" && parts.length > 1) {
      var chosen = parts.slice(1).join("\t").replace(/^\s+|\s+$/g, "")
      if (chosen.length > 0) contextFile = chosen
    }
  }

  function pickModelAt(index) {
    userPickedModel = true
    var choice = modelChoices[(index + modelChoices.length) % modelChoices.length]
    provider = choice.provider
    model = choice.id
    handoffFromLabel = ""
    hintModelIdx = -1
    hintCategory = ""
    hintDismissed = false
    // Single atomic write prevents FileView from reloading half-updated provider/model pairs
    saveConfigPatch({ visionOverride: true, provider: choice.provider, model: choice.id })
    hint = ""
  }

  function modelIndex() {
    for (var i = 0; i < modelChoices.length; i++)
      if (modelChoices[i].id === model) return i
    return 0
  }

  function usePrompt(phrase) {
    draft = phrase
    userTyped = true
    focusField()
  }

  function normalizeCopiedText(raw) {
    return String(raw || "").replace(/[\u2028\u2029]/g, "\n")
  }

  function copyRawText(raw) {
    var txt = normalizeCopiedText(raw)
    if (txt.length === 0) return false
    Quickshell.execDetached([binPath(), "copy", txt])
    return true
  }

  function handleTextEditKey(event, editor, allowCut) {
    if (!editor) return
    var isCopy = event.matches(StandardKey.Copy)
      || ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_C)
    var isCut = allowCut === true && event.matches(StandardKey.Cut)
    if (!isCopy && !isCut) return
    var sel = ""
    if (editor.selectionStart !== editor.selectionEnd) {
      if (typeof editor.getText === "function") {
        sel = normalizeCopiedText(editor.getText(editor.selectionStart, editor.selectionEnd))
      } else {
        sel = normalizeCopiedText(editor.selectedText)
      }
    } else if (editor.selectedText) {
      sel = normalizeCopiedText(editor.selectedText)
    }
    if (sel.length === 0) return
    copyRawText(sel)
    if (isCut && typeof editor.remove === "function") {
      var a = Math.min(editor.selectionStart, editor.selectionEnd)
      var b = Math.max(editor.selectionStart, editor.selectionEnd)
      editor.remove(a, b)
      if (editor === draftInput) root.draft = editor.text
    }
    event.accepted = true
  }

  function copyAnswer() {
    if (!copyRawText(answer)) return
    copiedBlockIdx = -1
    copiedTurnIdx = -1
    copiedChatFeedback = false
    copiedFeedback = true
    copyResetTimer.restart()
  }

  function copySingleTurn(rawText, turnIdx) {
    var txt = String(rawText || "").replace(/^\s+|\s+$/g, "")
    if (!copyRawText(txt)) return
    copiedBlockIdx = -1
    copiedFeedback = false
    copiedChatFeedback = false
    copiedTurnIdx = turnIdx
    copyResetTimer.restart()
  }

  function isTurnSelected(turnIdx) {
    return selectedTurns.indexOf(turnIdx) >= 0
  }

  function toggleSelectTurn(turnIdx) {
    var next = []
    var found = false
    for (var i = 0; i < selectedTurns.length; i++) {
      if (selectedTurns[i] === turnIdx) found = true
      else next.push(selectedTurns[i])
    }
    if (!found) next.push(turnIdx)
    selectedTurns = next
  }

  function copyFullChat() {
    var parts = []
    var useSelected = selectedTurns.length > 0
    for (var i = 0; i < chatHistory.length; i++) {
      if (useSelected && selectedTurns.indexOf(i) < 0) continue
      var m = chatHistory[i]
      if (!m) continue
      if (m.role === "screenshot") {
        parts.push("[" + (m.text || t("newShotAttached")) + ": " + (m.imagePath || "") + "]")
      } else if (m.text) {
        var hdr = m.role === "user" ? "**You:**" : ("**" + (m.model || (producerName + " " + modelLabel)) + ":**")
        parts.push(hdr + "\n" + String(m.text).replace(/^\s+|\s+$/g, ""))
      }
    }
    if (answer !== "" && (!useSelected || selectedTurns.indexOf(999999) >= 0)) {
      var curHdr = "**" + (activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel)) + ":**"
      parts.push(curHdr + "\n" + String(answer).replace(/^\s+|\s+$/g, ""))
    }
    if (parts.length === 0) return
    var fullText = parts.join("\n\n---\n\n")
    if (!copyRawText(fullText)) return
    copiedBlockIdx = -1
    copiedTurnIdx = -1
    copiedFeedback = false
    copiedChatFeedback = true
    if (useSelected) selectedTurns = []
    copyResetTimer.restart()
  }

  function copyCodeBlock(rawCode, idx) {
    if (!copyRawText(rawCode)) return
    copiedBlockIdx = idx
    copyResetTimer.restart()
  }

  function pad2(n) { return n < 10 ? ("0" + n) : String(n) }

  function defaultSavePath(ext) {
    var d = new Date()
    var stamp = d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate()) + "-" + pad2(d.getHours()) + pad2(d.getMinutes())
    var dir = String(lastSaveDir || "~/Documents").replace(/\/+$/, "")
    var suffix = ext || ".txt"
    return dir + "/aeye-" + stamp + suffix
  }

  function openSaveDrawer(customText, turnId) {
    var target = (customText !== undefined && customText !== null && String(customText).length > 0) ? String(customText) : ""
    var tid = (turnId !== undefined && turnId !== null) ? Number(turnId) : 999999
    if (saveDrawerOpen && saveTargetTurn !== tid) {
      saveTargetTurn = tid
      saveTargetText = target
      saveStatus = ""
      saveStatusMsg = ""
      if (savePathText === "") savePathText = defaultSavePath(".txt")
      Qt.callLater(function() { savePathInput.forceActiveFocus() })
      return
    }
    saveDrawerOpen = !saveDrawerOpen
    if (saveDrawerOpen) {
      saveTargetTurn = tid
      saveTargetText = target
      saveStatus = ""
      saveStatusMsg = ""
      if (savePathText === "") savePathText = defaultSavePath(".txt")
      Qt.callLater(function() { savePathInput.forceActiveFocus() })
    } else {
      saveTargetTurn = -2
      saveTargetText = ""
    }
  }

  function setSaveFolder(dir) {
    var cleanDir = String(dir || "~/Documents").replace(/\/+$/, "")
    if (cleanDir === "") cleanDir = "~"
    var cur = String(savePathText || "").replace(/^\s+|\s+$/g, "")
    var base = ""
    if (cur !== "") {
      var slash = cur.lastIndexOf("/")
      base = slash >= 0 ? cur.substring(slash + 1) : cur
    }
    if (base === "") {
      var d = new Date()
      base = "aeye-" + d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate()) + "-" + pad2(d.getHours()) + pad2(d.getMinutes()) + ".txt"
    }
    savePathText = cleanDir + "/" + base
    lastSaveDir = cleanDir
    saveConfig("lastSaveDir", cleanDir, "string")
  }

  function setSaveExtension(ext) {
    var cur = String(savePathText || defaultSavePath(ext)).replace(/^\s+|\s+$/g, "")
    var slash = cur.lastIndexOf("/")
    var dir = slash >= 0 ? cur.substring(0, slash + 1) : ""
    var fname = slash >= 0 ? cur.substring(slash + 1) : cur
    if (fname === "") fname = "aeye-note"
    var dot = fname.lastIndexOf(".")
    if (dot > 0) fname = fname.substring(0, dot) + ext
    else fname = fname + ext
    savePathText = dir + fname
  }

  function runExportFile() {
    var dest = String(savePathText || "").replace(/^\s+|\s+$/g, "")
    var exportBody = saveTargetText !== "" ? saveTargetText : answer
    if (dest.length === 0 || !exportBody || exportProc.running) return
    var slash = dest.lastIndexOf("/")
    if (slash > 0) {
      var dir = dest.substring(0, slash)
      if (dir !== "" && dir !== lastSaveDir) {
        lastSaveDir = dir
        saveConfig("lastSaveDir", dir, "string")
      }
    }
    var pastTurn = saveTargetTurn >= 0 && saveTargetTurn < chatHistory.length
      ? chatHistory[saveTargetTurn] : null
    var exportPrompt = lastPromptSent || ""
    if (pastTurn) {
      exportPrompt = ""
      for (var i = saveTargetTurn - 1; i >= 0; i--) {
        if (chatHistory[i].role === "user") {
          exportPrompt = chatHistory[i].text || ""
          break
        }
      }
    }
    var payload = JSON.stringify({
      model: pastTurn ? (pastTurn.model || "") : (activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel)),
      prompt: exportPrompt,
      reasoning: showReason && !pastTurn ? (reasoning || "") : "",
      answer: exportBody,
      sysdebug: !pastTurn && systemDebug
    })
    saveStatus = ""
    saveStatusMsg = ""
    exportProc.targetTurn = saveTargetTurn
    exportProc.targetGeneration = generation
    exportProc.command = [binPath(), "export-file", dest, payload]
    exportProc.running = true
  }

  function onExportLine(line) {
    if (!saveDrawerOpen || saveTargetTurn !== exportProc.targetTurn || generation !== exportProc.targetGeneration) return
    var s = String(line || "").replace(/\r?\n$/, "")
    var home = String(Quickshell.env("HOME") || "").replace(/\/+$/, "")
    if (s.indexOf("OK\t") === 0) {
      var savedTo = s.substring(3)
      if (home !== "" && (savedTo === home || savedTo.indexOf(home + "/") === 0)) savedTo = "~" + savedTo.substring(home.length)
      if (saveStatus !== "warn") {
        saveStatus = "ok"
        saveStatusMsg = t("saved") + ": " + savedTo
        saveResetTimer.restart()
      }
    } else if (s.indexOf("WARN\t") === 0) {
      var warnTxt = s.substring(5)
      if (home !== "") warnTxt = warnTxt.split(home + "/").join("~/")
      saveResetTimer.stop()
      saveStatus = "warn"
      saveStatusMsg = warnTxt
    } else if (s.indexOf("ERR\t") === 0) {
      saveResetTimer.stop()
      saveStatus = "err"
      saveStatusMsg = s.substring(4)
    }
  }

  function escapeHtml(s) {
    return String(s || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
  }

  function colorCss(c) {
    return String(c || "#ffffff")
  }

  // Strictly HTML-escaped inline Markdown (code spans, bold, italic, links)
  function formatInlineHtml(raw) {
    var src = String(raw || "")
    var codes = []
    // Stash inline code spans first so ** / * inside code aren't touched
    src = src.replace(/`([^`\n]+)`/g, function(_, inner) {
      var idx = codes.length
      codes.push(escapeHtml(inner))
      return "\uE000CODE" + idx + "\uE001"
    })
    var out = escapeHtml(src)
    // Links [text](url) -> clean underlined accent label
    out = out.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, function(_, label) {
      return "<span style=\"color:" + colorCss(Commons.Color.accent) + "\"><u>" + label + "</u></span>"
    })
    // Bold **text** — high-contrast bright white/black so it pops cleanly on every theme
    out = out.replace(/\*\*([^*]+)\*\*/g, "<b style=\"color:" + colorCss(root.strongText) + "\">$1</b>")
    // Italic *text*
    out = out.replace(/(^|[^*])\*([^*\n]+)\*/g, "$1<i>$2</i>")
    // Restore inline code spans styled in warm high-contrast gold/amber
    out = out.replace(/\uE000CODE(\d+)\uE001/g, function(_, n) {
      var code = codes[parseInt(n, 10)] || ""
      return "<code style=\"color:" + colorCss(root.codeInlineText) + "\">" + code + "</code>"
    })
    return out
  }

  // Lightweight, 100% HTML-escaped theme-native syntax highlighter for fenced code blocks
  function highlightCodeHtml(rawCode, lang) {
    var colKw = colorCss(Commons.Color.accent)
    var colStr = colorCss(root.colSuccess)
    var colNum = colorCss(root.colAnalysing)
    var colCom = colorCss(root.dim)
    var kwRe = /^(const|let|var|function|async|await|return|if|else|elif|for|while|switch|case|break|continue|import|export|from|default|class|extends|new|try|catch|except|finally|throw|raise|def|lambda|pass|with|as|in|not|and|or|true|false|null|undefined|None|True|False|local|then|fi|do|done|esac|echo|printf|git|npm|pnpm|python3|bash|omarchy|property|readonly|signal|component)$/
    var lines = String(rawCode || "").split("\n")
    var outLines = []

    for (var li = 0; li < lines.length; li++) {
      var line = lines[li]
      var trimmed = line.replace(/^\s+/, "")
      // Full-line comments
      if (trimmed.indexOf("//") === 0 || (trimmed.indexOf("#") === 0 && lang !== "css")) {
        outLines.push("<span style=\"color:" + colCom + "\"><i>" + escapeHtml(line) + "</i></span>")
        continue
      }
      var res = ""
      var i = 0
      while (i < line.length) {
        var ch = line.charAt(i)
        // Trailing // comment
        if (ch === "/" && i + 1 < line.length && line.charAt(i + 1) === "/") {
          res += "<span style=\"color:" + colCom + "\"><i>" + escapeHtml(line.substring(i)) + "</i></span>"
          break
        }
        // Quoted strings ("...", '...', `...`)
        if (ch === "\"" || ch === "'" || ch === "`") {
          var q = ch
          var j = i + 1
          while (j < line.length) {
            if (line.charAt(j) === "\\" && j + 1 < line.length) { j += 2; continue }
            if (line.charAt(j) === q) { j += 1; break }
            j += 1
          }
          res += "<span style=\"color:" + colStr + "\">" + escapeHtml(line.substring(i, j)) + "</span>"
          i = j
          continue
        }
        // Identifiers / keywords
        if (/[A-Za-z_]/.test(ch)) {
          var k = i + 1
          while (k < line.length && /[A-Za-z0-9_-]/.test(line.charAt(k))) k += 1
          var word = line.substring(i, k)
          if (kwRe.test(word)) res += "<span style=\"color:" + colKw + "\"><b>" + escapeHtml(word) + "</b></span>"
          else res += escapeHtml(word)
          i = k
          continue
        }
        // Numbers
        if (/[0-9]/.test(ch)) {
          var m = i + 1
          while (m < line.length && /[0-9.xXa-fA-F]/.test(line.charAt(m))) m += 1
          res += "<span style=\"color:" + colNum + "\">" + escapeHtml(line.substring(i, m)) + "</span>"
          i = m
          continue
        }
        res += escapeHtml(ch)
        i += 1
      }
      outLines.push(res)
    }
    return "<pre style=\"margin:0;white-space:pre-wrap;\">" + outLines.join("\n") + "</pre>"
  }

  // Parse Markdown text into unified selectable RichText sections + fenced code cards
  function parseMarkdownBlocks(md) {
    var src = String(md || "").replace(/\r\n/g, "\n")
    if (src.replace(/^\s+|\s+$/g, "") === "") return []
    var lines = src.split("\n")
    var blocks = []
    var richParts = []
    var para = []
    var inCode = false
    var codeLang = ""
    var codeLines = []

    function flushPara() {
      if (para.length === 0) return
      richParts.push("<p style=\"margin:0 0 6px 0;\">" + para.join("<br/>") + "</p>")
      para = []
    }

    function flushRich() {
      flushPara()
      if (richParts.length === 0) return
      blocks.push({ kind: "richtext", html: richParts.join(""), raw: "", lang: "", marker: "" })
      richParts = []
    }

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      var fence = line.match(/^\s*```([A-Za-z0-9_+#.-]*)\s*$/)
      if (fence) {
        if (!inCode) {
          flushRich()
          inCode = true
          codeLang = String(fence[1] || "").toLowerCase()
          codeLines = []
        } else {
          var rawCode = codeLines.join("\n")
          blocks.push({ kind: "code", lang: codeLang, raw: rawCode, html: highlightCodeHtml(rawCode, codeLang), marker: "" })
          inCode = false
          codeLang = ""
          codeLines = []
        }
        continue
      }
      if (inCode) {
        codeLines.push(line)
        continue
      }
      var trimmed = line.replace(/^\s+|\s+$/g, "")
      if (trimmed === "") {
        flushPara()
        continue
      }
      var hm = trimmed.match(/^(#{1,6})\s+(.+)$/)
      if (hm) {
        flushPara()
        richParts.push("<p style=\"margin:8px 0 4px 0;font-weight:700;color:" + colorCss(root.strongText) + ";\">" + formatInlineHtml(hm[2]) + "</p>")
        continue
      }
      var bm = line.match(/^\s*([-*•]|\d+\.)\s+(.+)$/)
      if (bm) {
        flushPara()
        var mk = (bm[1] === "-" || bm[1] === "*") ? "•" : bm[1]
        richParts.push("<p style=\"margin:0 0 5px 10px;\"><span style=\"color:" + colorCss(Commons.Color.accent) + ";font-weight:700;\">" + escapeHtml(mk) + "&nbsp;&nbsp;</span>" + formatInlineHtml(bm[2]) + "</p>")
        continue
      }
      para.push(formatInlineHtml(trimmed))
    }
    if (inCode && codeLines.length > 0) {
      var openCode = codeLines.join("\n")
      blocks.push({ kind: "code", lang: codeLang, raw: openCode, html: highlightCodeHtml(openCode, codeLang), marker: "" })
    }
    flushRich()
    return blocks
  }

  function sendDesktopNotification(title, body) {
    notifyProc.command = [binPath(), "notify", title, body, imagePath]
    notifyProc.running = true
  }

  function sendReadyNotification(answerText) {
    notifyProc.command = [
      binPath(), "notify-ready",
      "✦ Aeye — " + t("notifReadyTitle"),
      t("notifReadyBody"),
      imagePath,
      t("notifOpenBtn"),
      t("copy"),
      String(answerText || "")
    ]
    notifyProc.running = true
  }

  function sendErrorNotification(errMsg) {
    notifyProc.command = [
      binPath(), "notify-error",
      "⚠ Aeye",
      String(errMsg || t("noResponse")),
      imagePath,
      t("notifOpenBtn")
    ]
    notifyProc.running = true
  }

  function runCapture() {
    if (captureProc.running) return
    captureProc.command = [binPath(), "capture"]
    captureProc.running = true
  }

  function runCaptureInChat() {
    if (inChatCaptureProc.running || capturingInChat || inflight !== "") return
    clearHover()
    capturingInChat = true
    windowOpen = false
    inChatCaptureProc.command = [binPath(), "capture-path"]
    inChatCaptureProc.running = true
  }

  function attachScreenshotToChat(newPath) {
    cancelInflightEdit()
    var nextHist = chatHistory.slice()
    if (answer !== "") {
      nextHist.push({
        role: "assistant",
        text: answer,
        model: activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel),
        handoffFrom: handoffFromLabel,
        blocks: answerBlocks
      })
      answer = ""
      answerBlocks = []
    }
    nextHist.push({
      role: "screenshot",
      imagePath: newPath,
      text: t("newShotAttached"),
      model: "",
      handoffFrom: "",
      blocks: []
    })
    chatHistory = nextHist
    imagePath = newPath
    lastComposedPath = newPath
    lastComposedMs = Date.now()
    handoffFromLabel = ""
    note = ""
    reasoning = ""
    liveThink = ""
    revealedActionsTurn = -2
    marks = []
    cropNorm = null
    imageZoom = 1.0
    errorText = ""
    lastPromptSent = ""
    editChanged = false
    editUpdatedPath = ""
    pendingEditedShot = false
    pendingNewShot = true
    saveCurrentSession()
    Qt.callLater(root.scrollToBottom)
    Qt.callLater(root.focusField)
  }

  function onInChatCaptureLine(line) {
    var text = String(line || "").replace(/\r?\n$/, "")
    if (text.indexOf("OK\t") === 0) {
      var newPath = text.substring(3).replace(/^\s+|\s+$/g, "")
      if (newPath.length > 0) {
        lastInChatShotPath = newPath
        capturingInChat = false
        attachScreenshotToChat(newPath)
        showWindow()
        return
      }
    }
    capturingInChat = false
    showWindow()
  }

  function imageContent() {
    var sw = shot.sourceSize.width
    var sh = shot.sourceSize.height
    if (!sw || !sh) return { x: 0, y: 0, w: shot.width, h: shot.height, sw: shot.width, sh: shot.height }
    var scale = Math.min(shot.width / sw, shot.height / sh)
    var w = sw * scale
    var h = sh * scale
    return { x: (shot.width - w) / 2, y: (shot.height - h) / 2, w: w, h: h, sw: sw, sh: sh }
  }

  function toNorm(mx, my) {
    var area = imageContent()
    var x = area.w > 0 ? (mx - area.x) / area.w : 0
    var y = area.h > 0 ? (my - area.y) / area.h : 0
    if (x < 0) x = 0
    if (y < 0) y = 0
    if (x > 1) x = 1
    if (y > 1) y = 1
    return { x: x, y: y }
  }

  function hitCorner(point) {
    if (!cropNorm) return ""
    var corners = [
      { id: "nw", x: cropNorm.x1, y: cropNorm.y1 },
      { id: "ne", x: cropNorm.x2, y: cropNorm.y1 },
      { id: "se", x: cropNorm.x2, y: cropNorm.y2 },
      { id: "sw", x: cropNorm.x1, y: cropNorm.y2 }
    ]
    for (var i = 0; i < corners.length; i++) {
      var dx = point.x - corners[i].x
      var dy = point.y - corners[i].y
      if (dx * dx + dy * dy < 0.0016) return corners[i].id
    }
    return ""
  }

  function moveCorner(id, point) {
    if (!cropNorm) return
    var next = { kind: "crop", x1: cropNorm.x1, y1: cropNorm.y1, x2: cropNorm.x2, y2: cropNorm.y2 }
    if (id === "nw" || id === "sw") next.x1 = point.x
    else next.x2 = point.x
    if (id === "nw" || id === "ne") next.y1 = point.y
    else next.y2 = point.y
    cropNorm = next
    markCanvas.requestPaint()
  }

  function commitDrag(from, to) {
    if (!from || !to) return
    if (Math.abs(from.x - to.x) < 0.01 && Math.abs(from.y - to.y) < 0.01) return
    if (tool === "crop") {
      cropNorm = { kind: "crop", x1: from.x, y1: from.y, x2: to.x, y2: to.y }
    } else {
      var next = marks.slice()
      next.push({ kind: tool, x1: from.x, y1: from.y, x2: to.x, y2: to.y })
      marks = next
    }
    markCanvas.requestPaint()
  }

  function clearMarks() {
    marks = []
    cropNorm = null
    markCanvas.requestPaint()
  }

  function undoLastMark() {
    if (cropNorm !== null) {
      cropNorm = null
      markCanvas.requestPaint()
      return
    }
    if (marks.length > 0) {
      marks = marks.slice(0, marks.length - 1)
      markCanvas.requestPaint()
    }
  }

  function cancelInflightCrop() {
    pendingSendAfterCrop = false
    pendingAutoReadAfterCrop = false
    cropSucceeded = false
    if (cropProc.running) {
      cropCancelled = true
      cropProc.running = false
    } else {
      cropCancelled = false
    }
  }

  function applyCrop() {
    if (!cropNorm || !imagePath || cropProc.running) return
    var area = imageContent()
    var x1 = Math.min(cropNorm.x1, cropNorm.x2)
    var y1 = Math.min(cropNorm.y1, cropNorm.y2)
    var x2 = Math.max(cropNorm.x1, cropNorm.x2)
    var y2 = Math.max(cropNorm.y1, cropNorm.y2)
    var x = Math.round(x1 * area.sw)
    var y = Math.round(y1 * area.sh)
    var w = Math.max(1, Math.round((x2 - x1) * area.sw))
    var h = Math.max(1, Math.round((y2 - y1) * area.sh))
    cropSucceeded = false
    cropCancelled = false
    pendingAutoReadAfterCrop = false
    cropProc.command = [binPath(), "crop", imagePath, w + "x" + h + "+" + x + "+" + y]
    cropProc.running = true
  }

  function onCropLine(line) {
    if (cropCancelled) return
    var text = String(line || "")
    if (text.indexOf("OK\t") === 0) {
      var outPath = text.substring(3)
      if (outPath.length > 0) {
        cropSucceeded = true
        imagePath = outPath
        imageVersion += 1
        marks = []
        cropNorm = null
        imageZoom = 1.0
        markCanvas.requestPaint()
        if (!pendingSendAfterCrop && autosend && chatHistory.length === 0 && answer === "") {
          pendingAutoReadAfterCrop = true
        } else {
          pendingEditedShot = true
        }
      }
      return
    }
    if (text.indexOf("ERR\t") === 0) {
      cropSucceeded = false
      pendingSendAfterCrop = false
      pendingAutoReadAfterCrop = false
      errorText = text.substring(4)
    }
  }

  // Multi-line visual reasoning splitter — works both incrementally while streaming and on final answer
  function splitReason(text) {
    var raw = String(text || "").replace(/^\s+/, "")
    var re = /^(REASON|Derfor):\s*/i
    if (!re.test(raw)) return { reason: "", body: raw.replace(/\s+$/, "") }
    var afterPrefix = raw.replace(re, "")
    // Explicit ANSWER: delimiter (supports multi-line bullet reasoning!)
    var ansMatch = afterPrefix.match(/\n\s*(ANSWER|SVAR):\s*/i)
    if (ansMatch) {
      var idx = ansMatch.index
      return {
        reason: afterPrefix.substring(0, idx).replace(/^\s+|\s+$/g, ""),
        body: afterPrefix.substring(idx + ansMatch[0].length).replace(/^\s+|\s+$/g, "")
      }
    }
    // Fallback: split on first blank line once content follows
    var blankIdx = afterPrefix.search(/\n\s*\n/)
    if (blankIdx >= 0) {
      return {
        reason: afterPrefix.substring(0, blankIdx).replace(/^\s+|\s+$/g, ""),
        body: afterPrefix.substring(blankIdx).replace(/^\s+|\s+$/g, "")
      }
    }
    // Still streaming the REASON section (no ANSWER/blank line yet)
    return {
      reason: afterPrefix.replace(/\s+$/, ""),
      body: ""
    }
  }

  function stripReadMetaLines(text) {
    var lines = String(text || "").split("\n")
    var out = []
    var re = /^(?:[-*•]|\d+[.)])?\s*\**(FORSLAG|SUGGESTION|CATEGORY)\**:/i
    for (var i = 0; i < lines.length; i++) {
      if (!re.test(lines[i].replace(/^\s+/, ""))) out.push(lines[i])
    }
    return out.join("\n").replace(/^\s+|\s+$/g, "")
  }

  function focusField() {
    draftInput.forceActiveFocus()
  }

  function handleEscape() {
    if (editing) {
      finishEdit(true)
      return
    }
    if (saveDrawerOpen) {
      saveDrawerOpen = false
      saveTargetTurn = -2
      saveTargetText = ""
      return
    }
    if (screenshotsDrawerOpen) {
      screenshotsDrawerOpen = false
      return
    }
    if (promptsDrawerOpen) {
      promptsDrawerOpen = false
      return
    }
    if (historyDrawerOpen) {
      historyDrawerOpen = false
      return
    }
    if (modelPickerOpen) {
      modelPickerOpen = false
      return
    }
    if (fullscreen) {
      fullscreen = false
      return
    }
    if (busy || inflight !== "") {
      stopAsk()
      return
    }
    closeWindow()
  }

  function showWindow() {
    focusPrimed = false
    windowOpen = true
    silentRun = false
    backgroundRun = false
    hasUnreadAnswer = false
    Quickshell.execDetached([binPath(), "hypr-close-guard"])
    focusPrimeTimer.restart()
    Qt.callLater(root.focusField)
  }

  function minimizeToBackground() {
    focusPrimeTimer.stop()
    focusPrimed = false
    dragging = false
    backgroundRun = true
    windowOpen = false
    clearHover()
  }

  function sendControl(action) {
    if (controlProc.running) controlProc.running = false
    controlProc.command = [binPath(), action]
    controlProc.running = true
  }

  function cancelInflightAsk() {
    paused = false
    pendingAsk = null
    if (askProc.running) {
      askStop = true
      sendControl("stop")
      askProc.running = false
    } else {
      askStop = false
    }
    busy = false
    inflight = ""
    streamStep = ""
  }

  function closeWindow() {
    focusPrimeTimer.stop()
    focusPrimed = false
    dragging = false
    windowOpen = false
    cancelInflightCrop()
    cancelInflightEdit()
    clearHover()
    if (!silentRun && !backgroundRun) {
      cancelInflightAsk()
    }
  }

  function noteShot(path) {
    var file = String(path || "").replace(/\s+$/g, "")
    if (file.length === 0 || !/\.(png|jpe?g|webp)$/i.test(file)) return
    if (capturingInChat || file === lastInChatShotPath) return
    if (editing) return
    if (file === lastComposedPath && (Date.now() - lastComposedMs) < 3000) return
    if (windowOpen && file === imagePath) {
      if (file === lastEditedWatchPath && (Date.now() - lastEditedWatchMs) < 2000) return
      refreshShot(file)
      reanalyzeAfterEdit(file)
      return
    }
    if (!watch) return
    compose(file)
  }

  function refreshShot(targetPath) {
    var next = targetPath ? String(targetPath) : ""
    if (next.length > 0 && next !== imagePath) {
      imagePath = next
    }
    imageVersion += 1
    if (previewOpen && typeof markCanvas !== "undefined" && markCanvas) {
      Qt.callLater(function() { markCanvas.requestPaint() })
    }
  }

  function reanalyzeAfterEdit(targetPath) {
    var img = (targetPath && String(targetPath).length > 0) ? String(targetPath) : imagePath
    if (!img) return
    cancelInflightCrop()
    marks = []
    cropNorm = null
    imageZoom = 1.0
    if (typeof markCanvas !== "undefined" && markCanvas) markCanvas.requestPaint()

    var hadProviderTurn = answer !== "" || note !== "" || chatHistory.length > 0 || lastPromptSent !== "" || inflight !== "" || busy || errorText !== ""
    if (!hadProviderTurn && !autosend) {
      pendingEditedShot = true
      return
    }
    pendingEditedShot = false

    var hasCompletedAnswer = answer !== "" && inflight === ""
    var hasPriorContent = hasCompletedAnswer || chatHistory.length > 0 || lastPromptSent !== ""
    if (hasPriorContent) {
      var nextHist = chatHistory.slice()
      if (hasCompletedAnswer) {
        nextHist.push({
          role: "assistant",
          text: answer,
          model: activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel),
          handoffFrom: handoffFromLabel,
          blocks: answerBlocks.length > 0 ? answerBlocks : parseMarkdownBlocks(answer)
        })
      }
      var editedCard = {
        role: "screenshot",
        imagePath: img,
        edited: true,
        text: t("editedShotAttached"),
        model: "",
        handoffFrom: "",
        blocks: []
      }
      if (nextHist.length > 0 && nextHist[nextHist.length - 1].role === "screenshot" && nextHist[nextHist.length - 1].edited === true && !hasCompletedAnswer) {
        nextHist[nextHist.length - 1] = editedCard
      } else {
        nextHist.push(editedCard)
      }
      chatHistory = nextHist
      compactChatMode = false
      handoffFromLabel = ""
      userTyped = true

      var follow = String(lastPromptSent || "").replace(/^\s+|\s+$/g, "")
      if (follow === "") follow = t("editedShotPrompt")
      var prior = buildPriorTranscript()
      if (prior === "" && note !== "") prior = note
      var editNotice = "[System: The user edited and saved shot.png after the previous turn. Examine the updated shot.png carefully and answer based on the newly edited image.]"
      if (prior.indexOf("edited and saved shot.png") < 0) {
        prior = prior !== "" ? (prior + "\n\n" + editNotice) : editNotice
      }
      launch("user", follow, prior, img)
      Qt.callLater(root.scrollToBottom)
    } else if (autosend || minimalMode) {
      answer = ""
      errorText = ""
      note = ""
      userTyped = false
      startInitialAnalyze(img)
    } else {
      launch("explain", "", "", img)
    }
  }

  function loadAgents() {
    if (agentProc.running) return
    agentProc.command = [binPath(), "agents"]
    agentProc.running = true
  }

  function applyAgents(raw) {
    var obj
    try { obj = JSON.parse(String(raw || "{}")) } catch (e) { return }
    if (obj.omarchy) omarchyAgent = String(obj.omarchy)
    if (obj.sysLang) sysLang = String(obj.sysLang)
    visionWhy = obj.why ? String(obj.why) : ""
    if (!userPickedModel && obj.provider && obj.model) {
      provider = String(obj.provider)
      model = String(obj.model)
      ensureActiveModelReady()
    }
  }

  function togglePause() {
    if (!busy && inflight === "") return
    paused = !paused
    sendControl(paused ? "pause" : "resume")
  }

  function stopAsk() {
    cancelInflightAsk()
  }

  function openTerminal() {
    var lines = [
      systemDebug ? "System Debug fix session from Aeye." : "Follow-up session from Aeye.",
      "Agent: " + omarchyAgent,
      "Image: " + imagePath,
      ""
    ]
    var transcript = buildPriorTranscript()
    if (transcript !== "") lines.push("Conversation History:\n" + transcript)
    if (note && note !== answer && transcript === "") lines.push("Context:\n" + note)
    if (draft) lines.push("Question:\n" + draft)
    else if (lastPromptSent) lines.push("Question:\n" + lastPromptSent)
    if (answer) lines.push("Previous Diagnosis / Answer:\n" + answer)
    lines.push(systemDebug
      ? "Review the diagnosis and screenshot above, inspect the relevant system state, and ask before applying any system changes."
      : "Read the image and continue from where the answer left off.")
    var text = lines.join("\n")
    Quickshell.execDetached([binPath(), "terminal", text])
    closeWindow()
  }

  function launch(mode, follow, prior, imageOverride) {
    if (cropProc.running || cropNorm !== null) return
    var image = imageOverride || imagePath
    if (!image || blockHiddenActiveProvider()) return
    generation += 1
    var gen = generation
    inflight = mode
    busy = mode !== "read"
    paused = false
    gotAnswerPath = false
    streamStep = ""
    streamRaw = ""
    liveThink = ""
    reasoning = ""
    saveDrawerOpen = false
    saveTargetTurn = -2
    saveStatus = ""
    saveStatusMsg = ""
    savePathText = ""
    if (mode !== "read") {
      answer = ""
      errorText = ""
    }
    if (follow && String(follow).length > 0) lastPromptSent = String(follow)
    var cmd = [
      binPath(), "ask",
      "--provider", provider,
      "--model", model,
      "--mode", mode,
      "--lang", (lang === "auto" ? "auto" : activeLang),
      "--image", image
    ]
    if (marks.length > 0) {
      cmd.push("--marks")
      cmd.push(JSON.stringify(marks))
    }
    if (showReason && !systemDebug) cmd.push("--reason")
    if (systemDebug) cmd.push("--sysdebug")
    if (agentMemory) cmd.push("--agent-memory")
    else cmd.push("--no-agent-memory")
    if (customContext && customContext.replace(/^\s+|\s+$/g, "").length > 0) {
      cmd.push("--context")
      cmd.push(customContext)
    }
    if (contextFile && contextFile.replace(/^\s+|\s+$/g, "").length > 0) {
      cmd.push("--context-file")
      cmd.push(contextFile)
    }
    if (follow && String(follow).length > 0) {
      cmd.push("--follow")
      cmd.push(String(follow))
      cmd.push("--prior")
      cmd.push(String(prior || "").substring(0, 14000))
    }
    activeTurnModelLabel = producerName + " " + modelLabel
    var job = { cmd: cmd, gen: gen, mode: mode }
    if (askProc.running) {
      askStop = true
      pendingAsk = job
      sendControl("stop")
      askProc.running = false
      return
    }
    askStop = false
    askProc.gen = gen
    askProc.command = cmd
    askProc.running = true
  }

  function startRead(imageOverride) {
    if (cropProc.running || cropNorm !== null) return
    launch("read", "", "", imageOverride || "")
    busy = false
  }

  function startInitialAnalyze(imageOverride) {
    if (cropProc.running || cropNorm !== null) return
    var sticky = String(stickyPrompt || "").replace(/^\s+|\s+$/g, "")
    if (sticky.length > 0) {
      launch("user", sticky, "", imageOverride || "")
    } else {
      startRead(imageOverride || "")
    }
  }

  function sendDraft() {
    var question = String(draft || "").replace(/^\s+|\s+$/g, "")
    var sticky = String(stickyPrompt || "").replace(/^\s+|\s+$/g, "")
    var wasEditedShot = pendingEditedShot
    if (question.length === 0) {
      if (aiPrompts.length > 0 && activeGhostSuggestion.length > 0) {
        question = activeGhostSuggestion
      } else if (sticky.length > 0) {
        question = sticky
      } else if (pendingNewShot || wasEditedShot || marks.length > 0 || cropNorm !== null) {
        if (wasEditedShot || (marks.length > 0 && (answer !== "" || chatHistory.length > 0))) {
          question = lastPromptSent !== "" ? lastPromptSent : t("editedShotPrompt")
        } else {
          question = t("newShotPrompt")
        }
      } else if (activeGhostSuggestion.length > 0) {
        question = activeGhostSuggestion
      }
    }
    if (question.length > 0 && sticky.length > 0 && question.toLowerCase() !== sticky.toLowerCase() && question.toLowerCase().indexOf(sticky.toLowerCase()) !== 0) {
      question = sticky + "\n" + question
    }
    if (question.length === 0 || !imagePath || blockHiddenActiveProvider()) return
    // If a crop is currently running, queue send until the cropped file is ready
    if (cropProc.running) {
      pendingSendAfterCrop = true
      return
    }
    // If user drew a Crop box and pressed Send before clicking Apply Crop, apply it automatically first
    if (cropNorm !== null) {
      pendingSendAfterCrop = true
      applyCrop()
      return
    }
    pendingSendAfterCrop = false
    pendingNewShot = false
    pendingEditedShot = false
    userTyped = true
    draft = ""
    hasUnreadAnswer = false
    compactChatMode = false

    // Push prior assistant answer & new user message into multi-turn chat thread
    var nextHist = chatHistory.slice()
    if (answer !== "") {
      nextHist.push({
        role: "assistant",
        text: answer,
        model: activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel),
        handoffFrom: handoffFromLabel,
        blocks: answerBlocks
      })
    }
    if (wasEditedShot && (answer !== "" || nextHist.length > 0)) {
      nextHist.push({
        role: "screenshot",
        imagePath: imagePath,
        edited: true,
        text: t("editedShotAttached"),
        model: "",
        handoffFrom: "",
        blocks: []
      })
    }
    nextHist.push({
      role: "user",
      text: question,
      model: "",
      handoffFrom: "",
      blocks: []
    })
    chatHistory = nextHist

    // Fast Turn 1 -> Specialist Turn 2+ automatic handoff
    if (autoDelegate && nextHist.length >= 2) {
      var targetCat = classifyFollowup(question, detectedCategory)
      var spec = bestSpecialistFor(targetCat)
      if (spec && spec.id !== model) {
        var prevModelLabel = ""
        for (var hi = nextHist.length - 1; hi >= 0; hi--) {
          if (nextHist[hi] && nextHist[hi].role === "assistant" && nextHist[hi].model) {
            prevModelLabel = String(nextHist[hi].model)
            break
          }
        }
        if (prevModelLabel === "") prevModelLabel = activeTurnModelLabel !== "" ? activeTurnModelLabel : (producerName + " " + modelLabel)
        provider = spec.provider
        model = spec.id
        var nextModelLabel = producerName + " " + modelLabel
        handoffFromLabel = prevModelLabel !== nextModelLabel ? prevModelLabel : ""
      } else {
        handoffFromLabel = ""
      }
    } else {
      handoffFromLabel = ""
    }

    var priorContext = buildPriorTranscript()
    if (priorContext === "" && note !== "") priorContext = note
    launch("user", question, priorContext, "")
    Qt.callLater(function() {
      if (middleScroll.contentHeight > middleScroll.height)
        middleScroll.contentY = Math.max(0, middleScroll.contentHeight - middleScroll.height)
    })
    if (minimizeOnSend) {
      minimizeToBackground()
    }
  }

  function cancelInflightEdit() {
    editGen += 1
    editing = false
    editChanged = false
    editUpdatedPath = ""
    if (editProc.running) editProc.running = false
  }

  function beginEdit() {
    if (!imagePath || (editing && editProc.running)) return
    cancelInflightCrop()
    if (editProc.running) editProc.running = false
    editGen += 1
    editProc.gen = editGen
    editChanged = false
    editUpdatedPath = ""
    editing = true
    editProc.command = [binPath(), "edit", imagePath]
    editProc.running = true
  }

  function onEditLine(line) {
    if (editProc.gen !== editGen) return
    var text = String(line || "").replace(/\r?\n$/, "")
    if (text.indexOf("OK\t") === 0) {
      var outPath = text.substring(3).replace(/^\s+|\s+$/g, "")
      if (outPath.length > 0) {
        editChanged = true
        editUpdatedPath = outPath
      }
    }
  }

  function finishEdit(manualDone) {
    var targetPath = editUpdatedPath !== "" ? editUpdatedPath : imagePath
    var wasChanged = editChanged
    if (manualDone) {
      cancelInflightEdit()
    } else {
      editing = false
      editChanged = false
      editUpdatedPath = ""
    }
    if (targetPath !== "") {
      if (wasChanged) {
        lastEditedWatchPath = targetPath
        lastEditedWatchMs = Date.now()
      }
      refreshShot(targetPath)
      if (wasChanged && windowOpen) {
        reanalyzeAfterEdit(targetPath)
      }
    }
    if (windowOpen) Qt.callLater(root.focusField)
  }

  function onAskLine(line) {
    if (askStop) return
    if (askProc.gen !== generation) return
    var text = String(line || "")
    if (text.indexOf("STEP\t") === 0) {
      streamStep = text.substring(5)
      return
    }
    if (text.indexOf("THINK\t") === 0) {
      try {
        var tchunk = JSON.parse(text.substring(6))
        if (typeof tchunk === "string" && tchunk.length > 0) liveThink += tchunk
      } catch (e) {}
      return
    }
    if (text.indexOf("DELTA\t") === 0) {
      try {
        var chunk = JSON.parse(text.substring(6))
        if (typeof chunk === "string" && chunk.length > 0) {
          streamRaw += chunk
          var liveParts = splitReason(streamRaw)
          if (liveParts.reason !== "") reasoning = liveParts.reason
          var liveBody = stripReadMetaLines(liveParts.body)
          if (liveBody !== "" && (inflight !== "read" || (!userTyped && (autosend || minimalMode || silentRun || backgroundRun)))) {
            answerFade = 1
            answer = liveBody
            Qt.callLater(root.scrollToBottom)
          }
        }
      } catch (e) {}
      return
    }
    if (text.indexOf("OK\t") === 0) {
      gotAnswerPath = true
      answerGen = generation
      answerMode = inflight
      answerFile.path = text.substring(3)
      answerFile.reload()
      return
    }
    if (text.indexOf("ERR\t") === 0) {
      var errMsg = text.substring(4)
      busy = false
      paused = false
      inflight = ""
      streamStep = ""
      reasoning = ""
      liveThink = ""
      answer = ""
      answerBlocks = []
      errorText = errMsg
      if (silentRun && !windowOpen) {
        stealthPopupAnswer = errMsg
        stealthPopupError = true
        stealthPopupOpen = true
        silentRun = false
      } else if (backgroundRun && !windowOpen) {
        sendErrorNotification(errMsg)
        backgroundRun = false
      }
    }
  }

  function parseReadSuggestions(rawText) {
    var lines = String(rawText || "").split("\n")
    var cleanLines = []
    var extracted = []
    var detectedCat = ""
    var re = /^(?:[-*•]|\d+[.)])?\s*\**(FORSLAG|SUGGESTION)\**:\**\s*/i
    var catRe = /^(?:[-*•]|\d+[.)])?\s*\**CATEGORY\**:\**\s*([a-zA-Z]+)/i
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i].replace(/^\s+|\s+$/g, "")
      var cm = l.match(catRe)
      if (cm) {
        detectedCat = String(cm[1] || "").toLowerCase()
      } else if (re.test(l)) {
        var q = l.replace(re, "").replace(/^\*+|\*+$/g, "").replace(/^\s+|\s+$/g, "")
        if (q.length > 0 && extracted.indexOf(q) < 0) extracted.push(q)
      } else {
        cleanLines.push(lines[i])
      }
    }
    if (extracted.length > 0 || answerMode === "read") {
      aiPrompts = extracted
      suggestionIdx = 0
    }
    if (detectedCat !== "") {
      detectedCategory = detectedCat
      updateSpecialistHint(detectedCat)
    }
    return cleanLines.join("\n").replace(/^\s+|\s+$/g, "")
  }

  function takeAnswer(text) {
    if (answerGen !== generation) return
    answerGen = -1
    streamStep = ""
    var parts = splitReason(text)
    if (parts.reason !== "") reasoning = parts.reason
    var bodyOnly = parts.body !== "" ? parts.body : (parts.reason === "" ? text : "")
    if (answerMode === "read") {
      var cleanedNote = parseReadSuggestions(bodyOnly)
      note = cleanedNote !== "" ? cleanedNote : bodyOnly
      busy = false
      inflight = ""
      answerMode = ""
      if (!userTyped && (autosend || minimalMode || silentRun || backgroundRun)) {
        answer = note
        if (windowOpen && answer !== "") {
          streamParseTimer.stop()
          answerBlocks = parseMarkdownBlocks(answer)
        }
      }
      if (minimalMode && note !== "") {
        copyRawText(note)
        // Smoothly expand compact window if initial answer is long or contains code
        if (note.length > 520 || note.indexOf("```") >= 0 || note.split("\n").length > 8) {
          compactChatMode = false
        }
      }
      saveCurrentSession()
      if (backgroundRun && !windowOpen && note !== "") {
        hasUnreadAnswer = true
        backgroundRun = false
        sendReadyNotification(note)
      }
      return
    }
    var rawFollowBody = bodyOnly !== "" ? bodyOnly : text
    var cleanedFollowBody = parseReadSuggestions(rawFollowBody)
    answerFade = 1
    busy = false
    errorText = ""
    inflight = ""
    answerMode = ""
    answer = cleanedFollowBody !== "" ? cleanedFollowBody : rawFollowBody
    if (windowOpen && answer !== "") {
      streamParseTimer.stop()
      answerBlocks = parseMarkdownBlocks(answer)
    }
    saveCurrentSession()
    Qt.callLater(root.scrollToBottom)
    if (backgroundRun && !windowOpen) {
      hasUnreadAnswer = true
      backgroundRun = false
      sendReadyNotification(answer)
      return
    }
  }

  function onAskExit() {
    if (askStop) {
      askStop = false
      if (pendingAsk) {
        var job = pendingAsk
        pendingAsk = null
        gotAnswerPath = false
        askProc.gen = job.gen
        inflight = job.mode
        busy = job.mode !== "read"
        askProc.command = job.cmd
        askProc.running = true
      } else {
        busy = false
        inflight = ""
        paused = false
        streamStep = ""
      }
      return
    }
    if (!gotAnswerPath) {
      if (silentRun && !windowOpen) {
        stealthPopupAnswer = t("noResponse")
        stealthPopupError = true
        stealthPopupOpen = true
        silentRun = false
        busy = false
        inflight = ""
      } else if (backgroundRun && !windowOpen) {
        errorText = t("noResponse")
        sendErrorNotification(errorText)
        backgroundRun = false
        busy = false
        inflight = ""
      } else if ((busy || inflight !== "") && errorText === "") {
        busy = false
        inflight = ""
        errorText = t("noResponse")
      }
    }
  }

  function compose(path) {
    var given = String(path || "")
    var forceWindow = false
    if (given.charAt(0) === "{") {
      try {
        var payload = JSON.parse(given)
        given = payload.path ? String(payload.path) : ""
        if (payload.forceOpen === true) forceWindow = true
      } catch (e) {}
    }
    if (given.length > 0 && given === lastComposedPath && (Date.now() - lastComposedMs) < 1500 && imagePath === given) {
      if (forceWindow) showWindow()
      return "ok"
    }
    if (imagePath !== "" && (answer !== "" || chatHistory.length > 0)) {
      saveCurrentSession()
    }
    generation += 1
    cancelInflightAsk()
    cancelInflightCrop()
    cancelInflightEdit()
    currentSessionId = String((new Date()).getTime())
    imagePath = given
    lastComposedPath = given
    lastComposedMs = Date.now()
    draft = ""
    answer = ""
    note = ""
    reasoning = ""
    streamStep = ""
    streamRaw = ""
    liveThink = ""
    errorText = ""
    lastPromptSent = ""
    editChanged = false
    editUpdatedPath = ""
    pendingEditedShot = false
    saveDrawerOpen = false
    saveTargetTurn = -2
    saveStatus = ""
    saveStatusMsg = ""
    savePathText = ""
    userTyped = false
    backgroundRun = false
    hasUnreadAnswer = false
    marks = []
    cropNorm = null
    imageZoom = 1.0
    customPreviewHeight = -1
    modelPickerOpen = false
    historyDrawerOpen = false
    screenshotsDrawerOpen = false
    promptsDrawerOpen = false
    chatHistory = []
    detectedCategory = ""
    hintModelIdx = -1
    hintCategory = ""
    hintDismissed = false
    handoffFromLabel = ""
    activeTurnModelLabel = producerName + " " + modelLabel
    aiPrompts = []
    suggestionIdx = 0
    revealedActionsTurn = -2
    saveTargetText = ""
    stealthPopupOpen = false
    silentRun = false
    pendingNewShot = false
    pendingSendAfterCrop = false
    pendingAutoReadAfterCrop = false
    selectedTurns = []
    copiedTurnIdx = -1
    copiedChatFeedback = false

    if (autosend && !forceWindow && given.length > 0) {
      compactChatMode = true
      previewOpen = false
      showWindow()
      startInitialAnalyze("")
    } else {
      compactChatMode = false
      if (given.length > 0) previewOpen = true
      showWindow()
      if (imagePath.length > 0 && autosend) {
        startInitialAnalyze("")
      }
    }
    return "ok"
  }

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = {} }
    if (payload.path) {
      payload.forceOpen = true
      compose(JSON.stringify(payload))
    } else {
      showWindow()
    }
  }

  function close() {
    if (editing) {
      finishEdit(true)
      return
    }
    closeWindow()
  }

  function ask(arg) {
    var payload = {}
    try { payload = JSON.parse(arg || "{}") } catch (e) { return "bad-json" }
    if (!payload.path) return "no-path"
    compose(String(payload.path))
    return "ok"
  }

  function offer(arg) {
    var payload = {}
    try { payload = JSON.parse(arg || "{}") } catch (e) { return "bad-json" }
    if (payload.path) compose(String(payload.path))
    else showWindow()
    return "ok"
  }

  function ping() { return "ok" }

  function status() {
    return JSON.stringify({
      phase: windowOpen ? (answer !== "" ? "chat" : "compose") : (backgroundRun ? "background" : "idle"),
      provider: provider,
      model: model,
      autosend: autosend,
      minimizeOnSend: minimizeOnSend,
      minimalMode: minimalMode,
      showReason: showReason,
      lang: lang,
      activeLang: activeLang,
      watch: watch,
      typed: userTyped,
      stage: stage,
      backgroundRun: backgroundRun,
      hasUnreadAnswer: hasUnreadAnswer,
      image: imagePath,
      open: windowOpen
    })
  }

  Component.onCompleted: {
    Quickshell.execDetached([binPath(), "hypr-close-guard"])
    startWatch()
    loadAgents()
    loadProviders()
    loadScreenshotsDir()
  }

  function startWatch() {
    if (watchProc.running) return
    watchProc.command = [binPath(), "watch"]
    watchProc.running = true
  }

  FileView {
    id: themeColorsFile
    path: Commons.Color.currentThemePath + "/colors.toml"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.applyThemeColors(text())
  }

  Connections {
    target: Commons.Color
    function onAccentChanged() {
      themeColorsFile.reload()
      if (root.answer !== "") root.answerBlocks = root.parseMarkdownBlocks(root.answer)
    }
    function onBackgroundChanged() {
      themeColorsFile.reload()
      if (root.answer !== "") root.answerBlocks = root.parseMarkdownBlocks(root.answer)
    }
  }

  FileView {
    id: configFile
    path: Quickshell.env("HOME") + "/.config/omarchy/aeye.json"
    watchChanges: true
    onFileChanged: {
      if (root.suppressConfigReload || configProc.running || configProc.queue.length > 0) return
      reload()
    }
    onLoaded: {
      if (root.suppressConfigReload || configProc.running || configProc.queue.length > 0) return
      root.applyConfig(text())
    }
  }

  Timer {
    id: configReloadCooldown
    interval: 500
    repeat: false
    onTriggered: root.suppressConfigReload = false
  }

  FileView {
    id: answerFile
    onLoaded: root.takeAnswer(text())
  }

  Process {
    id: configProc
    property var queue: []
    property bool reloadProvidersAfter: false
    onExited: {
      if (queue.length === 0) {
        configReloadCooldown.restart()
        if (reloadProvidersAfter) {
          reloadProvidersAfter = false
          root.loadProviders()
        }
        return
      }
      var next = queue[0]
      queue = queue.slice(1)
      command = next
      running = true
    }
  }

  Process {
    id: watchProc
    property int fails: 0
    stdout: SplitParser { onRead: function(line) { root.noteShot(line) } }
    onExited: if (fails < 5) { fails += 1; restartTimer.restart() }
  }

  Process {
    id: askProc
    property int gen: 0
    stdout: SplitParser { onRead: function(line) { root.onAskLine(line) } }
    onExited: root.onAskExit()
  }

  Timer {
    id: restartTimer
    interval: 2000
    onTriggered: root.startWatch()
  }

  Timer {
    id: copyResetTimer
    interval: 1800
    onTriggered: {
      root.copiedFeedback = false
      root.copiedBlockIdx = -1
      root.copiedTurnIdx = -1
      root.copiedChatFeedback = false
    }
  }

  Timer {
    id: tooltipDelay
    interval: 260
    onTriggered: root.positionTooltip()
  }

  // Brief Exclusive focus prime on open, then settle on OnDemand so clicking
  // outside mainCard interacts seamlessly with Hyprland & other applications.
  Timer {
    id: focusPrimeTimer
    interval: 80
    onTriggered: root.focusPrimed = true
  }

  Timer {
    id: remapTimer
    interval: 40
    onTriggered: {
      root.remapping = false
      if (root.windowOpen) {
        root.focusPrimed = false
        focusPrimeTimer.restart()
        Qt.callLater(root.focusField)
      }
    }
  }

  Process {
    id: agentProc
    stdout: StdioCollector { onStreamFinished: root.applyAgents(text) }
  }

  Process {
    id: providersProc
    stdout: StdioCollector { onStreamFinished: root.applyProviders(text) }
  }

  Process {
    id: modelsProc
    stdout: StdioCollector { onStreamFinished: root.applyAvailableModels(text) }
    onExited: root.loadingModels = false
  }

  Process {
    id: keySetProc
    onExited: {
      root.loadProviders()
      root.loadAvailableModels(true)
    }
  }

  Process { id: controlProc }
  Process { id: termProc }
  Process {
    id: editProc
    property int gen: 0
    stdout: SplitParser { onRead: function(line) { root.onEditLine(line) } }
    onExited: if (editProc.gen === root.editGen && (root.editing || root.editChanged)) root.finishEdit(false)
  }
  Process { id: copyProc }
  Process { id: notifyProc }
  Process { id: captureProc }
  Process {
    id: inChatCaptureProc
    stdout: SplitParser { onRead: function(line) { root.onInChatCaptureLine(line) } }
    onExited: {
      if (root.capturingInChat) {
        root.capturingInChat = false
        root.showWindow()
      }
    }
  }

  Timer {
    id: saveResetTimer
    interval: 3200
    onTriggered: {
      if (root.saveStatus === "ok") {
        root.saveDrawerOpen = false
        root.saveTargetTurn = -2
        root.saveTargetText = ""
        root.saveStatus = ""
      }
    }
  }

  Process {
    id: exportProc
    property int targetTurn: -2
    property int targetGeneration: -1
    stdout: SplitParser { onRead: function(line) { root.onExportLine(line) } }
  }

  Process {
    id: cropProc
    stdout: SplitParser { onRead: function(line) { root.onCropLine(line) } }
    onExited: function(exitCode) {
      if (root.cropCancelled) {
        root.cropCancelled = false
        root.pendingSendAfterCrop = false
        root.pendingAutoReadAfterCrop = false
        return
      }
      if (root.cropSucceeded) {
        var doSend = root.pendingSendAfterCrop
        var doRead = root.pendingAutoReadAfterCrop
        root.pendingSendAfterCrop = false
        root.pendingAutoReadAfterCrop = false
        var croppedPath = root.imagePath
        var cropGeneration = root.generation
        if (doSend || doRead) Qt.callLater(function() {
          if (!root.windowOpen || root.generation !== cropGeneration || root.imagePath !== croppedPath) return
          if (doSend) root.sendDraft()
          else root.startInitialAnalyze("")
        })
      } else {
        root.pendingSendAfterCrop = false
        root.pendingAutoReadAfterCrop = false
        if (root.errorText === "") root.errorText = "Crop failed"
      }
    }
  }

  Process {
    id: contextToolProc
    stdout: SplitParser { onRead: function(line) { root.onContextToolLine(line) } }
  }

  Process {
    id: screenshotsProc
    stdout: StdioCollector { onStreamFinished: root.applyRecentScreenshots(text) }
    onExited: root.loadingScreenshots = false
  }

  Process {
    id: screenshotsDirProc
    stdout: StdioCollector { onStreamFinished: root.applyScreenshotsDir(text) }
  }

  // Live reactive sync to shared Service.qml for BarWidget.qml
  Binding { target: root.service; property: "stage"; value: root.stage; when: root.service !== null }
  Binding { target: root.service; property: "paused"; value: root.paused; when: root.service !== null }
  Binding { target: root.service; property: "windowOpen"; value: root.windowOpen; when: root.service !== null }
  Binding { target: root.service; property: "backgroundRun"; value: root.backgroundRun; when: root.service !== null }
  Binding { target: root.service; property: "hasUnreadAnswer"; value: root.hasUnreadAnswer; when: root.service !== null }
  Binding { target: root.service; property: "hasAnswer"; value: root.answer !== ""; when: root.service !== null }
  Binding { target: root.service; property: "hasImage"; value: root.imagePath !== ""; when: root.service !== null }
  Binding { target: root.service; property: "producerName"; value: root.producerName; when: root.service !== null }
  Binding { target: root.service; property: "modelLabel"; value: root.modelLabel; when: root.service !== null }
  Binding { target: root.service; property: "visionWhy"; value: root.visionWhy; when: root.service !== null }
  Binding { target: root.service; property: "provider"; value: root.provider; when: root.service !== null }
  Binding { target: root.service; property: "model"; value: root.model; when: root.service !== null }
  Binding { target: root.service; property: "autosend"; value: root.autosend; when: root.service !== null }
  Binding { target: root.service; property: "minimizeOnSend"; value: root.minimizeOnSend; when: root.service !== null }
  Binding { target: root.service; property: "minimalMode"; value: root.minimalMode; when: root.service !== null }
  Binding { target: root.service; property: "showReason"; value: root.showReason; when: root.service !== null }
  Binding { target: root.service; property: "systemDebug"; value: root.systemDebug; when: root.service !== null }
  Binding { target: root.service; property: "agentMemory"; value: root.agentMemory; when: root.service !== null }
  Binding { target: root.service; property: "autoDelegate"; value: root.autoDelegate; when: root.service !== null }
  Binding { target: root.service; property: "lastSaveDir"; value: root.lastSaveDir; when: root.service !== null }
  Binding { target: root.service; property: "lang"; value: root.lang; when: root.service !== null }
  Binding { target: root.service; property: "activeLang"; value: root.activeLang; when: root.service !== null }
  Binding { target: root.service; property: "localeDisplayLabel"; value: root.localeDisplayLabel; when: root.service !== null }
  Binding { target: root.service; property: "hudPlacement"; value: root.hudPlacement; when: root.service !== null }
  Binding { target: root.service; property: "customPrompts"; value: root.customPrompts; when: root.service !== null }
  Binding { target: root.service; property: "stickyPrompt"; value: root.stickyPrompt; when: root.service !== null }
  Binding { target: root.service; property: "hiddenProviders"; value: root.hiddenProviders; when: root.service !== null }
  Binding { target: root.service; property: "customModels"; value: root.customModels; when: root.service !== null }
  Binding { target: root.service; property: "providerStatuses"; value: root.providerStatuses; when: root.service !== null }
  Binding { target: root.service; property: "availableModels"; value: root.availableModels; when: root.service !== null }
  Binding { target: root.service; property: "loadingModels"; value: root.loadingModels; when: root.service !== null }
  Binding { target: root.service; property: "customContext"; value: root.customContext; when: root.service !== null }
  Binding { target: root.service; property: "contextFile"; value: root.contextFile; when: root.service !== null }
  Binding { target: root.service; property: "providerAuthMode"; value: root.providerAuthMode; when: root.service !== null }
  Binding { target: root.service; property: "modelAuthMode"; value: root.modelAuthMode; when: root.service !== null }
  Binding { target: root.service; property: "colAnalysing"; value: root.colAnalysing; when: root.service !== null }
  Binding { target: root.service; property: "colSuccess"; value: root.colSuccess; when: root.service !== null }

  Connections {
    target: root.service
    function onOpenHudRequested() { root.showWindow() }
    function onCaptureRequested() { root.runCapture() }
    function onPauseToggleRequested() { root.togglePause() }
    function onStopAskRequested() { root.stopAsk() }
    function onPickModelRequested(index) { root.pickModelAt(index) }
    function onAddCustomModelRequested(vendorKey, modelId, label) { root.addCustomModel(vendorKey, modelId, label) }
    function onRemoveCustomModelRequested(modelId) { root.removeCustomModel(modelId) }
    function onSetAutosendRequested(on) { root.pickAutosend(on) }
    function onSetMinimizeOnSendRequested(on) { root.pickMinimizeOnSend(on) }
    function onSetMinimalModeRequested(on) { root.pickMinimalMode(on) }
    function onSetShowReasonRequested(on) { root.pickShowReason(on) }
    function onSetSystemDebugRequested(on) { root.pickSystemDebug(on) }
    function onSetAgentMemoryRequested(on) { root.pickAgentMemory(on) }
    function onSetAutoDelegateRequested(on) { root.pickAutoDelegate(on) }
    function onCycleLocaleRequested(dir) { root.cycleLocale(dir) }
    function onSetHudPlacementRequested(placement) { root.pickHudPlacement(placement) }
    function onAddCustomPromptRequested(phrase) { root.addCustomPromptText(phrase) }
    function onRemoveCustomPromptRequested(phrase) { root.removeCustomPrompt(phrase) }
    function onSetStickyPromptRequested(phrase) { root.setStickyPrompt(phrase) }
    function onSetProviderHiddenRequested(vendor, hidden) { root.setProviderHidden(vendor, hidden) }
    function onSetCustomContextRequested(text) { root.setCustomContext(text) }
    function onSetContextFileRequested(path) { root.setContextFile(path) }
    function onEditContextFileRequested(path) { root.editContextFile(path) }
    function onPickContextFileRequested() { root.pickContextFile() }
    function onRefreshProvidersRequested() { root.loadProviders() }
    function onRefreshAvailableModelsRequested(force) { root.loadAvailableModels(force) }
    function onSetApiKeyRequested(vendor, apiKey) { root.setApiKey(vendor, apiKey) }
    function onSetProviderAuthModeRequested(vendor, mode) { root.setProviderAuthMode(vendor, mode) }
    function onSetModelAuthModeRequested(modelId, mode) { root.setModelAuthMode(modelId, mode) }
  }

  component PlainText: Text {
    textFormat: Text.PlainText
  }

  component NavButton: Rectangle {
    id: navBtn
    property string icon: ""
    property string label: ""
    property string tip: ""
    property bool accent: false
    property bool active: false
    property bool danger: false
    property bool prominent: false
    property color customColor: Commons.Color.accent
    signal pressed()

    readonly property bool iconOnly: label === "" && icon !== ""
    width: iconOnly ? root.sp(21) : (btnRow.implicitWidth + (prominent ? root.sp(12) : root.sp(8)))
    height: prominent ? root.sp(22) : root.sp(21)
    radius: root.sp(5)
    color: {
      if (danger && btnMouse.containsMouse) return Util.alpha(Commons.Color.urgent, 0.18)
      if (accent) return btnMouse.containsMouse ? Util.alpha(customColor, 0.26) : Util.alpha(customColor, prominent ? 0.16 : 0.14)
      if (active) return Util.alpha(customColor, prominent ? 0.18 : 0.13)
      if (prominent) return btnMouse.containsMouse ? Util.alpha(root.fg, 0.14) : Util.alpha(root.fg, 0.075)
      return btnMouse.containsMouse ? root.surfaceHover : "transparent"
    }
    border.width: (accent || active || prominent || btnMouse.containsMouse) ? 1 : 0
    border.color: {
      if (danger && btnMouse.containsMouse) return Commons.Color.urgent
      if (accent || active) return Util.alpha(customColor, prominent ? 0.62 : 0.55)
      if (prominent) return btnMouse.containsMouse ? Util.alpha(root.fg, 0.42) : Util.alpha(root.fg, 0.24)
      return Util.alpha(root.fg, 0.16)
    }

    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }

    Row {
      id: btnRow
      anchors.centerIn: parent
      spacing: root.sp(3)
      PlainText {
        visible: navBtn.icon !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: navBtn.icon
        color: navBtn.danger && btnMouse.containsMouse ? Commons.Color.urgent : (navBtn.accent || navBtn.active ? navBtn.customColor : (navBtn.prominent ? root.fg : root.dim))
        font.family: root.face
        font.pixelSize: navBtn.iconOnly ? root.fs(Style.font.body) : root.fs(Style.font.caption)
      }
      PlainText {
        visible: navBtn.label !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: navBtn.label
        color: navBtn.danger && btnMouse.containsMouse ? Commons.Color.urgent : (navBtn.active ? navBtn.customColor : root.fg)
        font.family: root.face
        font.pixelSize: root.fs(Style.font.caption)
        font.bold: navBtn.accent || navBtn.active || navBtn.prominent
      }
    }

    onTipChanged: if (btnMouse.containsMouse && tip !== "") root.setHover(navBtn, true, tip)

    MouseArea {
      id: btnMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: root.setHover(navBtn, containsMouse, navBtn.tip)
      onClicked: {
        root.tooltipShown = false
        navBtn.pressed()
      }
    }
  }

  PanelWindow {
    id: win
    visible: root.windowOpen && !root.remapping
    anchors.top: true
    anchors.bottom: true
    anchors.left: !root.effectiveDocked || root.hudPlacement === "dock-left"
    anchors.right: !root.effectiveDocked || root.hudPlacement === "dock-right"
    implicitWidth: root.effectiveDocked ? Math.max(Style.space(380), Math.min(Style.space(480), Math.round((Screen.width > 0 ? Screen.width : 1920) * 0.26))) : 0
    color: "transparent"
    // In dock-left/dock-right mode (when not fullscreen), ExclusionMode.Normal + explicit exclusiveZone
    // reserves exact space inside Hyprland's tiling layout so windows tile cleanly alongside Aeye.
    exclusionMode: root.windowOpen && root.effectiveDocked ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: root.windowOpen && root.effectiveDocked ? win.implicitWidth : 0
    WlrLayershell.namespace: "aeye"
    WlrLayershell.layer: WlrLayer.Top
    // Brief Exclusive prime on open for instant typing, then OnDemand so clicks
    // outside mainCard go straight to other apps on screen without closing HUD.
    WlrLayershell.keyboardFocus: root.windowOpen && !root.editing
      ? (root.focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
      : WlrKeyboardFocus.None

    Region {
      id: cardInputMask
      item: root.windowOpen ? mainCard : null
    }
    mask: (root.effectiveDocked && !root.editing) || root.dragging || (root.fullscreen && !root.editing) ? null : cardInputMask

    FocusScope {
      id: winRoot
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.handleEscape()
      Keys.onPressed: function(event) {
        if ((event.modifiers & Qt.MetaModifier) && (event.key === Qt.Key_Q || event.key === Qt.Key_W)) {
          root.close()
          event.accepted = true
        }
      }

      Rectangle {
        id: mainCard
        readonly property int headerNeededWidth: (
          (dragGrip.visible ? dragGrip.implicitWidth + root.sp(5) : 0)
          + modelPill.naturalWidth
          + (root.handoffFromLabel !== "" && !root.effectiveDocked ? Math.min(handoffBadge.naturalWidth, root.sp(200)) + root.sp(5) : 0)
          + (sysDebugPill.visible ? sysDebugPill.naturalWidth + root.sp(5) : 0)
          + rightHeaderRow.implicitWidth + root.sp(20) + root.pad * 2
        )
        readonly property real padEdge: root.sp(10)
        readonly property real floatingContentHeight: topSection.implicitHeight + (!root.editing ? root.sp(8) + middleCol.implicitHeight + root.sp(8) + bottomSection.implicitHeight : 0) + root.pad * 2
        width: {
          var maxW = Math.max(root.sp(320), winRoot.width - root.sp(24))
          if (root.editing) return Math.min(maxW, root.sp(420))
          if (root.fullscreen) return Math.max(root.sp(480), winRoot.width - root.sp(20))
          if (root.effectiveDocked) return Math.max(root.sp(340), winRoot.width - root.sp(10))
          if (root.compactChatMode) return Math.min(maxW, Math.max(Math.min(root.sp(560), Math.round(winRoot.width * 0.40)), headerNeededWidth))
          if (root.hudPlacement === "corner") return Math.min(maxW, Math.max(Math.min(root.sp(640), Math.round(winRoot.width * 0.44)), headerNeededWidth))
          var autoW = Math.max(root.sp(600), Math.min(root.sp(780), Math.round(winRoot.width * 0.48)))
          return Math.min(maxW, Math.max(autoW, headerNeededWidth))
        }
        height: {
          if (root.editing) return Math.min(winRoot.height - root.sp(56), floatingContentHeight)
          if (root.fullscreen) return Math.max(root.sp(340), winRoot.height - root.sp(48))
          if (root.effectiveDocked) return Math.max(root.sp(220), winRoot.height - root.sp(10))
          return Math.min(winRoot.height - root.sp(56), floatingContentHeight)
        }
        x: {
          if (root.editing) return Math.max(root.sp(8), (winRoot.width - width) / 2)
          if (root.fullscreen) return root.sp(10)
          if (root.effectiveDocked) return root.sp(5)
          if (root.hasCustomPos) return Math.max(root.sp(8), Math.min(winRoot.width - width - root.sp(8), root.customX))
          if (root.hudPlacement === "corner" || root.compactChatMode) return Math.max(root.sp(8), winRoot.width - width - padEdge)
          return Math.max(root.sp(8), (winRoot.width - width) / 2)
        }
        y: {
          if (root.editing) return Math.max(root.sp(40), winRoot.height - height - padEdge)
          if (root.fullscreen) return root.sp(40)
          if (root.effectiveDocked) return root.sp(5)
          if (root.hasCustomPos) return Math.max(root.sp(40), Math.min(winRoot.height - height - root.sp(8), root.customY))
          if (root.hudPlacement === "top") return root.sp(44)
          return Math.max(root.sp(40), winRoot.height - height - padEdge)
        }
        radius: root.radius
        color: Util.alpha(root.bg, 0.94)
        border.width: 1
        border.color: root.stage === "analysing" ? Util.alpha(Commons.Color.accent, 0.42) : Util.alpha(root.line, 0.65)
        clip: true

        Behavior on width { enabled: !root.dragging && !root.effectiveDocked; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        Behavior on height { enabled: !root.dragging && !root.effectiveDocked; NumberAnimation { duration: Style.duration(170); easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: Style.duration(200) } }

        // TOP SECTION (Minimal logo-free header bar + inline pickers/drawers)
        Column {
          id: topSection
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.leftMargin: root.pad
          anchors.rightMargin: root.pad
          anchors.topMargin: root.pad
          spacing: root.sp(7)

          // 1. HEADER BAR (Always single-line: Active Model on left, Folder/Image/Edit & Window Controls on right)
          Item {
            id: headerBar
            visible: !root.editing
            width: parent.width
            height: root.sp(24)

            // Drag handle across header empty space when floating
            MouseArea {
              id: dragArea
              anchors.fill: parent
              enabled: !root.effectiveDocked && !root.fullscreen
              hoverEnabled: true
              cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
              property real pressWinX: 0
              property real pressWinY: 0
              property real startCardX: 0
              property real startCardY: 0
              onContainsMouseChanged: if (!root.dragging) root.setHover(headerBar, containsMouse, root.t("tipDragHud"))
              onPressed: function(mouse) {
                root.clearHover()
                var pt = dragArea.mapToItem(winRoot, mouse.x, mouse.y)
                pressWinX = pt.x
                pressWinY = pt.y
                startCardX = mainCard.x
                startCardY = mainCard.y
                root.customX = startCardX
                root.customY = startCardY
                root.hasCustomPos = true
                root.dragging = true
              }
              onPositionChanged: function(mouse) {
                if (!root.dragging) return
                var pt = dragArea.mapToItem(winRoot, mouse.x, mouse.y)
                root.customX = startCardX + (pt.x - pressWinX)
                root.customY = startCardY + (pt.y - pressWinY)
              }
              onReleased: root.dragging = false
              onCanceled: root.dragging = false
              onDoubleClicked: {
                root.dragging = false
                root.hasCustomPos = false
              }
            }

            Row {
              id: leftHeaderRow
              anchors.left: parent.left
              anchors.right: rightHeaderRow.left
              anchors.rightMargin: root.sp(6)
              anchors.verticalCenter: parent.verticalCenter
              spacing: root.sp(5)
              clip: true

              EyeMark {
                id: dragGrip
                anchors.verticalCenter: parent.verticalCenter
                width: root.sp(17)
                height: root.sp(17)
                implicitWidth: width
                implicitHeight: height
                color: dragArea.containsMouse ? Commons.Color.accent : root.fg
                accentColor: Commons.Color.accent
                readyColor: root.colSuccess
                active: true
                ready: root.hasUnreadAnswer
                scanning: root.stage === "analysing" && !root.paused && root.windowOpen
              }

              // Sleek Model Selector Button (lightweight pill)
              Rectangle {
                id: modelPill
                readonly property real naturalWidth: modelPillText.implicitWidth + (modelPulseDot.visible ? modelPulseDot.width + root.sp(4) : 0) + root.sp(10)
                readonly property real maxWidth: Math.max(root.sp(76), leftHeaderRow.width - (dragGrip.visible ? dragGrip.implicitWidth + leftHeaderRow.spacing : 0) - (sysDebugPill.visible ? sysDebugPill.width + leftHeaderRow.spacing : 0))
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(naturalWidth, maxWidth)
                height: root.sp(21)
                radius: root.sp(5)
                color: modelBadgeMouse.containsMouse || root.modelPickerOpen ? root.surfaceHover : Util.alpha(root.fg, 0.025)
                border.width: modelBadgeMouse.containsMouse || root.modelPickerOpen ? 1 : 0
                border.color: Commons.Color.accent
                clip: true

                Row {
                  id: modelBadgeRow
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: root.sp(5)
                  anchors.rightMargin: root.sp(5)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: root.sp(4)

                  Rectangle {
                    id: modelPulseDot
                    visible: root.stage === "analysing"
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.sp(5)
                    height: root.sp(5)
                    radius: width / 2
                    color: Commons.Color.accent
                    SequentialAnimation on opacity {
                      running: root.stage === "analysing" && !root.paused && Style.duration(100) > 0
                      loops: Animation.Infinite
                      NumberAnimation { from: 1.0; to: 0.35; duration: Style.duration(650); easing.type: Easing.InOutSine }
                      NumberAnimation { from: 0.35; to: 1.0; duration: Style.duration(650); easing.type: Easing.InOutSine }
                    }
                  }

                  PlainText {
                    id: modelPillText
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, modelBadgeRow.width - (modelPulseDot.visible ? modelPulseDot.width + modelBadgeRow.spacing : 0))
                    text: root.producerName + " · " + root.modelLabel + " ▾"
                    color: root.fg
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    font.bold: true
                    elide: Text.ElideRight
                  }
                }

                MouseArea {
                  id: modelBadgeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  onContainsMouseChanged: root.setHover(modelPill, containsMouse, root.t("tipModelPill"))
                  onClicked: function(mouse) {
                    root.tooltipShown = false
                    if (mouse.button === Qt.RightButton) root.cycleActiveModel()
                    else {
                      root.modelPickerOpen = !root.modelPickerOpen
                      if (root.modelPickerOpen) {
                        root.historyDrawerOpen = false
                        root.screenshotsDrawerOpen = false
                        root.promptsDrawerOpen = false
                      }
                    }
                  }
                }
              }

              // Subtle Handoff Badge when Turn 2 automatically delegated to a specialist AI (shown in header when floating/fullscreen and space permits)
              Rectangle {
                id: handoffBadge
                readonly property real naturalWidth: handoffLbl.implicitWidth + root.sp(8)
                readonly property real usedWidth: (dragGrip.visible ? dragGrip.implicitWidth + leftHeaderRow.spacing : 0)
                  + modelPill.width + leftHeaderRow.spacing
                  + (sysDebugPill.visible ? sysDebugPill.width + leftHeaderRow.spacing : 0)
                readonly property real availWidth: Math.max(0, leftHeaderRow.width - usedWidth)
                visible: root.handoffFromLabel !== "" && !root.effectiveDocked && availWidth >= root.sp(48)
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? Math.min(naturalWidth, availWidth) : 0
                height: root.sp(21)
                radius: root.sp(5)
                color: Util.alpha(Commons.Color.accent, 0.10)
                border.width: 1
                border.color: Util.alpha(Commons.Color.accent, 0.35)
                clip: true

                PlainText {
                  id: handoffLbl
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: root.sp(4)
                  anchors.rightMargin: root.sp(4)
                  text: root.t("handoffFrom") + " " + root.handoffFromLabel
                  color: Commons.Color.accent
                  font.family: root.face
                  font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  font.bold: true
                  elide: Text.ElideRight
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.NoButton
                  onContainsMouseChanged: root.setHover(handoffBadge, containsMouse, handoffLbl.text)
                }
              }

              // Opt-in System Debug indicator pill (visible only when System Debug is enabled)
              Rectangle {
                id: sysDebugPill
                readonly property real naturalWidth: sysDebugLbl.implicitWidth + root.sp(8)
                visible: root.systemDebug
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? naturalWidth : 0
                height: root.sp(21)
                radius: root.sp(5)
                color: sysDebugMouse.containsMouse ? Util.alpha(Commons.Color.urgent, 0.22) : Util.alpha(Commons.Color.urgent, 0.12)
                border.width: 1
                border.color: Util.alpha(Commons.Color.urgent, 0.55)

                Row {
                  id: sysDebugRow
                  anchors.centerIn: parent
                  spacing: root.sp(3)

                  PlainText {
                    id: sysDebugLbl
                    text: "SYSDEBUG"
                    color: Commons.Color.urgent
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    font.bold: true
                  }
                }

                MouseArea {
                  id: sysDebugMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(sysDebugPill, containsMouse, root.t("tipSysDebugHud"))
                  onClicked: {
                    root.clearHover()
                    root.pickSystemDebug(false)
                  }
                }
              }
            }

            Row {
              id: rightHeaderRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: root.sp(3)

              // Folder icon for previous Aeye screenshots (left-click: gallery drawer, right-click: open ~/Pictures/Aeye)
              Rectangle {
                id: shotsFolderBtn
                width: root.sp(22)
                height: root.sp(21)
                anchors.verticalCenter: parent.verticalCenter
                radius: root.sp(5)
                color: root.screenshotsDrawerOpen
                  ? Util.alpha(Commons.Color.accent, 0.15)
                  : (shotsFolderMouse.containsMouse ? root.surfaceHover : "transparent")
                border.width: (root.screenshotsDrawerOpen || shotsFolderMouse.containsMouse) ? 1 : 0
                border.color: root.screenshotsDrawerOpen ? Util.alpha(Commons.Color.accent, 0.6) : Util.alpha(root.fg, 0.16)
                Behavior on color { ColorAnimation { duration: Style.duration(120) } }

                Canvas {
                  id: folderIconCanvas
                  anchors.centerIn: parent
                  width: root.sp(13)
                  height: root.sp(11)
                  property color strokeColor: root.screenshotsDrawerOpen || shotsFolderMouse.containsMouse ? Commons.Color.accent : root.dim
                  onStrokeColorChanged: requestPaint()
                  onWidthChanged: requestPaint()
                  onHeightChanged: requestPaint()
                  onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = strokeColor
                    ctx.lineWidth = Math.max(1.2, width * 0.1)
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    var p = 1.0
                    var w = width - p * 2
                    var h = height - p * 2
                    ctx.beginPath()
                    ctx.moveTo(p, p + h * 0.22)
                    ctx.lineTo(p, p + h * 0.10)
                    ctx.lineTo(p + w * 0.38, p + h * 0.10)
                    ctx.lineTo(p + w * 0.50, p + h * 0.26)
                    ctx.lineTo(p + w, p + h * 0.26)
                    ctx.lineTo(p + w, p + h)
                    ctx.lineTo(p, p + h)
                    ctx.closePath()
                    ctx.stroke()
                  }
                }

                MouseArea {
                  id: shotsFolderMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(shotsFolderBtn, containsMouse, root.t("tipShotsFolder"))
                  onClicked: function(mouse) {
                    root.tooltipShown = false
                    if (mouse.button === Qt.RightButton) {
                      root.openScreenshotsDir()
                      return
                    }
                    root.screenshotsDrawerOpen = !root.screenshotsDrawerOpen
                    if (root.screenshotsDrawerOpen) {
                      root.modelPickerOpen = false
                      root.historyDrawerOpen = false
                      root.promptsDrawerOpen = false
                      root.loadRecentScreenshots()
                    }
                  }
                }
              }

              NavButton {
                icon: "◫"
                label: root.previewOpen ? root.t("hideImgShort") : root.t("image")
                tip: root.t("tipImage")
                prominent: true
                active: root.previewOpen
                onPressed: {
                  root.previewOpen = !root.previewOpen
                  if (root.previewOpen) root.compactChatMode = false
                }
              }

              NavButton {
                icon: "✎"
                label: "Edit"
                tip: root.t("tipOmasnap")
                prominent: true
                accent: true
                customColor: Commons.Color.accent
                onPressed: root.beginEdit()
              }

              // Clean 1px visual divider between actions and window chrome
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: root.sp(13)
                color: root.line
                opacity: 0.55
              }

              NavButton {
                icon: "—"
                label: ""
                tip: root.t("tipMinimize")
                onPressed: root.minimizeToBackground()
              }

              NavButton {
                readonly property string nextMode: root.nextHudPlacement()
                icon: root.placementIcon(nextMode)
                label: ""
                tip: root.placementLabel(root.hudPlacement) + " → " + root.t("moveHudTo") + " " + root.placementLabel(nextMode)
                active: root.isDocked && !root.fullscreen
                onPressed: {
                  root.fullscreen = false
                  root.cycleHudPlacement()
                }
              }

              NavButton {
                icon: root.fullscreen ? "❐" : "□"
                label: ""
                tip: root.t("tipFullscreen")
                active: root.fullscreen
                onPressed: root.toggleFullscreen()
              }

              NavButton {
                icon: "✕"
                label: ""
                tip: root.t("tipClose")
                danger: true
                onPressed: root.closeWindow()
              }
            }
          }

          // 1b. INLINE SMART MODEL & AGENT PICKER DRAWER (with provider remove/restore)
          Rectangle {
            id: modelPickerDrawer
            visible: !root.editing && root.modelPickerOpen
            width: parent.width
            height: visible ? (pickerCol.implicitHeight + root.sp(12)) : 0
            radius: root.sp(8)
            color: root.surface
            border.width: 1
            border.color: Util.alpha(root.line, 0.65)
            clip: true

            Column {
              id: pickerCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: root.sp(6)
              spacing: root.sp(6)

              // Header: Title + Dynamic Vendor Filter Tabs (hover/right-click to remove) + Add Model button
              Item {
                width: parent.width
                height: Math.max(pickerTitleRow.implicitHeight, addModelToggleBtn.height)

                Flow {
                  id: pickerTitleRow
                  anchors.left: parent.left
                  anchors.right: addModelToggleBtn.left
                  anchors.rightMargin: root.sp(6)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: root.sp(4)

                  PlainText {
                    height: root.sp(18)
                    verticalAlignment: Text.AlignVCenter
                    text: "✦ " + (root.activeLang === "no" ? "Modeller" : "Models")
                    color: root.fg
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    font.bold: true
                  }

                  Repeater {
                    model: root.visibleProviderTabs
                    delegate: Rectangle {
                      required property var modelData
                      readonly property bool active: root.modelPickerVendorFilter === modelData.id
                      readonly property bool removable: modelData.id !== "all"
                      width: tabInnerRow.implicitWidth + root.sp(10)
                      height: root.sp(18)
                      radius: root.sp(4)
                      color: active ? Util.alpha(Commons.Color.accent, 0.20) : (tabMouse.containsMouse || tabRmMouse.containsMouse ? root.surfaceHover : "transparent")
                      border.width: active || tabMouse.containsMouse || tabRmMouse.containsMouse ? 1 : 0
                      border.color: active ? Commons.Color.accent : Util.alpha(root.fg, 0.16)

                      Row {
                        id: tabInnerRow
                        anchors.centerIn: parent
                        spacing: root.sp(4)

                        PlainText {
                          anchors.verticalCenter: parent.verticalCenter
                          text: modelData.label
                          color: active ? Commons.Color.accent : root.dim
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          font.bold: active
                        }

                        PlainText {
                          id: tabRmLbl
                          visible: removable
                          anchors.verticalCenter: parent.verticalCenter
                          text: "×"
                          color: tabRmMouse.containsMouse ? Commons.Color.urgent : root.dim
                          opacity: (active || tabMouse.containsMouse || tabRmMouse.containsMouse) ? 1.0 : 0.48
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          font.bold: true
                        }
                      }

                      MouseArea {
                        id: tabMouse
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: removable ? tabRmArea.left : parent.right
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                          if (mouse.button === Qt.RightButton && removable) {
                            root.setProviderHidden(modelData.id, true)
                          } else {
                            root.modelPickerVendorFilter = modelData.id
                          }
                        }
                      }

                      Item {
                        id: tabRmArea
                        visible: removable
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: root.sp(14)

                        MouseArea {
                          id: tabRmMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onContainsMouseChanged: root.setHover(tabRmArea, containsMouse, root.t("hideProvider") + " (" + modelData.label + ")")
                          onClicked: {
                            root.clearHover()
                            root.setProviderHidden(modelData.id, true)
                          }
                        }
                      }
                    }
                  }
                }

                Rectangle {
                  id: addModelToggleBtn
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: addBtnTxt.implicitWidth + root.sp(8)
                  height: root.sp(18)
                  radius: root.sp(4)
                  color: root.modelPickerAddOpen ? Util.alpha(Commons.Color.accent, 0.2) : (addBtnMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.04))
                  border.width: 1
                  border.color: root.modelPickerAddOpen ? Commons.Color.accent : Util.alpha(root.fg, 0.10)

                  PlainText {
                    id: addBtnTxt
                    anchors.centerIn: parent
                    text: root.modelPickerAddOpen ? "✕" : "+ " + (root.activeLang === "no" ? "Legg til" : "Add")
                    color: root.modelPickerAddOpen ? Commons.Color.accent : root.fg
                    font.family: root.face
                    font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  }

                  MouseArea {
                    id: addBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.modelPickerAddOpen = !root.modelPickerAddOpen
                  }
                }
              }

              // Expandable form to add a custom model
              Rectangle {
                visible: root.modelPickerAddOpen
                width: parent.width
                height: visible ? root.sp(28) : 0
                radius: root.sp(5)
                color: Util.alpha(root.fg, 0.03)
                border.width: 1
                border.color: Util.alpha(root.fg, 0.1)

                Row {
                  anchors.fill: parent
                  anchors.margins: root.sp(3)
                  spacing: root.sp(5)

                  Rectangle {
                    width: root.sp(72)
                    height: parent.height
                    radius: root.sp(4)
                    color: root.surfaceHover
                    border.width: 1
                    border.color: Util.alpha(root.fg, 0.14)

                    PlainText {
                      anchors.centerIn: parent
                      text: root.modelPickerNewVendor.toUpperCase()
                      color: Commons.Color.accent
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      font.bold: true
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        var vlist = []
                        for (var vi = 0; vi < root.visibleProviderTabs.length; vi++) {
                          if (root.visibleProviderTabs[vi].id !== "all") vlist.push(root.visibleProviderTabs[vi].id)
                        }
                        if (vlist.length === 0) vlist = ["gemini", "anthropic", "xai", "openai", "qwen", "local"]
                        var idx = vlist.indexOf(root.modelPickerNewVendor)
                        root.modelPickerNewVendor = vlist[(idx + 1) % vlist.length]
                      }
                    }
                  }

                  Rectangle {
                    width: Math.max(root.sp(70), parent.width - root.sp(136))
                    height: parent.height
                    radius: root.sp(4)
                    color: root.surface
                    border.width: 1
                    border.color: newModelInput.activeFocus ? Commons.Color.accent : Util.alpha(root.fg, 0.14)

                    TextInput {
                      id: newModelInput
                      anchors.fill: parent
                      anchors.leftMargin: root.sp(6)
                      anchors.rightMargin: root.sp(6)
                      verticalAlignment: TextInput.AlignVCenter
                      color: root.fg
                      font.family: root.face
                      font.pixelSize: root.fs(Style.font.caption)
                      clip: true
                      text: root.modelPickerNewId
                      onTextChanged: root.modelPickerNewId = text
                      onAccepted: addBtnAction.trigger()

                      PlainText {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: root.activeLang === "no" ? "Modell-ID…" : "Model ID…"
                        color: root.dim
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.caption)
                        visible: newModelInput.text.length === 0 && !newModelInput.activeFocus
                      }
                    }
                  }

                  Rectangle {
                    id: addBtnAction
                    function trigger() {
                      if (root.modelPickerNewId.replace(/^\s+|\s+$/g, "").length > 0) {
                        root.addCustomModel(root.modelPickerNewVendor, root.modelPickerNewId, root.modelPickerNewId)
                        root.modelPickerNewId = ""
                        root.modelPickerAddOpen = false
                      }
                    }
                    width: root.sp(52)
                    height: parent.height
                    radius: root.sp(4)
                    color: Commons.Color.accent

                    PlainText {
                      anchors.centerIn: parent
                      text: root.activeLang === "no" ? "Lagre" : "Save"
                      color: Commons.Color.background
                      font.family: root.face
                      font.pixelSize: root.fs(Style.font.caption)
                      font.bold: true
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: addBtnAction.trigger()
                    }
                  }
                }
              }

              // Filtered model list
              PlainText {
                visible: root.activeModelIndices().length === 0
                width: parent.width
                text: root.t("noVisibleModels")
                color: root.dim
                font.family: root.face
                font.pixelSize: root.fs(Style.font.caption)
                wrapMode: Text.WordWrap
              }

              Flow {
                width: parent.width
                spacing: root.sp(4)

                Repeater {
                  model: root.modelChoices
                  delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool ready: root.isModelReady(modelData)
                    readonly property bool selected: root.model === modelData.id
                    readonly property bool matchesFilter: root.modelPickerVendorFilter === "all" ||
                                                          String(modelData.vendorKey || "").toLowerCase() === root.modelPickerVendorFilter ||
                                                          (root.modelPickerVendorFilter === "anthropic" && String(modelData.vendor || "").toLowerCase().indexOf("claude") !== -1)
                    visible: ready && matchesFilter
                    width: visible ? mpRow.implicitWidth + root.sp(10) : 0
                    height: visible ? root.sp(22) : 0
                    radius: root.sp(5)
                    color: selected ? Util.alpha(Commons.Color.accent, 0.18) : (mpMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.025))
                    border.width: 1
                    border.color: selected ? Commons.Color.accent : (mpMouse.containsMouse ? Util.alpha(root.fg, 0.22) : Util.alpha(root.fg, 0.07))

                    Row {
                      id: mpRow
                      anchors.centerIn: parent
                      spacing: root.sp(4)

                      PlainText {
                        text: (selected ? "● " : "") + modelData.vendor + " · " + modelData.label + (modelData.reasoning ? " 🧠" : "")
                        color: selected ? Commons.Color.accent : root.fg
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.caption)
                        font.bold: selected
                      }

                      PlainText {
                        visible: modelData.custom === true
                        text: "★"
                        color: Commons.Color.accent
                        font.pixelSize: Math.max(8, root.fs(Style.font.caption) - 2)
                      }
                    }

                    MouseArea {
                      id: mpMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.pickModelAt(index)
                        root.modelPickerOpen = false
                      }
                    }
                  }
                }
              }

              // Restore removed providers row (only shown when user has removed/hidden at least one provider)
              Flow {
                visible: root.hiddenProviders.length > 0
                width: parent.width
                spacing: root.sp(4)

                PlainText {
                  height: root.sp(18)
                  verticalAlignment: Text.AlignVCenter
                  text: root.t("restoreProviders")
                  color: root.dim
                  font.family: root.face
                  font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                }

                Repeater {
                  model: root.hiddenProviders
                  delegate: Rectangle {
                    required property string modelData
                    width: restProvLbl.implicitWidth + root.sp(10)
                    height: root.sp(18)
                    radius: root.sp(4)
                    color: restProvMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.18) : Util.alpha(root.fg, 0.03)
                    border.width: 1
                    border.color: restProvMouse.containsMouse ? Commons.Color.accent : Util.alpha(root.fg, 0.12)

                    PlainText {
                      id: restProvLbl
                      anchors.centerIn: parent
                      text: "+ " + root.providerDisplayLabel(modelData)
                      color: restProvMouse.containsMouse ? Commons.Color.accent : root.dim
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                    }

                    MouseArea {
                      id: restProvMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.setProviderHidden(modelData, false)
                    }
                  }
                }
              }
            }
          }

          // 1d. INLINE PREVIOUS SCREENSHOTS DRAWER (~/Pictures/Aeye gallery)
          Rectangle {
            id: screenshotsDrawer
            visible: !root.editing && root.screenshotsDrawerOpen
            width: parent.width
            height: visible ? (shotsDrawerCol.implicitHeight + root.sp(12)) : 0
            radius: root.sp(8)
            color: root.surface
            border.width: 1
            border.color: Util.alpha(root.line, 0.65)
            clip: true

            Column {
              id: shotsDrawerCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: root.sp(6)
              spacing: root.sp(6)

              Item {
                width: parent.width
                height: root.sp(20)

                PlainText {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.t("shotsTitle") + "  ·  " + root.screenshotsDirDisplay
                  color: root.fg
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                  font.bold: true
                }

                Row {
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: root.sp(4)

                  NavButton {
                    icon: "↻"
                    label: ""
                    tip: root.t("shotsTitle")
                    onPressed: root.loadRecentScreenshots()
                  }

                  NavButton {
                    icon: "↗"
                    label: root.t("openFolder")
                    tip: root.screenshotsDirDisplay
                    onPressed: root.openScreenshotsDir()
                  }
                }
              }

              PlainText {
                visible: !root.loadingScreenshots && root.recentScreenshots.length === 0
                text: root.t("shotsEmpty") + " (" + root.screenshotsDirDisplay + ")"
                color: root.dim
                font.family: root.face
                font.pixelSize: root.fs(Style.font.caption)
              }

              Flickable {
                id: shotsFlick
                visible: root.recentScreenshots.length > 0
                width: parent.width
                height: root.sp(78)
                contentWidth: shotsRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                  enabled: shotsFlick.contentWidth > shotsFlick.width + 1
                  acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                  onWheel: function(event) {
                    var maxX = Math.max(0, shotsFlick.contentWidth - shotsFlick.width)
                    if (maxX <= 0) {
                      event.accepted = false
                      return
                    }
                    var dx = event.pixelDelta.x !== 0
                      ? event.pixelDelta.x
                      : (event.pixelDelta.y !== 0
                        ? event.pixelDelta.y
                        : ((event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y) * 0.55))
                    if (dx === 0) {
                      event.accepted = false
                      return
                    }
                    shotsFlick.contentX = Math.max(0, Math.min(maxX, shotsFlick.contentX - dx))
                    event.accepted = true
                  }
                }

                Row {
                  id: shotsRow
                  spacing: root.sp(6)

                  Repeater {
                    model: root.recentScreenshots
                    delegate: Rectangle {
                      id: shotTile
                      required property var modelData
                      readonly property bool isCurrent: modelData && modelData.path === root.imagePath
                      width: root.sp(102)
                      height: root.sp(74)
                      radius: root.sp(6)
                      color: isCurrent ? Util.alpha(Commons.Color.accent, 0.16) : (shotTileMouse.containsMouse ? root.surfaceHover : Util.alpha(Commons.Color.background, 0.45))
                      border.width: 1
                      border.color: isCurrent || shotTileMouse.containsMouse ? Commons.Color.accent : Util.alpha(root.fg, 0.12)
                      clip: true

                      Image {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: shotTileMeta.top
                        anchors.margins: 2
                        source: screenshotsDrawer.visible && modelData.path ? root.fileUrl(modelData.path, modelData.path === root.imagePath ? root.imageVersion : 0) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 220
                        sourceSize.height: 140
                      }

                      Rectangle {
                        id: shotTileMeta
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: root.sp(18)
                        color: Util.alpha(Commons.Color.background, 0.72)

                        PlainText {
                          anchors.fill: parent
                          anchors.leftMargin: root.sp(4)
                          anchors.rightMargin: root.sp(4)
                          verticalAlignment: Text.AlignVCenter
                          text: modelData.timeLabel || modelData.name || ""
                          color: isCurrent ? Commons.Color.accent : root.dim
                          font.family: root.face
                          font.pixelSize: Math.max(8, root.fs(Style.font.caption) - 1)
                          font.bold: isCurrent
                          elide: Text.ElideRight
                        }
                      }

                      MouseArea {
                        id: shotTileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: root.setHover(shotTile, containsMouse, modelData.name || "")
                        onClicked: {
                          root.clearHover()
                          root.openPreviousScreenshot(modelData.path)
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          // 1e. INLINE STICKY & SAVED PROMPTS DRAWER
          Rectangle {
            id: promptsDrawer
            visible: !root.editing && root.promptsDrawerOpen
            width: parent.width
            height: visible ? (promptsDrawerCol.implicitHeight + root.sp(12)) : 0
            radius: root.sp(8)
            color: root.surface
            border.width: 1
            border.color: Util.alpha(root.line, 0.65)
            clip: true

            Column {
              id: promptsDrawerCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: root.sp(6)
              spacing: root.sp(6)

              Item {
                width: parent.width
                height: root.sp(18)

                PlainText {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: "📌 " + root.t("stickyTitle")
                  color: root.fg
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                  font.bold: true
                }

                NavButton {
                  visible: root.stickyPrompt !== ""
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  icon: ""
                  label: root.t("clear")
                  onPressed: root.setStickyPrompt("")
                }
              }

              Flow {
                visible: root.customPrompts.length > 0
                width: parent.width
                spacing: root.sp(4)

                Repeater {
                  model: root.customPrompts
                  delegate: Rectangle {
                    required property string modelData
                    readonly property bool isSticky: root.stickyPrompt === modelData
                    width: Math.min(promptsDrawerCol.width, pDrawerRow.implicitWidth + root.sp(10))
                    height: root.sp(22)
                    radius: root.sp(5)
                    color: isSticky ? Util.alpha(Commons.Color.accent, 0.18) : (pUseMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.025))
                    border.width: 1
                    border.color: isSticky ? Commons.Color.accent : Util.alpha(root.fg, 0.10)

                    Row {
                      id: pDrawerRow
                      anchors.centerIn: parent
                      spacing: root.sp(4)

                      PlainText {
                        id: pStickIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: isSticky ? "●" : "○"
                        color: isSticky ? Commons.Color.accent : root.dim
                        font.family: root.face
                        font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                        MouseArea {
                          anchors.fill: parent
                          anchors.margins: -3
                          cursorShape: Qt.PointingHandCursor
                          onClicked: root.toggleStickyPrompt(modelData)
                        }
                      }

                      PlainText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, Math.max(root.sp(40), promptsDrawerCol.width - root.sp(44)))
                        text: modelData
                        color: isSticky ? Commons.Color.accent : root.fg
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.caption)
                        font.bold: isSticky
                        elide: Text.ElideRight
                      }

                      PlainText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×"
                        color: pRmMouse.containsMouse ? Commons.Color.urgent : root.dim
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.caption)
                        MouseArea {
                          id: pRmMouse
                          anchors.fill: parent
                          anchors.margins: -3
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: root.removeCustomPrompt(modelData)
                        }
                      }
                    }

                    MouseArea {
                      id: pUseMouse
                      anchors.left: parent.left
                      anchors.leftMargin: root.sp(16)
                      anchors.right: parent.right
                      anchors.rightMargin: root.sp(16)
                      anchors.top: parent.top
                      anchors.bottom: parent.bottom
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton
                      cursorShape: Qt.PointingHandCursor
                      onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                          root.toggleStickyPrompt(modelData)
                        } else {
                          root.usePrompt(modelData)
                          root.promptsDrawerOpen = false
                        }
                      }
                    }
                  }
                }
              }

              // Quick add & stick input
              Row {
                width: parent.width
                spacing: root.sp(5)

                Rectangle {
                  width: parent.width - addStickBtn.width - addSaveBtn.width - root.sp(10)
                  height: root.sp(24)
                  radius: root.sp(5)
                  color: Util.alpha(Commons.Color.background, 0.45)
                  border.width: 1
                  border.color: newPromptField.activeFocus ? Commons.Color.accent : Util.alpha(root.fg, 0.12)

                  PlainText {
                    anchors.fill: parent
                    anchors.leftMargin: root.sp(7)
                    anchors.rightMargin: root.sp(7)
                    verticalAlignment: Text.AlignVCenter
                    visible: newPromptField.text.length === 0
                    text: root.activeLang === "no" ? "Ny sticky eller lagret prompt…" : "New sticky or saved prompt…"
                    color: root.dim
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    elide: Text.ElideRight
                  }

                  TextInput {
                    id: newPromptField
                    anchors.fill: parent
                    anchors.leftMargin: root.sp(7)
                    anchors.rightMargin: root.sp(7)
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.fg
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    clip: true
                    selectByMouse: true
                    onAccepted: {
                      var t = String(text || "").replace(/^\s+|\s+$/g, "")
                      if (t.length > 0) {
                        root.setStickyPrompt(t)
                        text = ""
                      }
                    }
                    Keys.onEscapePressed: root.promptsDrawerOpen = false
                  }
                }

                Rectangle {
                  id: addStickBtn
                  width: addStickLbl.implicitWidth + root.sp(10)
                  height: root.sp(24)
                  radius: root.sp(5)
                  color: Commons.Color.accent

                  PlainText {
                    id: addStickLbl
                    anchors.centerIn: parent
                    text: "📌 " + root.t("stickyOn")
                    color: Commons.Color.background
                    font.family: root.face
                    font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                    font.bold: true
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      var t = String(newPromptField.text || root.draft || "").replace(/^\s+|\s+$/g, "")
                      if (t.length > 0) {
                        root.setStickyPrompt(t)
                        newPromptField.text = ""
                      }
                    }
                  }
                }

                Rectangle {
                  id: addSaveBtn
                  width: addSaveLbl.implicitWidth + root.sp(10)
                  height: root.sp(24)
                  radius: root.sp(5)
                  color: root.surfaceHover
                  border.width: 1
                  border.color: Util.alpha(root.fg, 0.14)

                  PlainText {
                    id: addSaveLbl
                    anchors.centerIn: parent
                    text: "+ " + root.t("save")
                    color: root.fg
                    font.family: root.face
                    font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      var t = String(newPromptField.text || root.draft || "").replace(/^\s+|\s+$/g, "")
                      if (t.length > 0) {
                        root.addCustomPromptText(t)
                        newPromptField.text = ""
                      }
                    }
                  }
                }
              }
            }
          }

          // 1c. INLINE SESSION HISTORY DRAWER (🕘 recent screenshot chats)
          Rectangle {
            visible: !root.editing && root.historyDrawerOpen
            width: parent.width
            height: visible ? (histCol.implicitHeight + root.sp(12)) : 0
            radius: root.sp(8)
            color: root.surface
            border.width: 1
            border.color: Util.alpha(root.line, 0.65)
            clip: true

            Column {
              id: histCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: root.sp(6)
              spacing: root.sp(5)

              Item {
                width: parent.width
                height: root.sp(18)

                PlainText {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: "🕘 " + root.t("historyTitle")
                  color: root.fg
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                  font.bold: true
                }

                Rectangle {
                  visible: root.sessionHistory.length > 0
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: clrHistLbl.implicitWidth + root.sp(10)
                  height: root.sp(18)
                  radius: root.sp(4)
                  color: clrHistMouse.containsMouse ? Util.alpha(Commons.Color.urgent, 0.2) : "transparent"
                  border.width: 1
                  border.color: clrHistMouse.containsMouse ? Commons.Color.urgent : root.line

                  PlainText {
                    id: clrHistLbl
                    anchors.centerIn: parent
                    text: root.t("clearHistory")
                    color: clrHistMouse.containsMouse ? Commons.Color.urgent : root.dim
                    font.family: root.face
                    font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  }

                  MouseArea {
                    id: clrHistMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearSessionHistory()
                  }
                }
              }

              PlainText {
                visible: root.sessionHistory.length === 0
                text: root.t("historyEmpty")
                color: root.dim
                font.family: root.face
                font.pixelSize: root.fs(Style.font.caption)
              }

              Flickable {
                visible: root.sessionHistory.length > 0
                width: parent.width
                height: Math.min(root.sp(144), histListCol.implicitHeight)
                contentWidth: width
                contentHeight: histListCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                  id: histListCol
                  width: parent.width
                  spacing: root.sp(3)

                  Repeater {
                    model: root.sessionHistory
                    delegate: Rectangle {
                      required property var modelData
                      readonly property bool isCurrent: modelData && modelData.id === root.currentSessionId
                      width: histListCol.width
                      height: root.sp(28)
                      radius: root.sp(5)
                      color: isCurrent
                        ? Util.alpha(Commons.Color.accent, 0.16)
                        : (hRowMouse.containsMouse ? root.surfaceHover : Util.alpha(Commons.Color.background, 0.35))
                      border.width: 1
                      border.color: isCurrent || hRowMouse.containsMouse ? Commons.Color.accent : "transparent"

                      Row {
                        id: histRowInner
                        anchors.fill: parent
                        anchors.leftMargin: root.sp(7)
                        anchors.rightMargin: root.sp(7)
                        spacing: root.sp(6)
                        clip: true

                        PlainText {
                          id: histTimeLbl
                          anchors.verticalCenter: parent.verticalCenter
                          text: modelData.timeLabel || ""
                          color: Commons.Color.accent
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          font.bold: true
                        }

                        PlainText {
                          anchors.verticalCenter: parent.verticalCenter
                          width: Math.max(0, histRowInner.width - histTimeLbl.implicitWidth - histModelLbl.width - root.sp(12))
                          text: modelData.title || ""
                          color: root.fg
                          font.family: root.face
                          font.pixelSize: root.fs(Style.font.caption)
                          elide: Text.ElideRight
                        }

                        PlainText {
                          id: histModelLbl
                          anchors.verticalCenter: parent.verticalCenter
                          width: Math.min(implicitWidth, Math.max(root.sp(44), histRowInner.width * 0.30))
                          text: modelData.activeTurnModelLabel || ""
                          color: root.dim
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          elide: Text.ElideRight
                        }
                      }

                      MouseArea {
                        id: hRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.restoreSession(modelData)
                      }
                    }
                  }
                }
              }
            }
          }

          // 2. EDITING MODE
          Row {
            visible: root.editing
            width: parent.width
            spacing: Style.space(12)

            NavButton {
              id: doneEditBtn
              anchors.verticalCenter: parent.verticalCenter
              icon: "✓"
              label: root.t("doneEdit")
              tip: root.t("tipDoneEdit")
              accent: true
              onPressed: root.finishEdit(true)
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.max(0, parent.width - doneEditBtn.width - parent.spacing)
              wrapMode: Text.WordWrap
              text: root.t("editMsg")
              color: root.dim
              font.family: root.face
              font.pixelSize: Style.font.caption
            }
          }
        }

        // MIDDLE SCROLLABLE CONTENT (Preview + Chat Thread + Latest Answer)
        Flickable {
          id: middleScroll
          visible: !root.editing
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: topSection.bottom
          anchors.bottom: bottomSection.top
          anchors.leftMargin: root.pad
          anchors.rightMargin: root.pad
          anchors.topMargin: root.sp(6)
          anchors.bottomMargin: root.sp(4)
          contentWidth: width
          contentHeight: middleCol.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: false

          WheelHandler {
            id: middleWheel
            enabled: middleScroll.contentHeight > middleScroll.height + 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
              if ((event.modifiers & Qt.ControlModifier) !== 0) {
                event.accepted = false
                return
              }
              var maxY = Math.max(0, middleScroll.contentHeight - middleScroll.height)
              if (maxY <= 0) {
                event.accepted = false
                return
              }
              var dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : (event.angleDelta.y * 0.55)
              if (dy === 0) {
                event.accepted = false
                return
              }
              middleScroll.contentY = Math.max(0, Math.min(maxY, middleScroll.contentY - dy))
              event.accepted = true
            }
          }

          Column {
            id: middleCol
            width: middleScroll.width
            spacing: root.sp(7)
            onImplicitHeightChanged: {
              if (root.chatHistory.length > 0 || root.stage === "analysing") {
                Qt.callLater(root.scrollToBottom)
              }
            }

            // 3. PREVIEW & DEDICATED INLINE ANNOTATION BAR (autoscaled, never covers screenshot)
            Rectangle {
              id: frame
              width: parent.width
              visible: root.previewOpen && root.imagePath !== "" && !root.editing
              height: {
                if (!visible) return 0
                if (root.customPreviewHeight > 0) {
                  var maxH = root.fullscreen || root.effectiveDocked
                    ? Math.max(root.sp(200), Math.floor(middleScroll.height - root.sp(52)))
                    : Math.max(root.sp(260), Math.round(winRoot.height * 0.60))
                  return Math.max(root.sp(130), Math.min(maxH, Math.round(root.customPreviewHeight)))
                }
                if (root.fullscreen && dock.implicitHeight === 0) {
                  return Math.max(root.sp(240), Math.floor(middleScroll.height - root.sp(12)))
                }
                return Math.max(root.sp(140), Math.min(root.sp(225), Math.round(winRoot.height * 0.22)))
              }
              radius: root.sp(7)
              color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.48)
              border.width: 1
              border.color: Util.alpha(root.fg, 0.06)
              clip: true

              // Steady slim top bar for Zoom + Pan / Arrow / Box / Crop / Undo / Clear
              Rectangle {
                id: annotBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.max(root.sp(26), toolBarFlow.implicitHeight + root.sp(6))
                clip: true
                color: Util.alpha(root.fg, 0.03)

                Flow {
                  id: toolBarFlow
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: root.sp(5)
                  anchors.rightMargin: root.sp(5)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: root.sp(3)

                  NavButton {
                    icon: "−"
                    label: ""
                    tip: root.t("tipZoomOut")
                    onPressed: shotFlick.setZoom(root.imageZoom - 0.5)
                  }

                  NavButton {
                    icon: ""
                    label: Math.round(root.imageZoom * 100) + "%"
                    tip: root.t("tipZoomReset")
                    active: root.imageZoom > 1.01
                    onPressed: shotFlick.setZoom(1.0)
                  }

                  NavButton {
                    icon: "+"
                    label: ""
                    tip: root.t("tipZoomIn")
                    onPressed: shotFlick.setZoom(root.imageZoom + 0.5)
                  }

                  Rectangle {
                    width: 1
                    height: Style.space(14)
                    y: Style.space(5)
                    color: root.line
                    opacity: 0.55
                  }

                  NavButton {
                    visible: root.imageZoom > 1.01
                    icon: ""
                    label: root.t("panTool")
                    tip: root.t("tipPanTool")
                    active: root.tool === "pan"
                    onPressed: root.tool = (root.tool === "pan" ? "arrow" : "pan")
                  }

                  Repeater {
                    model: [
                      { id: "arrow", key: "arrow", tipKey: "tipArrow" },
                      { id: "box",   key: "box",   tipKey: "tipBox" },
                      { id: "crop",  key: "crop",  tipKey: "tipCrop" }
                    ]
                    delegate: NavButton {
                      required property var modelData
                      icon: ""
                      label: root.t(modelData.key)
                      tip: root.t(modelData.tipKey)
                      active: root.tool === modelData.id
                      onPressed: root.tool = modelData.id
                    }
                  }

                  NavButton {
                    visible: root.cropNorm !== null
                    icon: ""
                    label: root.t("applyCrop")
                    tip: root.t("tipApplyCrop")
                    accent: true
                    onPressed: root.applyCrop()
                  }

                  NavButton {
                    visible: root.marks.length > 0 || root.cropNorm !== null
                    icon: ""
                    label: root.t("undoMark")
                    tip: root.t("tipUndoMark")
                    onPressed: root.undoLastMark()
                  }

                  NavButton {
                    visible: root.marks.length > 0 || root.cropNorm !== null
                    icon: ""
                    label: root.t("clear")
                    tip: root.t("tipClearMarks")
                    onPressed: root.clearMarks()
                  }
                }

                Rectangle {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  height: 1
                  color: Util.alpha(root.fg, 0.08)
                }
              }

              // Clean unobstructed zoomable & scrollable screenshot canvas below annotBar
              Item {
                id: shotViewport
                anchors.top: annotBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                clip: true

                WheelHandler {
                  acceptedModifiers: Qt.ControlModifier
                  onWheel: function(event) {
                    var delta = event.angleDelta.y > 0 ? 0.25 : -0.25
                    shotFlick.setZoom(root.imageZoom + delta)
                    event.accepted = true
                  }
                }

                Flickable {
                  id: shotFlick
                  anchors.fill: parent
                  contentWidth: Math.max(width, Math.round(width * root.imageZoom))
                  contentHeight: Math.max(height, Math.round(height * root.imageZoom))
                  clip: true
                  boundsBehavior: Flickable.StopAtBounds
                  // Never let Flickable steal left-drag while Arrow, Box, or Crop tool is active!
                  interactive: root.tool === "pan" && root.imageZoom > 1.01

                  function setZoom(nextZoom) {
                    var clamped = Math.max(1.0, Math.min(4.0, Math.round(nextZoom * 100) / 100))
                    var oldW = Math.max(1, contentWidth)
                    var oldH = Math.max(1, contentHeight)
                    var cx = (contentX + width / 2.0) / oldW
                    var cy = (contentY + height / 2.0) / oldH
                    root.imageZoom = clamped
                    if (clamped <= 1.01 && root.tool === "pan") root.tool = "arrow"
                    Qt.callLater(function() {
                      if (clamped <= 1.01) {
                        shotFlick.contentX = 0
                        shotFlick.contentY = 0
                      } else {
                        var newW = Math.max(shotFlick.width, Math.round(shotFlick.width * clamped))
                        var newH = Math.max(shotFlick.height, Math.round(shotFlick.height * clamped))
                        shotFlick.contentX = Math.max(0, Math.min(newW - shotFlick.width, Math.round(cx * newW - shotFlick.width / 2.0)))
                        shotFlick.contentY = Math.max(0, Math.min(newH - shotFlick.height, Math.round(cy * newH - shotFlick.height / 2.0)))
                      }
                      markCanvas.requestPaint()
                    })
                  }

                  Item {
                    id: shotStage
                    width: shotFlick.contentWidth
                    height: shotFlick.contentHeight

                    Image {
                      id: shot
                      anchors.fill: parent
                      anchors.margins: Style.space(6)
                      visible: frame.visible
                      source: root.fileUrl(root.imagePath, root.imageVersion)
                      fillMode: Image.PreserveAspectFit
                      asynchronous: false
                      smooth: true
                      mipmap: true
                      cache: false
                      onStatusChanged: if (status === Image.Ready) markCanvas.requestPaint()
                      onWidthChanged: markCanvas.requestPaint()
                      onHeightChanged: markCanvas.requestPaint()
                    }

                    Connections {
                      target: root
                      function onPreviewOpenChanged() {
                        if (root.previewOpen) Qt.callLater(function() { markCanvas.requestPaint() })
                      }
                      function onImageZoomChanged() {
                        Qt.callLater(function() { markCanvas.requestPaint() })
                      }
                    }

                    Canvas {
                      id: markCanvas
                      anchors.fill: shot
                      onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        var area = root.imageContent()
                        function strokeMark(mark, dashed) {
                          var x1 = area.x + mark.x1 * area.w
                          var y1 = area.y + mark.y1 * area.h
                          var x2 = area.x + mark.x2 * area.w
                          var y2 = area.y + mark.y2 * area.h
                          ctx.strokeStyle = dashed ? "#ffffff" : "#d6ff4a"
                          ctx.fillStyle = "#d6ff4a"
                          ctx.lineWidth = 2.2
                          if (mark.kind === "box" || mark.kind === "crop") {
                            ctx.strokeRect(Math.min(x1, x2), Math.min(y1, y2), Math.abs(x2 - x1), Math.abs(y2 - y1))
                            return
                          }
                          ctx.beginPath()
                          ctx.moveTo(x1, y1)
                          ctx.lineTo(x2, y2)
                          ctx.stroke()
                          var angle = Math.atan2(y2 - y1, x2 - x1)
                          ctx.beginPath()
                          ctx.moveTo(x2, y2)
                          ctx.lineTo(x2 + 11 * Math.cos(angle + 2.6), y2 + 11 * Math.sin(angle + 2.6))
                          ctx.lineTo(x2 + 11 * Math.cos(angle - 2.6), y2 + 11 * Math.sin(angle - 2.6))
                          ctx.closePath()
                          ctx.fill()
                        }
                        for (var i = 0; i < root.marks.length; i++) strokeMark(root.marks[i], false)
                        if (root.cropNorm) strokeMark(root.cropNorm, false)
                        if (root.marking && root.dragFrom && root.dragTo)
                          strokeMark({ kind: root.tool === "crop" ? "crop" : root.tool, x1: root.dragFrom.x, y1: root.dragFrom.y, x2: root.dragTo.x, y2: root.dragTo.y }, true)
                      }
                    }

                    MouseArea {
                      id: drawMouse
                      enabled: root.previewOpen && root.tool !== "pan"
                      anchors.fill: shot
                      cursorShape: panning ? Qt.ClosedHandCursor : Qt.CrossCursor
                      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                      property bool panning: false
                      property real panStartX: 0
                      property real panStartY: 0
                      property real startContentX: 0
                      property real startContentY: 0

                      onPressed: function(mouse) {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                          if (root.imageZoom > 1.01) {
                            panning = true
                            var pt = drawMouse.mapToItem(shotViewport, mouse.x, mouse.y)
                            panStartX = pt.x
                            panStartY = pt.y
                            startContentX = shotFlick.contentX
                            startContentY = shotFlick.contentY
                          }
                          return
                        }
                        panning = false
                        var point = root.toNorm(mouse.x, mouse.y)
                        root.resizeCorner = root.tool === "crop" ? root.hitCorner(point) : ""
                        root.dragFrom = point
                        root.dragTo = point
                        root.marking = root.resizeCorner === ""
                      }
                      onPositionChanged: function(mouse) {
                        if (panning) {
                          var pt = drawMouse.mapToItem(shotViewport, mouse.x, mouse.y)
                          var maxCX = Math.max(0, shotFlick.contentWidth - shotFlick.width)
                          var maxCY = Math.max(0, shotFlick.contentHeight - shotFlick.height)
                          shotFlick.contentX = Math.max(0, Math.min(maxCX, startContentX - (pt.x - panStartX)))
                          shotFlick.contentY = Math.max(0, Math.min(maxCY, startContentY - (pt.y - panStartY)))
                          return
                        }
                        if (!root.marking && root.resizeCorner === "") return
                        var point = root.toNorm(mouse.x, mouse.y)
                        if (root.resizeCorner !== "") {
                          root.moveCorner(root.resizeCorner, point)
                          return
                        }
                        root.dragTo = point
                        markCanvas.requestPaint()
                      }
                      onReleased: function(mouse) {
                        if (panning) {
                          panning = false
                          return
                        }
                        if (root.resizeCorner !== "") {
                          root.resizeCorner = ""
                          root.marking = false
                          return
                        }
                        root.commitDrag(root.dragFrom, root.toNorm(mouse.x, mouse.y))
                        root.marking = false
                        root.dragFrom = null
                        root.dragTo = null
                        markCanvas.requestPaint()
                      }
                      onCanceled: {
                        panning = false
                        root.resizeCorner = ""
                        root.marking = false
                        root.dragFrom = null
                        root.dragTo = null
                        markCanvas.requestPaint()
                      }
                    }
                  }
                }
              }
            }

            // Draggable bottom-edge splitter handle to resize screenshot preview up/down (double-click resets)
            Item {
              id: previewResizer
              visible: frame.visible
              width: parent.width
              height: visible ? Style.space(8) : 0

              Rectangle {
                anchors.centerIn: parent
                width: resizeMouse.containsMouse || resizeMouse.pressed ? Style.space(64) : Style.space(40)
                height: Style.space(3)
                radius: height / 2
                color: resizeMouse.containsMouse || resizeMouse.pressed ? Commons.Color.accent : Util.alpha(root.fg, 0.22)
                Behavior on width { NumberAnimation { duration: Style.duration(120) } }
                Behavior on color { ColorAnimation { duration: Style.duration(120) } }
              }

              MouseArea {
                id: resizeMouse
                anchors.fill: parent
                anchors.topMargin: -4
                anchors.bottomMargin: -4
                hoverEnabled: true
                cursorShape: Qt.SizeVerCursor
                property real startY: 0
                property real startH: 0
                onPressed: function(mouse) {
                  var pt = resizeMouse.mapToItem(winRoot, mouse.x, mouse.y)
                  startY = pt.y
                  startH = frame.height
                }
                onPositionChanged: function(mouse) {
                  if (!pressed) return
                  var pt = resizeMouse.mapToItem(winRoot, mouse.x, mouse.y)
                  root.customPreviewHeight = Math.max(Style.space(120), startH + (pt.y - startY))
                }
                onDoubleClicked: root.customPreviewHeight = -1
              }
            }

          // 5. DOCK: MULTI-TURN CHAT THREAD, MINIMAL TYPING INDICATOR & LATEST ANSWER
          Column {
            id: dock
            visible: !root.editing
            width: parent.width
            spacing: root.sp(6)

            // Past messages in the current screenshot conversation thread
            Repeater {
              model: root.chatHistory
              delegate: Item {
                required property var modelData
                required property int index
                readonly property bool isUser: modelData.role === "user"
                readonly property bool isShot: modelData.role === "screenshot"
                width: dock.width
                height: isUser ? userBubble.implicitHeight : (isShot ? shotBubble.implicitHeight : pastAiCard.implicitHeight)

                // Right-aligned User Chat Bubble
                Rectangle {
                  id: userBubble
                  visible: parent.isUser
                  anchors.right: parent.right
                  width: Math.min(parent.width * 0.82, userMsgMeasure.implicitWidth + root.sp(18))
                  implicitHeight: userMsgLbl.implicitHeight + root.sp(12)
                  radius: root.sp(8)
                  color: Util.alpha(Commons.Color.accent, 0.14)
                  border.width: 1
                  border.color: Util.alpha(Commons.Color.accent, 0.38)

                  PlainText {
                    id: userMsgMeasure
                    visible: false
                    text: modelData.text || ""
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.body)
                  }

                  TextEdit {
                    id: userMsgLbl
                    anchors.centerIn: parent
                    width: Math.max(root.sp(16), parent.width - root.sp(18))
                    text: modelData.text || ""
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    color: root.fg
                    selectionColor: Commons.Color.accent
                    selectedTextColor: Commons.Color.background
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.body)
                    wrapMode: TextEdit.WordWrap
                    Keys.onEscapePressed: root.handleEscape()
                    Keys.onPressed: function(event) { root.handleTextEditKey(event, userMsgLbl, false) }
                  }
                }

                // Right-aligned In-Chat New Screenshot Attachment Card
                Rectangle {
                  id: shotBubble
                  visible: parent.isShot
                  anchors.right: parent.right
                  width: Math.min(parent.width, shotBubbleRow.implicitWidth + root.sp(14))
                  implicitHeight: root.sp(44)
                  radius: root.sp(8)
                  color: shotBubbleMouse.containsMouse ? root.surfaceHover : Util.alpha(Commons.Color.accent, 0.08)
                  border.width: 1
                  border.color: shotBubbleMouse.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.accent, 0.32)
                  clip: true

                  Row {
                    id: shotBubbleRow
                    anchors.centerIn: parent
                    spacing: root.sp(8)

                    Rectangle {
                      width: root.sp(48)
                      height: root.sp(30)
                      anchors.verticalCenter: parent.verticalCenter
                      radius: root.sp(4)
                      color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.65)
                      border.width: 1
                      border.color: Util.alpha(root.fg, 0.12)
                      clip: true

                      Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        source: parent.visible && modelData.imagePath ? root.fileUrl(modelData.imagePath, root.imageVersion) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                      }
                    }

                    Column {
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: root.sp(1)
                      readonly property real maxTextW: Math.max(root.sp(72), dock.width - root.sp(84))

                      PlainText {
                        width: Math.min(implicitWidth, parent.maxTextW)
                        text: modelData.text || root.t("newShotAttached")
                        color: Commons.Color.accent
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.caption)
                        font.bold: true
                        elide: Text.ElideRight
                      }

                      PlainText {
                        width: Math.min(implicitWidth, parent.maxTextW)
                        text: {
                          var p = String(modelData.imagePath || "")
                          var slash = p.lastIndexOf("/")
                          return slash >= 0 ? p.substring(slash + 1) : p
                        }
                        elide: Text.ElideMiddle
                        color: root.dim
                        font.family: root.face
                        font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      }
                    }
                  }

                  MouseArea {
                    id: shotBubbleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (modelData.imagePath) {
                        root.imagePath = String(modelData.imagePath)
                        root.previewOpen = true
                        root.compactChatMode = false
                      }
                    }
                  }
                }

                // Left-aligned Past Assistant Turn Card (Select/Save/Copy hidden behind message, pop up on click)
                Rectangle {
                  id: pastAiCard
                  visible: !parent.isUser && !parent.isShot
                  readonly property int turnIdx: parent.index
                  readonly property bool actionsShown: root.revealedActionsTurn === turnIdx || (root.saveDrawerOpen && root.saveTargetTurn === turnIdx) || root.isTurnSelected(turnIdx) || root.copiedTurnIdx === turnIdx
                  width: parent.width
                  implicitHeight: pastAiCol.implicitHeight + root.sp(12)
                  radius: root.sp(8)
                  color: root.isTurnSelected(turnIdx) ? Util.alpha(Commons.Color.accent, 0.09) : Util.alpha(root.fg, 0.018)
                  border.width: root.isTurnSelected(turnIdx) ? 1.5 : 0
                  border.color: Commons.Color.accent

                  MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleMessageActions(pastAiCard.turnIdx)
                  }

                  Column {
                    id: pastAiCol
                    x: root.sp(9)
                    y: root.sp(6)
                    width: parent.width - root.sp(18)
                    spacing: root.sp(4)

                    Item {
                      id: pastAiHeaderRow
                      readonly property bool hasHandoff: (modelData.handoffFrom || "") !== ""
                      readonly property string handoffFullText: root.t("handoffFrom") + " " + (modelData.handoffFrom || "")
                      readonly property bool handoffInline: hasHandoff && (pastAiModelLbl.implicitWidth + root.sp(5) + pastAiHandoffInline.implicitWidth) <= pastAiHeaderLeft.width
                      width: parent.width
                      height: root.sp(18)

                      Row {
                        id: pastAiHeaderLeft
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.sp(5)
                        clip: true
                        PlainText {
                          id: pastAiModelLbl
                          anchors.verticalCenter: parent.verticalCenter
                          width: Math.min(implicitWidth, pastAiHeaderLeft.width)
                          text: modelData.model || (root.producerName + " " + root.modelLabel)
                          color: root.dim
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          font.bold: true
                          elide: Text.ElideRight
                        }
                        PlainText {
                          id: pastAiHandoffInline
                          visible: pastAiHeaderRow.handoffInline
                          anchors.verticalCenter: parent.verticalCenter
                          text: "· " + pastAiHeaderRow.handoffFullText
                          color: Commons.Color.accent
                          font.family: root.face
                          font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                        }
                      }
                    }

                    PlainText {
                      visible: pastAiHeaderRow.hasHandoff && !pastAiHeaderRow.handoffInline
                      width: parent.width
                      text: "↳ " + pastAiHeaderRow.handoffFullText
                      color: Commons.Color.accent
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      wrapMode: Text.Wrap
                    }

                    Repeater {
                      model: modelData.blocks || []
                      delegate: Item {
                        required property var modelData
                        width: pastAiCol.width
                        height: modelData.kind === "code" ? pastCodeCard.implicitHeight : pastRichBlock.implicitHeight

                        TextEdit {
                          id: pastRichBlock
                          visible: modelData.kind !== "code"
                          width: parent.width
                          text: modelData.html || ""
                          textFormat: TextEdit.RichText
                          readOnly: true
                          selectByMouse: true
                          color: root.bodyText
                          selectionColor: Commons.Color.accent
                          selectedTextColor: Commons.Color.background
                          font.family: root.face
                          font.pixelSize: root.fs(Style.font.body)
                          wrapMode: TextEdit.WordWrap
                          Keys.onEscapePressed: root.handleEscape()
                          Keys.onPressed: function(event) { root.handleTextEditKey(event, pastRichBlock, false) }
                          TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: if (pastRichBlock.selectedText.length === 0) root.toggleMessageActions(pastAiCard.turnIdx)
                          }
                        }

                        Rectangle {
                          id: pastCodeCard
                          visible: modelData.kind === "code"
                          width: parent.width
                          implicitHeight: pastCodeText.implicitHeight + root.sp(12)
                          radius: root.sp(6)
                          color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.65)
                          border.width: 1
                          border.color: Util.alpha(root.line, 0.7)

                          TextEdit {
                            id: pastCodeText
                            anchors.fill: parent
                            anchors.margins: root.sp(6)
                            text: modelData.html || ""
                            textFormat: TextEdit.RichText
                            readOnly: true
                            selectByMouse: true
                            color: root.fg
                            selectionColor: Commons.Color.accent
                            selectedTextColor: Commons.Color.background
                            font.family: root.face
                            font.pixelSize: root.fs(Style.font.body)
                            wrapMode: TextEdit.WordWrap
                            Keys.onEscapePressed: root.handleEscape()
                            Keys.onPressed: function(event) { root.handleTextEditKey(event, pastCodeText, false) }
                            TapHandler {
                              acceptedButtons: Qt.LeftButton
                              onTapped: if (pastCodeText.selectedText.length === 0) root.toggleMessageActions(pastAiCard.turnIdx)
                            }
                          }
                        }
                      }
                    }

                    // Collapsible Select / Save / Copy action bar tucked inside the bottom of pastAiCard
                    Item {
                      id: pastActionsBar
                      width: parent.width
                      height: pastAiCard.actionsShown ? (pastActionsRow.implicitHeight + root.sp(6)) : 0
                      opacity: pastAiCard.actionsShown ? 1 : 0
                      visible: height > 0.5
                      clip: true
                      Behavior on height { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                      Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

                      Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: Util.alpha(root.fg, 0.08)
                      }

                      Row {
                        id: pastActionsRow
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: root.sp(4)

                        Rectangle {
                          width: pSelLbl.implicitWidth + root.sp(8)
                          height: root.sp(19)
                          radius: root.sp(4)
                          color: root.isTurnSelected(index)
                            ? Util.alpha(Commons.Color.accent, 0.22)
                            : (pSelMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.04))
                          border.width: 1
                          border.color: root.isTurnSelected(index) ? Commons.Color.accent : Util.alpha(root.fg, 0.12)

                          PlainText {
                            id: pSelLbl
                            anchors.centerIn: parent
                            text: root.isTurnSelected(index) ? root.t("selectedTurn") : root.t("selectTurn")
                            color: root.isTurnSelected(index) ? Commons.Color.accent : root.dim
                            font.family: root.face
                            font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          }
                          MouseArea {
                            id: pSelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSelectTurn(index)
                          }
                        }

                        Rectangle {
                          readonly property bool saveActive: root.saveDrawerOpen && root.saveTargetTurn === index
                          width: pSaveLbl.implicitWidth + root.sp(8)
                          height: root.sp(19)
                          radius: root.sp(4)
                          color: saveActive ? Util.alpha(Commons.Color.accent, 0.22) : (pSaveMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.04))
                          border.width: 1
                          border.color: (saveActive || pSaveMouse.containsMouse) ? Commons.Color.accent : Util.alpha(root.fg, 0.12)

                          PlainText {
                            id: pSaveLbl
                            anchors.centerIn: parent
                            text: root.t("save")
                            color: (parent.saveActive || pSaveMouse.containsMouse) ? Commons.Color.accent : root.dim
                            font.family: root.face
                            font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          }
                          MouseArea {
                            id: pSaveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openSaveDrawer(modelData.text || "", index)
                          }
                        }

                        Rectangle {
                          width: pCpLbl.implicitWidth + root.sp(8)
                          height: root.sp(19)
                          radius: root.sp(4)
                          color: root.copiedTurnIdx === index
                            ? Util.alpha(root.colSuccess, 0.2)
                            : (pCpMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.04))
                          border.width: 1
                          border.color: root.copiedTurnIdx === index ? root.colSuccess : Util.alpha(root.fg, 0.12)

                          PlainText {
                            id: pCpLbl
                            anchors.centerIn: parent
                            text: root.copiedTurnIdx === index ? root.t("copied") : root.t("copy")
                            color: root.copiedTurnIdx === index ? root.colSuccess : root.fg
                            font.family: root.face
                            font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                          }
                          MouseArea {
                            id: pCpMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copySingleTurn(modelData.text || "", index)
                          }
                        }
                      }
                    }
                  }
                }
              }
            }

            // Calm, minimal chat typing bubble (only shown before first streaming token arrives)
            Rectangle {
              visible: root.stage === "analysing" && root.answer === ""
              width: typingRow.implicitWidth + root.sp(18)
              height: visible ? root.sp(26) : 0
              radius: root.sp(8)
              color: Util.alpha(root.fg, 0.03)

              Row {
                id: typingRow
                anchors.centerIn: parent
                spacing: root.sp(6)

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "•••"
                  color: Commons.Color.accent
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.body)
                  font.bold: true
                  SequentialAnimation on opacity {
                    running: root.stage === "analysing" && root.answer === "" && !root.paused && Style.duration(100) > 0
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.3; duration: Style.duration(550); easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.3; to: 1.0; duration: Style.duration(550); easing.type: Easing.InOutSine }
                  }
                }

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.paused ? root.t("paused") : (root.producerName + " " + root.modelLabel + " · " + root.t("thinking"))
                  color: root.dim
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                }
              }
            }

            Rectangle {
              width: parent.width
              visible: root.errorText !== ""
              height: visible ? (errCol.implicitHeight + root.sp(14)) : 0
              radius: root.sp(7)
              color: Util.alpha(Commons.Color.urgent, 0.12)
              border.width: 1
              border.color: Commons.Color.urgent

              Column {
                id: errCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.sp(7)
                spacing: root.sp(6)

                PlainText {
                  width: parent.width
                  text: (root.isQuotaError ? (root.activeLang === "no" ? "⚠ Kvote / kreditter oppbrukt: " : "⚠ Quota / credits reached: ") : "⚠ ") + root.errorText
                  color: Commons.Color.urgent
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.body)
                  wrapMode: Text.WordWrap
                }

                Row {
                  visible: root.isQuotaError
                  spacing: root.sp(6)

                  Rectangle {
                    width: qSwitchTxt.implicitWidth + root.sp(12)
                    height: root.sp(22)
                    radius: root.sp(5)
                    color: qSwitchMouse.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.accent, 0.22)
                    border.width: 1
                    border.color: Commons.Color.accent

                    PlainText {
                      id: qSwitchTxt
                      anchors.centerIn: parent
                      text: "⚡ " + (root.activeLang === "no" ? "Bytt modell & prøv på nytt" : "Switch model & retry")
                      color: qSwitchMouse.containsMouse ? Commons.Color.background : root.fg
                      font.family: root.face
                      font.pixelSize: root.fs(Style.font.caption)
                      font.bold: true
                    }

                    MouseArea {
                      id: qSwitchMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.cycleActiveModel()
                        if (root.lastPromptSent !== "") {
                          root.launch("user", root.lastPromptSent, root.buildPriorTranscript(), "")
                        } else {
                          root.launch(root.autosend || root.minimalMode ? "read" : "explain", "", "", "")
                        }
                      }
                    }
                  }

                  Rectangle {
                    width: qPickTxt.implicitWidth + root.sp(12)
                    height: root.sp(22)
                    radius: root.sp(5)
                    color: qPickMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.06)
                    border.width: 1
                    border.color: Util.alpha(root.fg, 0.2)

                    PlainText {
                      id: qPickTxt
                      anchors.centerIn: parent
                      text: "⚙ " + (root.activeLang === "no" ? "Velg modell..." : "Choose model...")
                      color: root.fg
                      font.family: root.face
                      font.pixelSize: root.fs(Style.font.caption)
                    }

                    MouseArea {
                      id: qPickMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.modelPickerOpen = true
                      }
                    }
                  }
                }
              }
            }

            // 5a. LIVE VISUAL REASONING CARD (streams in real time while scanning + stays complete after answer)
            Rectangle {
              width: parent.width
              visible: root.showReason && (root.stage === "analysing" || root.reasoning !== "" || root.liveThink !== "")
              height: visible ? liveReasonCol.implicitHeight + root.sp(14) : 0
              radius: root.sp(8)
              color: Util.alpha(root.colAnalysing, root.stage === "analysing" ? 0.08 : 0.05)
              border.width: 1
              border.color: root.stage === "analysing" ? Util.alpha(root.colAnalysing, 0.55) : Util.alpha(root.line, 0.85)
              clip: true

              Rectangle {
                width: root.sp(3)
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                color: root.colAnalysing
              }

              Column {
                id: liveReasonCol
                x: root.sp(11)
                y: root.sp(7)
                width: parent.width - root.sp(18)
                spacing: root.sp(4)

                Row {
                  width: parent.width
                  spacing: root.sp(5)
                  clip: true
                  PlainText {
                    id: liveReasonTitle
                    text: "∴ Visual Reasoning"
                    color: root.colAnalysing
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    font.bold: true
                  }
                  PlainText {
                    visible: root.stage === "analysing"
                    width: Math.max(0, parent.width - liveReasonTitle.implicitWidth - root.sp(5))
                    text: root.streamStep !== "" ? ("· " + root.streamStep) : "· LIVE"
                    color: root.dim
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    elide: Text.ElideRight
                  }
                }

                TextEdit {
                  id: reasonBlock
                  width: parent.width
                  visible: root.reasoning !== "" || root.liveThink !== ""
                  text: root.formatInlineHtml(root.reasoning !== "" ? root.reasoning : root.liveThink).replace(/\n/g, "<br/>")
                  textFormat: TextEdit.RichText
                  readOnly: true
                  selectByMouse: true
                  color: root.fg
                  selectionColor: Commons.Color.accent
                  selectedTextColor: Commons.Color.background
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.body)
                  wrapMode: TextEdit.WordWrap
                  Keys.onEscapePressed: root.handleEscape()
                  Keys.onPressed: function(event) { root.handleTextEditKey(event, reasonBlock, false) }
                }

                PlainText {
                  width: parent.width
                  visible: root.stage === "analysing" && root.reasoning === "" && root.liveThink === ""
                  text: root.streamStep !== "" ? root.streamStep : (root.producerName + " " + root.modelLabel + root.t("inspecting"))
                  color: root.dim
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.bodySmall)
                  font.italic: true
                  wrapMode: Text.WordWrap
                }
              }
            }

            // 5b. ANSWER AREA (lightweight card — Select/Save/Copy hidden behind message, pop up on click)
            Rectangle {
              id: answerCard
              readonly property bool actionsShown: root.revealedActionsTurn === 999999 || (root.saveDrawerOpen && root.saveTargetTurn === 999999) || root.isTurnSelected(999999) || root.copiedFeedback
              width: parent.width
              visible: root.answer !== ""
              height: visible ? answerCol.implicitHeight + root.sp(12) : 0
              radius: root.sp(8)
              color: root.isTurnSelected(999999) ? Util.alpha(Commons.Color.accent, 0.09) : Util.alpha(root.fg, 0.018)
              border.width: root.isTurnSelected(999999) ? 1.5 : 0
              border.color: Commons.Color.accent
              clip: true

              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMessageActions(999999)
              }

              Column {
                id: answerCol
                x: root.sp(9)
                y: root.sp(6)
                width: parent.width - root.sp(18)
                spacing: root.sp(4)

                Item {
                  id: ansHeaderRow
                  readonly property bool hasHandoff: root.handoffFromLabel !== ""
                  readonly property string handoffFullText: root.t("handoffFrom") + " " + root.handoffFromLabel
                  readonly property bool handoffInline: hasHandoff && (ansModelLbl.implicitWidth + root.sp(5) + ansHandoffInline.implicitWidth) <= ansHeaderLeft.width
                  width: parent.width
                  height: root.sp(18)

                  Row {
                    id: ansHeaderLeft
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.sp(5)
                    clip: true

                    PlainText {
                      id: ansModelLbl
                      anchors.verticalCenter: parent.verticalCenter
                      width: Math.min(implicitWidth, ansHeaderLeft.width)
                      text: root.activeTurnModelLabel !== "" ? root.activeTurnModelLabel : (root.producerName + " " + root.modelLabel)
                      color: root.colSuccess
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      font.bold: true
                      elide: Text.ElideRight
                    }
                    PlainText {
                      id: ansHandoffInline
                      visible: ansHeaderRow.handoffInline
                      anchors.verticalCenter: parent.verticalCenter
                      text: "· " + ansHeaderRow.handoffFullText
                      color: Commons.Color.accent
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                    }
                  }
                }

                PlainText {
                  visible: ansHeaderRow.hasHandoff && !ansHeaderRow.handoffInline
                  width: parent.width
                  text: "↳ " + ansHeaderRow.handoffFullText
                  color: Commons.Color.accent
                  font.family: root.face
                  font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  wrapMode: Text.Wrap
                }

                // Structured Markdown & Syntax-Highlighted Code Blocks (100% HTML-escaped)
                Column {
                  width: parent.width
                  spacing: root.sp(5)
                  opacity: root.answerFade
                  Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }

                  Repeater {
                    model: root.answerBlocks
                    delegate: Item {
                      required property var modelData
                      required property int index
                      width: answerCol.width
                      height: modelData.kind === "code" ? codeCard.implicitHeight : richTextBlock.implicitHeight

                      // Unified selectable RichText block (click toggles Select/Save/Copy, drag selects text)
                      TextEdit {
                        id: richTextBlock
                        visible: modelData.kind !== "code"
                        width: parent.width
                        text: modelData.html
                        textFormat: TextEdit.RichText
                        readOnly: true
                        selectByMouse: true
                        color: root.bodyText
                        selectionColor: Commons.Color.accent
                        selectedTextColor: Commons.Color.background
                        font.family: root.face
                        font.pixelSize: root.fs(Style.font.body)
                        wrapMode: TextEdit.WordWrap
                        Keys.onEscapePressed: root.handleEscape()
                        Keys.onPressed: function(event) { root.handleTextEditKey(event, richTextBlock, false) }
                        TapHandler {
                          acceptedButtons: Qt.LeftButton
                          onTapped: if (richTextBlock.selectedText.length === 0) root.toggleMessageActions(999999)
                        }
                      }

                      // Fenced Code Block with Syntax Highlighting + 1-click Copy button
                      Rectangle {
                        id: codeCard
                        visible: modelData.kind === "code"
                        width: parent.width
                        implicitHeight: codeCol.implicitHeight + root.sp(10)
                        radius: root.sp(6)
                        color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.72)
                        border.width: 1
                        border.color: Util.alpha(root.line, 0.75)
                        clip: true

                        Column {
                          id: codeCol
                          anchors.left: parent.left
                          anchors.right: parent.right
                          anchors.top: parent.top
                          anchors.margins: root.sp(6)
                          spacing: root.sp(4)

                          Item {
                            width: parent.width
                            height: root.sp(18)

                            PlainText {
                              anchors.left: parent.left
                              anchors.verticalCenter: parent.verticalCenter
                              text: modelData.lang !== "" ? modelData.lang : "Code"
                              color: root.dim
                              font.family: root.face
                              font.pixelSize: root.fs(Style.font.caption)
                              font.bold: true
                            }

                            Rectangle {
                              anchors.right: parent.right
                              anchors.verticalCenter: parent.verticalCenter
                              width: cpCodeLbl.implicitWidth + root.sp(8)
                              height: root.sp(18)
                              radius: root.sp(4)
                              color: cpCodeMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.025)
                              border.width: 1
                              border.color: root.copiedBlockIdx === index ? root.colSuccess : Util.alpha(root.fg, 0.08)

                              PlainText {
                                id: cpCodeLbl
                                anchors.centerIn: parent
                                text: root.copiedBlockIdx === index ? root.t("copied") : root.t("copy")
                                color: root.copiedBlockIdx === index ? root.colSuccess : root.fg
                                font.family: root.face
                                font.pixelSize: root.fs(Style.font.caption)
                              }

                              MouseArea {
                                id: cpCodeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyCodeBlock(modelData.raw, index)
                              }
                            }
                          }

                          Rectangle { width: parent.width; height: 1; color: root.line; opacity: 0.45 }

                          TextEdit {
                            id: activeCodeText
                            width: parent.width
                            text: modelData.html
                            textFormat: TextEdit.RichText
                            readOnly: true
                            selectByMouse: true
                            color: root.fg
                            selectionColor: Commons.Color.accent
                            selectedTextColor: Commons.Color.background
                            font.family: root.face
                            font.pixelSize: root.fs(Style.font.body)
                            wrapMode: TextEdit.WordWrap
                            Keys.onEscapePressed: root.handleEscape()
                            Keys.onPressed: function(event) { root.handleTextEditKey(event, activeCodeText, false) }
                            TapHandler {
                              acceptedButtons: Qt.LeftButton
                              onTapped: if (activeCodeText.selectedText.length === 0) root.toggleMessageActions(999999)
                            }
                          }
                        }
                      }
                    }
                  }
                }

                // Subtle 1-line specialist model hint inside answer card (no loud warning box; click switches model only)
                Item {
                  id: specialistHintRow
                  readonly property var hintChoice: (root.hintModelIdx >= 0 && root.hintModelIdx < root.modelChoices.length) ? root.modelChoices[root.hintModelIdx] : null
                  visible: hintChoice !== null && !root.hintDismissed && root.stage !== "analysing" && hintChoice.id !== root.model
                  width: parent.width
                  height: visible ? root.sp(18) : 0

                  Row {
                    anchors.left: parent.left
                    anchors.right: hintDismissBtn.left
                    anchors.rightMargin: root.sp(6)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.sp(5)
                    clip: true

                    PlainText {
                      id: specialistHintLbl
                      anchors.verticalCenter: parent.verticalCenter
                      width: Math.min(implicitWidth, Math.max(root.sp(40), parent.width - specialistSwitchLbl.implicitWidth - root.sp(8)))
                      text: specialistHintRow.hintChoice
                        ? ("✦ " + specialistHintRow.hintChoice.vendor + " " + specialistHintRow.hintChoice.label + " " + root.specialistHintReason(root.hintCategory))
                        : ""
                      color: Util.alpha(root.dim, 0.85)
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      elide: Text.ElideRight
                    }

                    PlainText {
                      id: specialistSwitchLbl
                      anchors.verticalCenter: parent.verticalCenter
                      text: "· " + root.t("hintSwitch")
                      color: specialistSwitchMouse.containsMouse ? Qt.lighter(Commons.Color.accent, 1.15) : Commons.Color.accent
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      font.bold: true

                      MouseArea {
                        id: specialistSwitchMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          if (root.hintModelIdx >= 0 && root.hintModelIdx < root.modelChoices.length) {
                            root.pickModelAt(root.hintModelIdx)
                          }
                        }
                      }
                    }
                  }

                  PlainText {
                    id: hintDismissBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: hintDismissMouse.containsMouse ? root.fg : Util.alpha(root.dim, 0.6)
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)

                    MouseArea {
                      id: hintDismissMouse
                      anchors.fill: parent
                      anchors.margins: -4
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.hintDismissed = true
                    }
                  }
                }

                // Collapsible Select / Save / Copy action bar tucked inside the bottom of answerCard (revealed on click)
                Item {
                  id: answerActionsBar
                  width: parent.width
                  height: answerCard.actionsShown ? (answerActionsRow.implicitHeight + root.sp(6)) : 0
                  opacity: answerCard.actionsShown ? 1 : 0
                  visible: height > 0.5
                  clip: true
                  Behavior on height { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                  Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

                  Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Util.alpha(root.fg, 0.08)
                  }

                  Row {
                    id: answerActionsRow
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: root.sp(4)

                    NavButton {
                      icon: ""
                      label: root.isTurnSelected(999999) ? root.t("selectedTurn") : root.t("selectTurn")
                      tip: root.t("tipSelectTurn")
                      active: root.isTurnSelected(999999)
                      customColor: Commons.Color.accent
                      onPressed: root.toggleSelectTurn(999999)
                    }

                    NavButton {
                      icon: ""
                      label: (root.saveTargetTurn === 999999 && (root.saveStatus === "ok" || root.saveStatus === "warn")) ? root.t("saved") : root.t("save")
                      tip: root.t("tipSave")
                      active: (root.saveDrawerOpen && root.saveTargetTurn === 999999) || (root.saveTargetTurn === 999999 && (root.saveStatus === "ok" || root.saveStatus === "warn"))
                      customColor: root.saveStatus === "ok" ? root.colSuccess : Commons.Color.accent
                      onPressed: root.openSaveDrawer("", 999999)
                    }

                    NavButton {
                      icon: ""
                      label: root.copiedFeedback ? root.t("copied") : root.t("copy")
                      tip: root.t("tipCopy")
                      active: root.copiedFeedback
                      customColor: root.colSuccess
                      onPressed: root.copyAnswer()
                    }
                  }
                }
              }
            }
          }
        }
        }

        // BOTTOM COMPOSER SECTION (Optional Save Drawer + Slim Input Bar with gray inline auto-suggestions + ultra-compact footer)
        Column {
          id: bottomSection
          visible: !root.editing
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.leftMargin: root.pad
          anchors.rightMargin: root.pad
          anchors.bottomMargin: root.pad
          spacing: root.sp(5)

          // Inline Universal File Export Drawer (.txt, .md, .pdf, .html, .json, or any custom path)
          Rectangle {
            id: saveDrawer
            visible: root.saveDrawerOpen
            width: parent.width
            height: visible ? saveDrawerCol.implicitHeight + root.sp(12) : 0
            radius: root.sp(7)
            color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.65)
            border.width: 1
            border.color: root.saveStatus === "err" ? Commons.Color.urgent : (root.saveStatus === "warn" ? Commons.Color.accent : (root.saveStatus === "ok" ? root.colSuccess : root.line))
            clip: true

            Column {
              id: saveDrawerCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: root.sp(6)
              spacing: root.sp(5)

              Flow {
                width: parent.width
                spacing: root.sp(4)

                Repeater {
                  model: [
                    { label: "~/Documents", dir: "~/Documents" },
                    { label: "~/Desktop",   dir: "~/Desktop" },
                    { label: "~/Downloads", dir: "~/Downloads" },
                    { label: "~/",          dir: "~" }
                  ]
                  delegate: Rectangle {
                    required property var modelData
                    width: dirChipLbl.implicitWidth + root.sp(10)
                    height: root.sp(20)
                    radius: root.sp(4)
                    color: dirChipMouse.containsMouse ? root.surfaceHover : root.surface
                    border.width: 1
                    border.color: root.lastSaveDir === modelData.dir ? Commons.Color.accent : root.line

                    PlainText {
                      id: dirChipLbl
                      anchors.centerIn: parent
                      text: modelData.label
                      color: root.lastSaveDir === modelData.dir ? Commons.Color.accent : root.fg
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                    }
                    MouseArea {
                      id: dirChipMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.setSaveFolder(modelData.dir)
                    }
                  }
                }

                Rectangle {
                  width: 1
                  height: root.sp(18)
                  color: root.line
                  opacity: 0.65
                }

                Repeater {
                  model: [".txt", ".md", ".pdf", ".html", ".json"]
                  delegate: Rectangle {
                    required property string modelData
                    readonly property bool isCur: root.savePathText.toLowerCase().endsWith(modelData)
                    width: extChipLbl.implicitWidth + root.sp(10)
                    height: root.sp(20)
                    radius: root.sp(4)
                    color: isCur ? Util.alpha(Commons.Color.accent, 0.2) : (extChipMouse.containsMouse ? root.surfaceHover : root.surface)
                    border.width: 1
                    border.color: isCur ? Commons.Color.accent : root.line

                    PlainText {
                      id: extChipLbl
                      anchors.centerIn: parent
                      text: modelData
                      color: isCur ? Commons.Color.accent : root.fg
                      font.family: root.face
                      font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                      font.bold: isCur
                    }
                    MouseArea {
                      id: extChipMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.setSaveExtension(modelData)
                    }
                  }
                }
              }

              Row {
                width: parent.width
                spacing: root.sp(5)

                Rectangle {
                  width: parent.width - saveConfirmBtn.width - root.sp(5)
                  height: root.sp(24)
                  radius: root.sp(5)
                  color: savePathInput.activeFocus ? Util.alpha(root.fg, 0.08) : root.surface
                  border.width: 1
                  border.color: savePathInput.activeFocus ? Commons.Color.accent : root.line

                  PlainText {
                    anchors.left: parent.left
                    anchors.leftMargin: root.sp(7)
                    anchors.right: parent.right
                    anchors.rightMargin: root.sp(7)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: savePathInput.text.length === 0
                    text: root.t("savePathHint")
                    color: root.dim
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    elide: Text.ElideRight
                  }

                  TextInput {
                    id: savePathInput
                    anchors.fill: parent
                    anchors.leftMargin: root.sp(7)
                    anchors.rightMargin: root.sp(7)
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.fg
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    clip: true
                    selectByMouse: true
                    text: root.savePathText
                    onTextEdited: root.savePathText = text
                    onAccepted: root.runExportFile()
                    Keys.onEscapePressed: {
                      root.saveDrawerOpen = false
                      root.saveTargetTurn = -2
                      root.saveTargetText = ""
                    }
                  }
                }

                Rectangle {
                  id: saveConfirmBtn
                  width: saveConfirmLbl.implicitWidth + root.sp(14)
                  height: root.sp(24)
                  radius: root.sp(5)
                  color: saveConfirmMouse.containsMouse ? Qt.lighter(Commons.Color.accent, 1.12) : Commons.Color.accent

                  PlainText {
                    id: saveConfirmLbl
                    anchors.centerIn: parent
                    text: root.t("save") + " ↵"
                    color: Commons.Color.background
                    font.family: root.face
                    font.pixelSize: root.fs(Style.font.caption)
                    font.bold: true
                  }

                  MouseArea {
                    id: saveConfirmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !exportProc.running
                    onClicked: root.runExportFile()
                  }
                }
              }

              PlainText {
                visible: root.saveStatusMsg !== ""
                width: parent.width
                text: (root.saveStatus === "ok" ? "✓ " : "⚠ ") + root.saveStatusMsg
                color: root.saveStatus === "ok" ? root.colSuccess : (root.saveStatus === "warn" ? Commons.Color.accent : Commons.Color.urgent)
                font.family: root.face
                font.pixelSize: root.fs(Style.font.caption)
                wrapMode: root.saveStatus === "warn" ? Text.Wrap : Text.NoWrap
                elide: root.saveStatus === "warn" ? Text.ElideNone : Text.ElideMiddle
              }
            }
          }

          // 7. SLIM INPUT BAR WITH GRAY INLINE AUTO-SUGGESTIONS (Tab to accept, ↑↓ to cycle, Enter to send)
          Rectangle {
            id: inputBar
            width: parent.width
            height: root.sp(36)
            radius: root.sp(8)
            color: draftInput.activeFocus ? Util.alpha(root.fg, 0.055) : Util.alpha(root.fg, 0.025)
            border.width: draftInput.activeFocus ? 1.2 : 1
            border.color: draftInput.activeFocus ? Commons.Color.accent : Util.alpha(root.line, 0.35)

            PlainText {
              id: promptIcon
              anchors.left: parent.left
              anchors.leftMargin: root.sp(10)
              anchors.verticalCenter: parent.verticalCenter
              text: "❯"
              color: draftInput.activeFocus ? Commons.Color.accent : root.dim
              font.family: root.face
              font.pixelSize: root.fs(Style.font.body)
              font.bold: true
            }

            // Gray inline suggestion / placeholder when input is empty
            PlainText {
              id: emptyGhostText
              anchors.left: promptIcon.right
              anchors.leftMargin: root.sp(8)
              anchors.right: inputActions.left
              anchors.rightMargin: root.sp(6)
              anchors.verticalCenter: parent.verticalCenter
              visible: draftInput.text.length === 0
              text: root.showingStickyPlaceholder
                ? ("📌 " + root.stickyPrompt)
                : (root.activeGhostSuggestion !== "" ? root.activeGhostSuggestion : root.t("placeholder"))
              color: Util.alpha(root.dim, 0.68)
              font.family: root.face
              font.pixelSize: root.fs(Style.font.body)
              elide: Text.ElideRight
            }

            // Gray inline autocomplete suffix aligned via reactive TextInput contentWidth
            PlainText {
              id: suffixGhostText
              anchors.left: draftInput.left
              anchors.leftMargin: Math.ceil(draftInput.contentWidth)
              anchors.right: inputActions.left
              anchors.rightMargin: root.sp(6)
              anchors.verticalCenter: parent.verticalCenter
              visible: draftInput.text.length > 0 && root.matchingGhostSuffix !== "" && draftInput.contentWidth < draftInput.width
              text: root.matchingGhostSuffix
              color: Util.alpha(root.dim, 0.58)
              font.family: root.face
              font.pixelSize: root.fs(Style.font.body)
              elide: Text.ElideRight
            }

            TextInput {
              id: draftInput
              anchors.left: promptIcon.right
              anchors.right: inputActions.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              anchors.leftMargin: root.sp(8)
              anchors.rightMargin: root.sp(6)
              verticalAlignment: TextInput.AlignVCenter
              color: root.fg
              font.family: root.face
              font.pixelSize: root.fs(Style.font.body)
              clip: true
              selectByMouse: true
              text: root.draft
              onTextEdited: {
                root.draft = text
                if (text.length > 0) root.userTyped = true
              }
              onAccepted: root.sendDraft()
              Keys.onEscapePressed: root.handleEscape()
              Keys.onTabPressed: function(event) {
                root.acceptGhostSuggestion()
                event.accepted = true
              }
              Keys.onUpPressed: function(event) {
                if (draftInput.text.length === 0 && !root.showingStickyPlaceholder && root.inlineSuggestions.length > 1) {
                  root.cycleSuggestion(-1)
                  event.accepted = true
                }
              }
              Keys.onDownPressed: function(event) {
                if (draftInput.text.length === 0 && !root.showingStickyPlaceholder && root.inlineSuggestions.length > 1) {
                  root.cycleSuggestion(1)
                  event.accepted = true
                }
              }
              Keys.onRightPressed: function(event) {
                if (draftInput.cursorPosition === draftInput.text.length && (root.matchingGhostSuffix !== "" || (draftInput.text.length === 0 && !root.showingStickyPlaceholder && root.activeGhostSuggestion !== ""))) {
                  if (root.acceptGhostSuggestion()) event.accepted = true
                }
              }
              Keys.onPressed: function(event) { root.handleTextEditKey(event, draftInput, true) }
            }

            Row {
              id: inputActions
              anchors.right: parent.right
              anchors.rightMargin: root.sp(5)
              anchors.verticalCenter: parent.verticalCenter
              spacing: root.sp(4)

              // Compact ghost suggestion cycle pill inside input bar (saves all vertical space below!)
              Rectangle {
                id: ghostCycleBtn
                visible: root.draft.length === 0 && !root.showingStickyPlaceholder && root.inlineSuggestions.length > 0 && root.stage !== "analysing"
                width: ghostCycleLbl.implicitWidth + root.sp(8)
                height: root.sp(19)
                anchors.verticalCenter: parent.verticalCenter
                radius: root.sp(4)
                color: ghostCycleMouse.containsMouse ? root.surfaceHover : Util.alpha(root.fg, 0.03)
                border.width: 1
                border.color: ghostCycleMouse.containsMouse ? Commons.Color.accent : Util.alpha(root.fg, 0.08)

                PlainText {
                  id: ghostCycleLbl
                  anchors.centerIn: parent
                  text: root.inlineSuggestions.length > 1
                    ? ("Tab · " + ((((root.suggestionIdx % root.inlineSuggestions.length) + root.inlineSuggestions.length) % root.inlineSuggestions.length) + 1) + "/" + root.inlineSuggestions.length)
                    : "Tab"
                  color: ghostCycleMouse.containsMouse ? Commons.Color.accent : root.dim
                  font.family: root.face
                  font.pixelSize: Math.max(8, root.fs(Style.font.caption) - 1)
                }

                MouseArea {
                  id: ghostCycleMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(ghostCycleBtn, containsMouse, root.t("tipGhostCycle"))
                  onClicked: function(mouse) {
                    root.tooltipShown = false
                    if (mouse.button === Qt.RightButton || root.inlineSuggestions.length === 1) {
                      root.acceptGhostSuggestion()
                    } else {
                      root.cycleSuggestion(1)
                    }
                  }
                }
              }

              Rectangle {
                id: clearInputBtn
                visible: root.draft.length > 0
                width: root.sp(20)
                height: root.sp(20)
                anchors.verticalCenter: parent.verticalCenter
                radius: width / 2
                color: clearInputMouse.containsMouse ? root.surfaceHover : "transparent"

                PlainText {
                  anchors.centerIn: parent
                  text: "✕"
                  color: root.dim
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                }

                MouseArea {
                  id: clearInputMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(clearInputBtn, containsMouse, root.t("tipClearInput"))
                  onClicked: {
                    root.clearHover()
                    root.draft = ""
                    root.focusField()
                  }
                }
              }

              NavButton {
                visible: root.stage === "analysing"
                anchors.verticalCenter: parent.verticalCenter
                icon: ""
                label: root.t("stop")
                tip: root.t("tipStop")
                danger: true
                onPressed: root.stopAsk()
              }

              // System-tray EyeMark button to capture a new screenshot right into the active conversation
              Rectangle {
                id: inChatCaptureBtn
                visible: root.stage !== "analysing"
                width: root.sp(21)
                height: root.sp(21)
                anchors.verticalCenter: parent.verticalCenter
                radius: root.sp(5)
                color: inChatCapMouse.containsMouse
                  ? root.surfaceHover
                  : (root.pendingNewShot ? Util.alpha(Commons.Color.accent, 0.14) : "transparent")
                border.width: (inChatCapMouse.containsMouse || root.pendingNewShot) ? 1 : 0
                border.color: Commons.Color.accent

                Behavior on color { ColorAnimation { duration: Style.duration(120) } }
                Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }

                EyeMark {
                  anchors.centerIn: parent
                  width: root.sp(13)
                  height: root.sp(13)
                  color: inChatCapMouse.containsMouse || root.pendingNewShot ? Commons.Color.accent : root.dim
                  accentColor: Commons.Color.accent
                  active: inChatCapMouse.containsMouse || root.pendingNewShot
                }

                MouseArea {
                  id: inChatCapMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(inChatCaptureBtn, containsMouse, root.t("tipCaptureInChat"))
                  onClicked: {
                    root.tooltipShown = false
                    root.runCaptureInChat()
                  }
                }
              }

              Rectangle {
                id: sendBtn
                readonly property bool canSend: (root.draft.replace(/^\s+|\s+$/g, "").length > 0 || root.stickyPrompt !== "" || root.activeGhostSuggestion !== "" || root.pendingNewShot || root.pendingEditedShot || root.marks.length > 0 || root.cropNorm !== null) && root.imagePath !== "" && !cropProc.running
                width: sendLbl.implicitWidth + root.sp(10)
                height: root.sp(21)
                anchors.verticalCenter: parent.verticalCenter
                radius: root.sp(5)
                color: canSend ? (sendMouse.containsMouse ? Qt.lighter(Commons.Color.accent, 1.15) : Commons.Color.accent) : Util.alpha(root.fg, 0.03)
                border.width: canSend ? 0 : 1
                border.color: Util.alpha(root.fg, 0.08)

                PlainText {
                  id: sendLbl
                  anchors.centerIn: parent
                  text: root.t("send")
                  color: parent.canSend ? Commons.Color.background : root.dim
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                  font.bold: true
                }

                MouseArea {
                  id: sendMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: parent.canSend ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onContainsMouseChanged: root.setHover(sendBtn, containsMouse, root.t("tipSend"))
                  onClicked: {
                    root.tooltipShown = false
                    if (parent.canSend) root.sendDraft()
                  }
                }
              }
            }
          }

          // 8. ULTRA-SLIM FOOTER (Active sticky prompt pill on left + compact icon actions on right)
          Item {
            width: parent.width
            height: root.sp(22)

            // Active Sticky Prompt indicator pill (only shown when a sticky prompt is armed)
            Rectangle {
              id: activeStickyPill
              visible: root.stickyPrompt !== ""
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(Math.max(root.sp(60), parent.width - bottomRightActions.width - root.sp(8)), activeStickyRow.implicitWidth + root.sp(10))
              height: root.sp(20)
              radius: root.sp(5)
              color: Util.alpha(Commons.Color.accent, 0.14)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.45)
              clip: true

              Row {
                id: activeStickyRow
                anchors.centerIn: parent
                spacing: root.sp(4)

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "📌"
                  font.family: root.face
                  font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                }

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.min(implicitWidth, Math.max(root.sp(24), activeStickyPill.width - root.sp(34)))
                  text: root.stickyPrompt
                  color: Commons.Color.accent
                  font.family: root.face
                  font.pixelSize: Math.max(9, root.fs(Style.font.caption) - 1)
                  font.bold: true
                  elide: Text.ElideRight
                }

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "×"
                  color: stickyClrMouse.containsMouse ? Commons.Color.urgent : root.dim
                  font.family: root.face
                  font.pixelSize: root.fs(Style.font.caption)
                  font.bold: true
                  MouseArea {
                    id: stickyClrMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setStickyPrompt("")
                  }
                }
              }

              MouseArea {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(0, parent.width - root.sp(18))
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: root.setHover(activeStickyPill, containsMouse, root.t("tipStickyPill"))
                onClicked: {
                  root.promptsDrawerOpen = !root.promptsDrawerOpen
                  if (root.promptsDrawerOpen) {
                    root.modelPickerOpen = false
                    root.historyDrawerOpen = false
                    root.screenshotsDrawerOpen = false
                  }
                }
              }
            }

            Row {
              id: bottomRightActions
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: root.sp(4)

              // Sticky & Saved Prompts drawer button (1-click stick if draft has text, else opens drawer)
              NavButton {
                icon: "📌"
                label: root.stickyPrompt !== "" ? "" : (root.customPrompts.length > 0 ? String(root.customPrompts.length) : "")
                tip: root.t("tipStickyBtn")
                active: root.promptsDrawerOpen || root.stickyPrompt !== ""
                customColor: Commons.Color.accent
                onPressed: {
                  var d = String(root.draft || "").replace(/^\s+|\s+$/g, "")
                  if (d.length > 0 && !root.promptsDrawerOpen) {
                    root.setStickyPrompt(d)
                    root.draft = ""
                  } else {
                    root.promptsDrawerOpen = !root.promptsDrawerOpen
                    if (root.promptsDrawerOpen) {
                      root.modelPickerOpen = false
                      root.historyDrawerOpen = false
                      root.screenshotsDrawerOpen = false
                    }
                  }
                }
              }

              // Terminal CLI Agent handoff icon button
              Rectangle {
                id: cliIconBtn
                visible: root.imagePath !== ""
                width: root.sp(22)
                height: root.sp(21)
                radius: root.sp(5)
                color: cliIconMouse.containsMouse
                  ? root.surfaceHover
                  : (root.systemDebug ? Util.alpha(Commons.Color.urgent, 0.14) : "transparent")
                border.width: (cliIconMouse.containsMouse || root.systemDebug) ? 1 : 0
                border.color: cliIconMouse.containsMouse
                  ? (root.systemDebug ? Commons.Color.urgent : Commons.Color.accent)
                  : Util.alpha(Commons.Color.urgent, 0.65)

                Behavior on color { ColorAnimation { duration: Style.duration(120) } }
                Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }

                Canvas {
                  id: cliLogoCanvas
                  anchors.centerIn: parent
                  width: root.sp(13)
                  height: root.sp(11)
                  property color strokeColor: root.systemDebug
                    ? Commons.Color.urgent
                    : (cliIconMouse.containsMouse ? Commons.Color.accent : root.dim)
                  onStrokeColorChanged: requestPaint()
                  onWidthChanged: requestPaint()
                  onHeightChanged: requestPaint()
                  onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = strokeColor
                    ctx.lineWidth = Math.max(1.2, width * 0.1)
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    var pad = 1.0
                    var rw = width - pad * 2
                    var rh = height - pad * 2
                    var r = Math.min(2.4, rh * 0.25)
                    ctx.beginPath()
                    ctx.moveTo(pad + r, pad)
                    ctx.lineTo(pad + rw - r, pad)
                    ctx.quadraticCurveTo(pad + rw, pad, pad + rw, pad + r)
                    ctx.lineTo(pad + rw, pad + rh - r)
                    ctx.quadraticCurveTo(pad + rw, pad + rh, pad + rw - r, pad + rh)
                    ctx.lineTo(pad + r, pad + rh)
                    ctx.quadraticCurveTo(pad, pad + rh, pad, pad + rh - r)
                    ctx.lineTo(pad, pad + r)
                    ctx.quadraticCurveTo(pad, pad, pad + r, pad)
                    ctx.closePath()
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(width * 0.26, height * 0.34)
                    ctx.lineTo(width * 0.46, height * 0.52)
                    ctx.lineTo(width * 0.26, height * 0.70)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(width * 0.54, height * 0.68)
                    ctx.lineTo(width * 0.76, height * 0.68)
                    ctx.stroke()
                  }
                }

                MouseArea {
                  id: cliIconMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: root.setHover(cliIconBtn, containsMouse, root.systemDebug ? root.t("tipFixCli") : root.t("tipCli"))
                  onClicked: {
                    root.tooltipShown = false
                    root.openTerminal()
                  }
                }
              }

              NavButton {
                visible: root.answer !== "" || root.chatHistory.length > 0
                icon: ""
                label: root.copiedChatFeedback
                  ? root.t("copied")
                  : (root.selectedTurns.length > 0
                      ? (root.t("copySelected") + " · " + root.selectedTurns.length)
                      : root.t("copyChat"))
                tip: root.t("tipCopyChat")
                active: root.copiedChatFeedback || root.selectedTurns.length > 0
                customColor: root.copiedChatFeedback ? root.colSuccess : Commons.Color.accent
                onPressed: root.copyFullChat()
              }

              NavButton {
                icon: ""
                label: root.t("historyBtn") + (root.sessionHistory.length > 0 ? (" · " + root.sessionHistory.length) : "")
                tip: root.t("tipHistory")
                active: root.historyDrawerOpen
                customColor: Commons.Color.accent
                onPressed: {
                  root.historyDrawerOpen = !root.historyDrawerOpen
                  if (root.historyDrawerOpen) {
                    root.modelPickerOpen = false
                    root.screenshotsDrawerOpen = false
                    root.promptsDrawerOpen = false
                  }
                }
              }
            }
          }
        }

        // 9. FLOATING HOVER TOOLTIP
        Rectangle {
          id: tooltipBox
          z: 100
          x: root.tooltipX
          y: root.tooltipY
          implicitWidth: Math.min(mainCard.width - root.sp(16), tooltipLabel.implicitWidth + root.sp(14))
          implicitHeight: tooltipLabel.implicitHeight + root.sp(8)
          radius: root.sp(6)
          color: Util.alpha(Commons.Color.tooltip.background, 0.97)
          border.width: 1
          border.color: Commons.Color.tooltip.border
          visible: opacity > 0.01
          opacity: root.tooltipShown && root.hoverTip !== "" ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }

          PlainText {
            id: tooltipLabel
            anchors.centerIn: parent
            width: Math.min(implicitWidth, mainCard.width - root.sp(30))
            text: root.hoverTip
            color: Commons.Color.tooltip.text
            font.family: root.face
            font.pixelSize: root.fs(Style.font.caption)
            elide: Text.ElideRight
          }
        }
      }
    }
  }

  // STEALTH MODE CHECK-CARD POPUP (shows answer + Open Main HUD button + X to dismiss)
  PanelWindow {
    id: stealthWin
    visible: root.stealthPopupOpen && !root.windowOpen
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aeye-stealth"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Region {
      id: stealthMask
      item: root.stealthPopupOpen && !root.windowOpen ? stealthCard : null
    }
    mask: stealthMask

    Item {
      anchors.fill: parent

      Rectangle {
        id: stealthCard
        width: Math.min(parent.width - Style.space(32), Style.space(420))
        height: Math.min(Style.space(340), stealthHeader.height + Style.space(20) + Math.min(Style.space(210), stealthText.implicitHeight + Style.space(12)) + stealthFooter.height + root.pad * 2)
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.bottomMargin: Style.space(18)
        anchors.rightMargin: Style.space(16)
        radius: root.radius
        color: Util.alpha(root.bg, 0.97)
        border.width: 1.5
        border.color: root.stealthPopupError ? Commons.Color.urgent : root.colSuccess
        clip: true

        // Top header: checkmark + logo + model + X close button
        Item {
          id: stealthHeader
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.topMargin: Style.space(12)
          anchors.leftMargin: Style.space(14)
          anchors.rightMargin: Style.space(12)
          height: Style.space(28)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(7)

            Rectangle {
              width: Style.space(20)
              height: Style.space(20)
              radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: Util.alpha(root.stealthPopupError ? Commons.Color.urgent : root.colSuccess, 0.2)
              border.width: 1
              border.color: root.stealthPopupError ? Commons.Color.urgent : root.colSuccess
              PlainText {
                anchors.centerIn: parent
                text: root.stealthPopupError ? "!" : "✓"
                color: root.stealthPopupError ? Commons.Color.urgent : root.colSuccess
                font.family: root.face
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }

            EyeMark {
              width: Style.space(18)
              height: Style.space(18)
              anchors.verticalCenter: parent.verticalCenter
              color: root.fg
              accentColor: Commons.Color.accent
              readyColor: root.colSuccess
              active: true
            }

            Row {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 0

              PlainText {
                text: "A"
                color: Commons.Color.accent
                font.family: root.face
                font.pixelSize: Style.font.body
                font.bold: true
              }

              PlainText {
                text: "eye"
                color: root.fg
                font.family: root.face
                font.pixelSize: Style.font.body
                font.bold: true
              }
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              text: "· " + root.modelLabel
              color: root.dim
              font.family: root.face
              font.pixelSize: Style.font.caption
            }
          }

          Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(24)
            height: Style.space(24)
            radius: Style.space(6)
            color: stealthCloseMouse.containsMouse ? Util.alpha(Commons.Color.urgent, 0.22) : root.surface
            border.width: 1
            border.color: stealthCloseMouse.containsMouse ? Commons.Color.urgent : root.line

            PlainText {
              anchors.centerIn: parent
              text: "✕"
              color: stealthCloseMouse.containsMouse ? Commons.Color.urgent : root.fg
              font.family: root.face
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            MouseArea {
              id: stealthCloseMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.stealthPopupOpen = false
            }
          }
        }

        // Scrollable answer body
        Flickable {
          id: stealthScroll
          anchors.top: stealthHeader.bottom
          anchors.topMargin: Style.space(10)
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(14)
          anchors.rightMargin: Style.space(14)
          anchors.bottom: stealthFooter.top
          anchors.bottomMargin: Style.space(10)
          contentWidth: width
          contentHeight: stealthText.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: false

          WheelHandler {
            id: stealthWheel
            enabled: stealthScroll.contentHeight > stealthScroll.height + 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
              var maxY = Math.max(0, stealthScroll.contentHeight - stealthScroll.height)
              if (maxY <= 0) {
                event.accepted = false
                return
              }
              var dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : (event.angleDelta.y * 0.55)
              if (dy === 0) {
                event.accepted = false
                return
              }
              stealthScroll.contentY = Math.max(0, Math.min(maxY, stealthScroll.contentY - dy))
              event.accepted = true
            }
          }

          TextEdit {
            id: stealthText
            width: stealthScroll.width
            text: root.formatInlineHtml(root.stealthPopupAnswer).replace(/\n/g, "<br/>")
            textFormat: TextEdit.RichText
            readOnly: true
            selectByMouse: true
            color: root.bodyText
            selectionColor: Commons.Color.accent
            selectedTextColor: Commons.Color.background
            font.family: root.face
            font.pixelSize: Style.font.body
            wrapMode: TextEdit.WordWrap
            Keys.onPressed: function(event) { root.handleTextEditKey(event, stealthText, false) }
          }
        }

        // Footer: Open Main HUD + Copy
        Row {
          id: stealthFooter
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: Style.space(12)
          height: Style.space(30)
          spacing: Style.space(8)

          Rectangle {
            width: parent.width - stealthCopyBtn.width - Style.space(8)
            height: parent.height
            radius: Style.space(7)
            color: stealthOpenMouse.containsMouse ? Qt.lighter(Commons.Color.accent, 1.1) : Commons.Color.accent

            PlainText {
              anchors.centerIn: parent
              text: "◫  " + root.t("openMainHud")
              color: Commons.Color.background
              font.family: root.face
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            MouseArea {
              id: stealthOpenMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.stealthPopupOpen = false
                root.showWindow()
              }
            }
          }

          Rectangle {
            id: stealthCopyBtn
            width: stealthCopyLbl.implicitWidth + Style.space(20)
            height: parent.height
            radius: Style.space(7)
            color: stealthCopyMouse.containsMouse ? root.surfaceHover : root.surface
            border.width: 1
            border.color: root.copiedFeedback ? root.colSuccess : root.line

            PlainText {
              id: stealthCopyLbl
              anchors.centerIn: parent
              text: root.copiedFeedback ? ("✓ " + root.t("copied")) : ("⎘ " + root.t("copy"))
              color: root.copiedFeedback ? root.colSuccess : root.fg
              font.family: root.face
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            MouseArea {
              id: stealthCopyMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (!root.copyRawText(root.stealthPopupAnswer)) return
                root.copiedFeedback = true
                copyResetTimer.restart()
              }
            }
          }
        }
      }
    }
  }
}
