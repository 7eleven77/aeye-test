import QtQuick
import QtTest

Item {
    id: harness
    width: 640
    height: 480

    // --- 1. Hidden message actions + saveTargetTurn isolation ---
    property int revealedActionsTurn: -2
    property int saveTargetTurn: -2
    property bool saveDrawerOpen: false
    property var selectedTurns: []

    function toggleMessageActions(turnId) {
        revealedActionsTurn = (revealedActionsTurn === turnId) ? -2 : turnId
    }
    function openSaveDrawer(turnId) {
        if (saveDrawerOpen && saveTargetTurn !== turnId) {
            saveTargetTurn = turnId
            return
        }
        saveDrawerOpen = !saveDrawerOpen
        saveTargetTurn = saveDrawerOpen ? turnId : -2
    }

    Rectangle {
        id: pastCard
        x: 10; y: 10; width: 300; height: pastCol.implicitHeight + 12
        readonly property bool actionsShown: harness.revealedActionsTurn === 0 || (harness.saveDrawerOpen && harness.saveTargetTurn === 0)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: harness.toggleMessageActions(0)
        }

        Column {
            id: pastCol
            x: 8; y: 6; width: parent.width - 16; spacing: 4
            Item {
                width: parent.width; height: 18
                Text { text: "Past Turn" }
            }
            TextEdit {
                id: pastEdit
                width: parent.width; height: 42
                text: "<p>Past assistant response body text for drag and click.</p>"
                textFormat: TextEdit.RichText
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.WordWrap
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: if (pastEdit.selectedText.length === 0) harness.toggleMessageActions(0)
                }
            }
            Item {
                id: pastActionsBar
                width: parent.width
                height: pastCard.actionsShown ? 22 : 0
                visible: height > 0
                Rectangle {
                    id: pastSaveBtn
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 44; height: 18
                    visible: pastCard.actionsShown
                    MouseArea {
                        anchors.fill: parent
                        onClicked: harness.openSaveDrawer(0)
                    }
                }
            }
        }
    }

    Rectangle {
        id: curCard
        x: 10; y: 120; width: 300; height: curCol.implicitHeight + 12
        readonly property bool actionsShown: harness.revealedActionsTurn === 999999 || (harness.saveDrawerOpen && harness.saveTargetTurn === 999999)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: harness.toggleMessageActions(999999)
        }

        Column {
            id: curCol
            x: 8; y: 6; width: parent.width - 16; spacing: 4
            Item {
                width: parent.width; height: 18
                Text { text: "Current Turn" }
            }
            TextEdit {
                id: curEdit
                width: parent.width; height: 42
                text: "<p>Current answer body text for click reveal.</p>"
                textFormat: TextEdit.RichText
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.WordWrap
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: if (curEdit.selectedText.length === 0) harness.toggleMessageActions(999999)
                }
            }
            Item {
                id: curActionsBar
                width: parent.width
                height: curCard.actionsShown ? 22 : 0
                visible: height > 0
                Rectangle {
                    id: curSaveBtn
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 44; height: 18
                    visible: curCard.actionsShown
                    MouseArea {
                        anchors.fill: parent
                        onClicked: harness.openSaveDrawer(999999)
                    }
                }
            }
        }
    }

    // --- 2. Inline gray ghost suggestions + Sticky prompt priority ---
    property string draft: ""
    property var aiPrompts: []
    property var customPrompts: ["Summarize", "Explain code"]
    property string stickyPrompt: ""
    property int suggestionIdx: 0
    property string lastSent: ""

    readonly property var inlineSuggestions: {
        var out = []
        for (var i = 0; i < aiPrompts.length; i++) out.push(aiPrompts[i])
        for (var j = 0; j < customPrompts.length; j++) {
            if (customPrompts[j] !== stickyPrompt && out.indexOf(customPrompts[j]) < 0) out.push(customPrompts[j])
        }
        return out
    }
    readonly property bool showingStickyPlaceholder: aiPrompts.length === 0 && stickyPrompt !== ""
    readonly property string activeGhostSuggestion: inlineSuggestions.length === 0 ? "" : inlineSuggestions[((suggestionIdx % inlineSuggestions.length) + inlineSuggestions.length) % inlineSuggestions.length]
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
        return (typed.length > 0 && full.length > typed.length) ? full.substring(typed.length) : ""
    }
    function acceptGhostSuggestion() {
        var full = matchingGhostCompletion
        if (full.length === 0) return false
        draft = full
        draftInput.text = full
        draftInput.cursorPosition = full.length
        return true
    }
    function cycleSuggestion(dir) {
        if (inlineSuggestions.length <= 1) return
        suggestionIdx = (suggestionIdx + (dir < 0 ? -1 : 1) + inlineSuggestions.length) % inlineSuggestions.length
    }
    function sendDraft() {
        var q = draft.trim()
        var sticky = stickyPrompt.trim()
        if (q.length === 0) {
            if (aiPrompts.length > 0 && activeGhostSuggestion.length > 0) q = activeGhostSuggestion
            else if (sticky.length > 0) q = sticky
            else if (activeGhostSuggestion.length > 0) q = activeGhostSuggestion
        }
        if (q.length > 0 && sticky.length > 0 && q.toLowerCase() !== sticky.toLowerCase() && q.toLowerCase().indexOf(sticky.toLowerCase()) !== 0) {
            q = sticky + "\n" + q
        }
        lastSent = q
        draft = ""
        draftInput.text = ""
    }

    Rectangle {
        id: inputBox
        x: 10; y: 220; width: 320; height: 32
        Text {
            id: emptyGhost
            anchors.fill: parent
            visible: draftInput.text.length === 0
            text: harness.showingStickyPlaceholder
                ? ("📌 " + harness.stickyPrompt)
                : (harness.activeGhostSuggestion !== "" ? harness.activeGhostSuggestion : "Ask…")
        }
        Text {
            id: suffixGhost
            readonly property real typedEndX: draftInput.text.length > 0 ? Math.ceil(draftInput.contentWidth) : 0
            anchors.left: draftInput.left
            anchors.leftMargin: typedEndX
            visible: draftInput.text.length > 0 && harness.matchingGhostSuffix !== "" && draftInput.contentWidth < draftInput.width
            text: harness.matchingGhostSuffix
        }
        TextInput {
            id: draftInput
            anchors.fill: parent
            text: harness.draft
            onTextEdited: harness.draft = text
            onAccepted: harness.sendDraft()
            Keys.onTabPressed: function(event) {
                harness.acceptGhostSuggestion()
                event.accepted = true
            }
            Keys.onUpPressed: function(event) {
                if (draftInput.text.length === 0 && !harness.showingStickyPlaceholder && harness.inlineSuggestions.length > 1) {
                    harness.cycleSuggestion(-1)
                    event.accepted = true
                }
            }
            Keys.onDownPressed: function(event) {
                if (draftInput.text.length === 0 && !harness.showingStickyPlaceholder && harness.inlineSuggestions.length > 1) {
                    harness.cycleSuggestion(1)
                    event.accepted = true
                }
            }
            Keys.onRightPressed: function(event) {
                if (draftInput.cursorPosition === draftInput.text.length && (harness.matchingGhostSuffix !== "" || (draftInput.text.length === 0 && !harness.showingStickyPlaceholder && harness.activeGhostSuggestion !== ""))) {
                    if (harness.acceptGhostSuggestion()) event.accepted = true
                }
            }
        }
    }

    // --- 3. Provider tab always-visible × (no hover jitter / vanish) ---
    property var hiddenProviders: []
    function hideProv(v) { hiddenProviders = hiddenProviders.concat([v]) }
    Rectangle {
        id: provTab
        x: 340; y: 20; width: provRow.implicitWidth + 10; height: 22
        Row {
            id: provRow
            anchors.centerIn: parent
            spacing: 4
            Text { text: "Anthropic" }
            Text { id: provX; text: "×" }
        }
        MouseArea {
            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: provRm.left
            hoverEnabled: true
        }
        Item {
            id: provRm
            anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 14
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: harness.hideProv("anthropic")
            }
        }
    }

    TestCase {
        name: "HudInteractions"
        when: windowShown

        function test_1_hidden_actions_reveal_and_drag_select() {
            compare(pastCard.actionsShown, false)
            compare(curCard.actionsShown, false)

            // Click directly on TextEdit body reveals actions (single toggle, no double-toggle)
            mouseClick(curEdit, 40, 12)
            compare(curCard.actionsShown, true)
            compare(pastCard.actionsShown, false)

            // Clicking again hides actions
            mouseClick(curEdit, 40, 12)
            compare(curCard.actionsShown, false)

            // Drag-selecting text selects text WITHOUT revealing actions
            mouseDrag(curEdit, 10, 12, 80, 0)
            verify(curEdit.selectedText.length > 0)
            compare(curCard.actionsShown, false)
        }

        function test_2_save_drawer_turn_isolation() {
            harness.revealedActionsTurn = -2
            harness.saveDrawerOpen = false
            harness.saveTargetTurn = -2

            // Reveal past turn #0 and click its Save button inside bottom actionsBar
            mouseClick(pastEdit, 30, 12)
            compare(pastCard.actionsShown, true)
            compare(curCard.actionsShown, false)
            verify(pastActionsBar.height > 0)
            pastCol.forceLayout()
            wait(20)
            mouseClick(pastSaveBtn, 10, 8)
            compare(harness.saveDrawerOpen, true)
            compare(harness.saveTargetTurn, 0)
            // Current answerCard must NOT pop open when saving a past turn!
            compare(pastCard.actionsShown, true)
            compare(curCard.actionsShown, false)
        }

        function test_3_ghost_suggestions_tab_right_arrows_and_sticky() {
            harness.stickyPrompt = ""
            harness.aiPrompts = []
            harness.suggestionIdx = 0
            harness.draft = ""
            draftInput.text = ""
            draftInput.forceActiveFocus()

            // Down cycles empty ghost suggestion
            compare(emptyGhost.text, "Summarize")
            keyClick(Qt.Key_Down)
            compare(emptyGhost.text, "Explain code")

            // Right arrow accepts empty ghost suggestion
            keyClick(Qt.Key_Right)
            compare(harness.draft, "Explain code")
            compare(draftInput.activeFocus, true)

            // Clear and type prefix -> suffixGhost appears aligned via positionToRectangle
            harness.draft = ""
            draftInput.text = ""
            keyClick(Qt.Key_E)
            keyClick(Qt.Key_X)
            compare(harness.matchingGhostSuffix, "plain code")
            compare(suffixGhost.visible, true)
            verify(suffixGhost.typedEndX > 0)

            // Tab accepts suffix and keeps focus
            keyClick(Qt.Key_Tab)
            compare(harness.draft, "Explain code")
            compare(draftInput.activeFocus, true)

            // Tab when unmatched still keeps focus in draftInput
            harness.draft = "zzzz"
            draftInput.text = "zzzz"
            keyClick(Qt.Key_Tab)
            compare(draftInput.activeFocus, true)

            // Sticky prompt on Turn 1 (no aiPrompts) owns empty ghost text AND Enter
            harness.draft = ""
            draftInput.text = ""
            harness.stickyPrompt = "Reply in 1 line"
            compare(harness.showingStickyPlaceholder, true)
            compare(emptyGhost.text, "📌 Reply in 1 line")
            keyClick(Qt.Key_Return)
            compare(harness.lastSent, "Reply in 1 line")

            // After Turn 1 completes with aiPrompts, empty ghost shows AI follow-up AND Enter sends sticky + follow-up!
            harness.aiPrompts = ["Show full diff", "Check performance"]
            harness.suggestionIdx = 0
            compare(harness.showingStickyPlaceholder, false)
            compare(emptyGhost.text, "Show full diff")
            keyClick(Qt.Key_Return)
            compare(harness.lastSent, "Reply in 1 line\nShow full diff")
        }

        function test_4_provider_tab_remove_no_jitter() {
            var wBefore = provTab.width
            mouseMove(provTab, 12, 10)
            compare(provTab.width, wBefore)
            mouseClick(provTab, provTab.width - 5, 10)
            compare(harness.hiddenProviders.length, 1)
            compare(harness.hiddenProviders[0], "anthropic")
        }
    }
}
