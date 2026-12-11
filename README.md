<picture>
  <source media="(prefers-color-scheme: dark)" srcset="wordmark-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="wordmark-light.svg">
  <img src="wordmark-dark.svg" width="230" alt="Aeye">
</picture>

# Screenshot. Point. Ask.

Aeye is an AI screenshot tool built into [Omarchy](https://omarchy.org). Capture a region, draw an arrow to the part you mean, and ask about it from a chat panel in Hyprland. You can use a supported CLI, a provider API key, or a local vision endpoint.

[Install](#install) · [Quick start](#quick-start) · [Choose a model](#model-setup) · [Data and privacy](#data-and-privacy) · [Development](#development)

<img src="docs/media/hero.png" width="920" alt="Aeye screenshot and chat panel running in Omarchy">

## Install

### Marketplace release

Run this on Omarchy, or install Aeye from the Marketplace. The [release repository](https://github.com/7eleven77/Aeye) is the source for Marketplace updates.

```sh
omarchy plugin add https://github.com/7eleven77/Aeye.git --enable
```

### Test build

This repository contains the test build. It shares the Marketplace plugin ID, settings and shortcuts, so use one build at a time. If you already have Aeye installed, remove the plugin before switching. The remove command below leaves the Aeye settings files in place.

```sh
omarchy plugin remove io.github.7eleven77.aeye
omarchy plugin add https://github.com/7eleven77/aeye-test.git --enable
```

Update the installed build with `omarchy plugin update io.github.7eleven77.aeye`. To return to the Marketplace release, remove the test build and run the Marketplace install command above.

## Quick start

1. **Left-click the eye** in the top bar to open the Control Hub and select a model.
2. **Right-click the eye** and drag to capture a region. Zoom in, point with an arrow or box, or crop to the area you want to share.
3. **Ask a question.** The capture stays above the scrolling conversation. Try “What is causing this error?” or “Give me the hex colors in this section.” Use **Tab** to complete a visible suggestion when one is available.

| When you want to… | Use… |
| --- | --- |
| Blur or pixelate part of a capture | **Edit** opens Omasnap before or after a reply. |
| Compare another screenshot in the same chat | The **eye** beside the message field attaches a new capture. |
| Reopen a saved capture or conversation | The **folder** opens recent captures. **History** reopens conversations. |
| Reuse a question or instruction | Open **Prompts** to insert a saved prompt into the draft or pin it for future requests. The active pin appears above the composer, and each reply records the prompt it used. |
| Switch models or change AI behavior | Pick a ready model from the HUD header. Use **Handoff** or **Reasoning** beside the composer, or turn either off from its notice in the conversation. |
| Keep the chat beside another window | The placement menu offers **Tile L**, **Tile R**, and floating placements. |
| Take an answer with you | Click the answer to reveal **Copy** and **Save**. Export to Markdown, PDF, plain text, HTML, or JSON. Use **`>_`** to hand the conversation to `omarchy-agent`. |
| Close the panel | Press **Esc**. |

<details>
<summary>Bind a global capture shortcut</summary>

Add this line to `~/.config/hypr/bindings.lua` on Omarchy:

```lua
o.bind("SUPER + SHIFT + PRINT", "Aeye", os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.7eleven77.aeye/bin/aeye capture")
```

</details>

## Model setup

Open the Control Hub and choose **CLI** or **API** for the provider or model you want to use. Aeye detects supported installed CLIs. API mode uses the provider's key. Supported models and authentication options vary by provider.

| Provider | CLI | API or endpoint |
| --- | --- | --- |
| Gemini | `agy` | `GEMINI_API_KEY` |
| Claude | `agy`, `claude` | `ANTHROPIC_API_KEY` |
| Grok | `grok` | `XAI_API_KEY` |
| OpenAI | `codex` | `OPENAI_API_KEY` |
| Qwen | `qwen` | `DASHSCOPE_API_KEY` |
| OpenCode | `opencode` | Configured in OpenCode |
| Local | | OpenAI-compatible vision endpoint, such as `http://localhost:11434/v1`, with an optional bearer key |

You can add keys in **Options** or supply them through the environment. Use **+ Add** to browse or add models. Turn on **Auto-Analyze** for an immediate first answer, or open **AI Context & .md** to link instructions from an `aeye.md` file.

<details>
<summary>See the Control Hub and an example chat</summary>

<img src="docs/media/hub.png" width="720" alt="Control Hub with model cards, authentication modes and Auto-Analyze">

<img src="docs/media/dashboard.png" width="720" alt="Aeye answering a question about a dashboard with a highlighted graph">

</details>

## Data and privacy

- Aeye saves captures under `Aeye` inside your configured Pictures directory. Set `AEYE_SCREENSHOT_DIR` to choose another folder. Capturing also copies the image to your Wayland clipboard.
- The selected CLI, API, or local endpoint receives the image and prompt when you send a request. Follow-ups can include conversation context. Leave **Auto-Analyze** off to review or redact a capture before sending.
- **CLI Agent Memory** and **System Debug** are opt-in. They can add excerpts from agent instruction files or a bounded set of system diagnostics to a request.
- Aeye stages request files in a private runtime directory. Keys entered in the Control Hub are stored with file mode `0600` in `~/.config/omarchy/aeye-keys.json` by default. Recent chat history is kept in `aeye.json` and can be cleared from **History**.

## Development

On Omarchy, validate the checkout and run the offline smoke suite:

```sh
omarchy plugin validate "$PWD"
qmllint -I "$OMARCHY_PATH/shell" ./*.qml
./tests/smoke.sh
```

The smoke suite exercises shell commands with mocks. When the Qt 6 test runner is available, it also runs the standalone HUD interaction harness. To report a bug, include your Omarchy and Aeye versions, the affected feature, and steps to reproduce. [Open an issue](https://github.com/7eleven77/aeye-test/issues/new)

[MIT license](LICENSE) · Provider marks from [Lobe Icons](https://github.com/lobehub/lobe-icons)
