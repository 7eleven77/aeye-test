<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="wordmark-dark.svg?v=4" />
    <source media="(prefers-color-scheme: light)" srcset="wordmark-light.svg?v=4" />
    <img src="wordmark-dark.svg?v=4" width="180" alt="Aeye" />
  </picture>
</p>

<p align="center">
  An <em>A</em>eye screenshotter for <a href="https://omarchy.org">Omarchy</a>.<br />
  Snap anything on screen, point, and ask.
</p>

<p align="center">
  <img src="docs/media/hero.png" width="720" alt="Aeye running natively in Omarchy" />
</p>

- **Paid CLI, API, or Local** — Uses your existing Omarchy AI-agent subscriptions (`agy`, `claude`, `grok`, `codex`, `qwen`, `opencode`), your own API keys, or any local vision endpoint.
- **Customize with `aeye.md`** — Link one Markdown file to set your own rules, tone, and output format.
- **Built for instant work:**
  - **Color palettes** — Snap any site or app to extract exact hex palettes, tokens, or CSS.
  - **Instant image prompts** — Point at any visual reference and get a ready-to-paste prompt.
  - **Instant facts** — Highlight anything on screen (charts, photos, UI, errors) for a direct answer.
  - **Instant image-generator & code workflows** — Iterate on references, generate prompts/variations, or hand screen bugs straight to your CLI agent.
- **Fast & native** — Draw arrows or crop inline, edit in Omasnap before or after asking, float or tile in Hyprland, and close with `Esc` or `Super+Q`.

## Install

```sh
omarchy plugin add https://github.com/7eleven77/Aeye.git --enable
```

Right-click the eye icon in your bar to capture. Left-click to open settings.

Update anytime:

```sh
omarchy plugin update io.github.7eleven77.aeye
```

Optional global shortcut in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + SHIFT + PRINT", "Aeye", os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.7eleven77.aeye/bin/aeye capture")
```

---

## Go deeper

<details>
<summary>Why it saves time &amp; screenshots</summary>

Normally, asking AI about something on your screen means: capture → save file → switch to browser → upload → explain what to look at → switch back. Aeye collapses that into **one shortcut**.

- **Connected to your Omarchy AI-agent paid subscriptions:** Aeye automatically picks up the CLI agents you already pay for and stay signed into in Omarchy (`agy`, `claude`, `grok`, `codex`, `qwen`, `opencode`). No second subscription, no extra API bills unless you choose `API` or `Local`.
- **Point instead of typing paragraphs:** Draw a quick arrow or box on the screenshot and ask *"what's this?"* or *"match these colors"*.
- **Edit after the AI answers:** Forgot to redact something or want to circle a different part? Click `Edit` (Omasnap) or `Crop` right after a reply — Aeye keeps the conversation and re-analyzes the updated shot in place.
- **Never breaks your desktop flow:** Float over your workspace, snap into `Tile L` / `Tile R` beside your editor, copy any selection with `Ctrl+C`, or hand the full thread straight to `omarchy-agent` in a terminal with `>_`.

**Instant chart & dashboard diagnosis (`xAI · Grok 4.7` + inline `Tab` suggestions):**

<p align="center">
  <img src="docs/media/dashboard.png" width="520" alt="Aeye analyzing a production observability latency spike with Grok 4.7" />
</p>

**Multi-turn `SYSDEBUG` with in-chat follow-up screenshots & copyable commands:**

<p align="center">
  <img src="docs/media/sysdebug.png" width="720" alt="Aeye multi-turn System Debug session with attached follow-up screenshot and bash commands" />
</p>

**Control Hub — switch models, `CLI` paid subscriptions vs. `API`, Auto-Analyze & Options:**

<p align="center">
  <img src="docs/media/hub.png" width="720" alt="Aeye Control Hub showing model cards, CLI/API badges, Auto-Analyze toggle, and Options" />
</p>

</details>

<details>
<summary>Shortcuts &amp; HUD controls</summary>

| Action | How |
|---|---|
| **Capture screenshot** | Right-click bar eye · or <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>Print</kbd> |
| **Open Control Hub** | Left-click bar eye (Main Hub & `⚙ Options`) |
| **Zoom, draw, pan & crop** | `-` `100%` `+`, `Arrow`, `Box`, `Crop`, `Undo` above preview · right-drag or `Pan` to move · `Crop` auto-applies on Send |
| **Edit or redact in Omasnap** | Click `Edit` top-right before or after an AI reply to annotate/blur in Omasnap (`Ctrl+S`, `Enter`, `Ctrl+C`) and re-analyze in place |
| **Attach another screenshot** | Click the eye icon on the right side of the chat input bar |
| **Switch model inline** | Click the model pill (`Provider · Model ▾`) top-left (right-click to cycle) |
| **Move / tile / fullscreen** | Click `◧` (`Bottom`, `Top`, `Corner`, `Tile L`, `Tile R`) or `□` (Fullscreen) top-right |
| **Copy text or replies** | Highlight any chat text + <kbd>Ctrl</kbd>+<kbd>C</kbd> · `Copy` on replies/code blocks · `Select` + `Copy Chat` / `Copy Selected` |
| **Hand off to CLI agent** | Click `>_` below the input bar to open `omarchy-agent` with full thread context |
| **Session history** | Click `History · N` below the input bar to reopen any of the last 12 threads |
| **Export answer** | Click `Save` on any answer card (`.md`, `.pdf`, `.txt`, `.html`, `.json`) |
| **Close Aeye** | <kbd>Esc</kbd>, <kbd>Super</kbd>+<kbd>Q</kbd>, or <kbd>Super</kbd>+<kbd>W</kbd> (closes Aeye without touching windows behind it) |

</details>

<details>
<summary>Providers, models &amp; Paid CLI vs. API / Local</summary>

Aeye detects your installed Omarchy AI-agent subscriptions automatically and lets you toggle `CLI` vs. direct `API` per provider or per model card. Click `+ Add` in the Control Hub to discover vision models live:

| Provider | Paid CLI subscription | Direct API / Local |
|---|---|---|
| **Google Gemini** | `agy` | `GEMINI_API_KEY` or manual key |
| **Anthropic Claude** | `agy` / `claude` | `ANTHROPIC_API_KEY` or manual key |
| **xAI Grok** | `grok` | `XAI_API_KEY` or manual key |
| **OpenAI** | `codex` | `OPENAI_API_KEY` or manual key |
| **Qwen / OpenCode** | `qwen` / `opencode` | API key |
| **Local / Custom** | — | Any OpenAI-compatible vision endpoint (`http://host:port/v1`) + optional bearer key |

</details>

<details>
<summary>Customize aeye.md, power features, security &amp; development</summary>

**Customize `aeye.md` & workflows:**
- Open `⚙ Options → AI Context & .md` to write a quick instruction note or link a Markdown file (e.g. `~/Documents/aeye.md`), editable directly in `$EDITOR`.
- Use it to turn Aeye into your own specialist — for example: always return hex/OKLCH color palettes on design shots, output structured image-generation prompts (subject, lighting, lens, style), give 2-line fact checks, or format terminal fixes cleanly.
- **Pinned Prompts:** Type any recurring prompt in the HUD and click `+ Pin` for a 1-click chip (right-click to remove).
- **Auto-Analyze & Smart handoff:** Analyze immediately on capture or wait for your prompt; use a fast model on turn 1 and hand off automatically to your strongest model on follow-ups.
- **CLI Agent Memory & System Debug (both opt-in, off by default):** Optionally read curated `MEMORY.md` / `CLAUDE.md` / `GEMINI.md` read-only, or attach a bounded (~8 KB) unprivileged system diagnostics snapshot when debugging.
- **Omarchy 4.5 / 4.6+ ready:** Full Qt 6.12 compatibility, horizontal & vertical bar support, live theme sync, and native Hyprland `exclusiveZone` tiling.

**Security & privacy:**
- **Isolated `0700` runtime sandbox:** Each request copies only `shot.png` (and `sysdebug.txt` if enabled) into a private `0700` dir under `$XDG_RUNTIME_DIR/aeye` — models never execute inside `$HOME`.
- **Key storage & redaction:** Manual keys are stored with `chmod 600` in `~/.config/omarchy/aeye-keys.json`. Secrets (`sk-*`, `xai-*`, `AIza*`, `Bearer *`) are redacted from previews, and `.md` loading blocks sensitive paths (`.ssh`, `.gnupg`, `.env`, `aeye-keys.json`).

**Local development & verification:**

```sh
# Link local checkout
ln -sfn "$PWD" "$HOME/.config/omarchy/plugins/io.github.7eleven77.aeye"
omarchy plugin enable io.github.7eleven77.aeye
omarchy-shell shell rescanPlugins

# Validate & run offline test suite
omarchy plugin validate "$PWD"
qmllint -I "$OMARCHY_PATH/shell" "$PWD"/*.qml
./tests/smoke.sh

# Uninstall
omarchy plugin remove io.github.7eleven77.aeye
rm -f ~/.config/omarchy/aeye.json ~/.config/omarchy/aeye-keys.json
```

</details>

---

MIT — see [LICENSE](LICENSE).
