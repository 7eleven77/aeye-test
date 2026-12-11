#!/usr/bin/env bash
# Offline smoke & compliance test suite for Aeye (no live AI API calls).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

ok()   { printf '  ✓ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ✗ %s\n' "$1" >&2; FAIL=$((FAIL + 1)); }

echo "Running Aeye smoke tests in $ROOT"

# 1. Shell & Python syntax
bash -n "$ROOT/bin/aeye" && ok "bash -n bin/aeye" || fail "bash -n bin/aeye"
python3 -B -m py_compile "$ROOT/bin/vision_api.py" "$ROOT/bin/annotate.py" "$ROOT/bin/extract.py" "$ROOT/bin/stream_parser.py" "$ROOT/bin/export_file.py" "$ROOT/bin/list_models.py" \
  && ok "python3 py_compile bin/*.py" || fail "python3 py_compile bin/*.py"

# 2. Manifest & Omarchy plugin validator
jq -e '.schemaVersion == 1 and .id == "io.github.7eleven77.aeye" and (.kinds | length == 3)' "$ROOT/manifest.json" >/dev/null \
  && ok "manifest.json schema fields" || fail "manifest.json schema fields"

if command -v omarchy-plugin-validate >/dev/null 2>&1; then
  omarchy-plugin-validate "$ROOT" >/dev/null && ok "omarchy-plugin-validate PASS" || fail "omarchy-plugin-validate"
fi

# 3. Providers JSON contract
prov_json="$("$ROOT/bin/aeye" providers)"
printf '%s' "$prov_json" | jq -e '
  length >= 6
  and all(.[]; has("vendor") and has("label") and has("ready") and has("source"))
  and ([.[].vendor] | index("gemini") != null and index("anthropic") != null and index("xai") != null and index("openai") != null and index("qwen") != null and index("local") != null)
' >/dev/null \
  && ok "aeye providers JSON contract (core + qwen + local + auto-discovered agents)" || fail "aeye providers JSON contract"

# 4. extract.py unit tests (plain text + Grok JSON)
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

printf -- '- **Pro:** Leading dash preserved\n' >"$tmp_dir/plain.txt"
out_plain="$(python3 -B "$ROOT/bin/extract.py" text "$tmp_dir/plain.txt")"
[[ $out_plain == "- **Pro:** Leading dash preserved" ]] \
  && ok "extract.py plain text" || fail "extract.py plain text"

printf '{"result":"Grok ok"}\n' >"$tmp_dir/grok.json"
out_grok="$(python3 -B "$ROOT/bin/extract.py" grok "$tmp_dir/grok.json")"
[[ $out_grok == "Grok ok" ]] \
  && ok "extract.py grok JSON" || fail "extract.py grok JSON"

# 5. annotate.py unit test (arrow + box baking onto a synthetic PNG)
if command -v magick >/dev/null 2>&1; then
  magick -size 120x80 xc:black "$tmp_dir/test.png"
  python3 -B "$ROOT/bin/annotate.py" "$tmp_dir/test.png" '[{"kind":"arrow","x1":0.1,"y1":0.2,"x2":0.8,"y2":0.7},{"kind":"box","x1":0.2,"y1":0.2,"x2":0.6,"y2":0.6}]' \
    && ok "annotate.py arrow + box render" || fail "annotate.py arrow + box render"
fi
if [[ ! -f "$tmp_dir/test.png" ]]; then
  printf '\x89PNG\r\n\x1a\n' >"$tmp_dir/test.png"
fi

# 6. Markdown leading-dash clipboard copy test (regression test for wl-copy flag bug)
if command -v wl-copy >/dev/null 2>&1 && command -v wl-paste >/dev/null 2>&1 && [[ -n ${WAYLAND_DISPLAY:-} ]]; then
  prev_clip="$(wl-paste --type text/plain 2>/dev/null || true)"
  sample=$'- **Pro:** Smoke test bullet\n- **Con:** None'
  "$ROOT/bin/aeye" copy "$sample"
  got_clip="$(wl-paste --no-newline 2>/dev/null || true)"
  # Restore user's previous clipboard content if non-empty
  [[ -n $prev_clip ]] && printf '%s' "$prev_clip" | wl-copy >/dev/null 2>&1 || true
  [[ $got_clip == "$sample" ]] \
    && ok "aeye copy handles leading-dash Markdown" || fail "aeye copy leading-dash Markdown (got: $got_clip)"
fi

# 7. Universal file export (.txt, .md, .pdf with Unicode symbols, .html, .json, custom ext, system path guard)
export_payload='{"model":"Gemini Flash","prompt":"Fix this — error • æøå","reasoning":"∴ Looked at line 40 → `items.reduce`","answer":"# Fix\n\n- Use `items.data.reduce(...)` — not `items.reduce(...)`.\n- Norwegian test: æøåÆØÅ · “smart quotes” · ✦\n\n```ts\nconst total = items.data.reduce((s, i) => s + i.amount, 0);\n```"}'

for ext in txt md pdf html json log; do
  res="$("$ROOT/bin/aeye" export-file "$tmp_dir/sub/report.$ext" "$export_payload")"
  if [[ $res == OK$'\t'* && -s "$tmp_dir/sub/report.$ext" ]]; then
    ok "aeye export-file .$ext"
  else
    fail "aeye export-file .$ext (got: $res)"
  fi
done

if head -c 8 "$tmp_dir/sub/report.pdf" | grep -q '^%PDF-1.4'; then
  ok "export-file .pdf valid PDF-1.4 header + Unicode safe"
else
  fail "export-file .pdf invalid header"
fi

# 7b. PDF non-Latin warning + UTF-8 HTML sibling copy (A6)
cjk_payload='{"model":"Gemini Flash","prompt":"Translate","answer":"日本語テスト: こんにちは世界"}'
cjk_res="$("$ROOT/bin/aeye" export-file "$tmp_dir/sub/cjk.pdf" "$cjk_payload")"
if [[ $cjk_res == OK$'\t'*"$tmp_dir/sub/cjk.pdf"* && $cjk_res == *$'\nWARN\t'* && -s "$tmp_dir/sub/cjk.html" ]] \
  && grep -q '日本語テスト' "$tmp_dir/sub/cjk.html"; then
  ok "export-file .pdf non-Latin emits WARN + UTF-8 HTML sibling"
else
  fail "export-file .pdf non-Latin warning/fallback failed (got: $cjk_res)"
fi

if grep -q 's.indexOf("WARN\\t") === 0' "$ROOT/Panel.qml"; then
  ok "Panel.qml handles export WARN lines"
else
  fail "Panel.qml missing export WARN handler"
fi

guard_res="$("$ROOT/bin/aeye" export-file "/etc/aeye-smoke-should-fail.txt" "$export_payload")"
if [[ $guard_res == ERR$'\t'* ]]; then
  ok "export-file blocks protected system paths (/etc)"
else
  fail "export-file failed to block /etc (got: $guard_res)"
fi

# 8. Opt-in System Debug read-only snapshot safety & size bound
sysdbg_out="$(AEYE_CANARY_SECRET="DO_NOT_LEAK_9911" "$ROOT/bin/aeye" sysdebug-preview)"
sysdbg_bytes="${#sysdbg_out}"
if [[ $sysdbg_out == *"=== SYSTEM ==="* && $sysdbg_bytes -le 8200 && $sysdbg_out != *"DO_NOT_LEAK_9911"* ]]; then
  ok "sysdebug-preview bounded (${sysdbg_bytes}B), read-only, zero env leaks"
else
  fail "sysdebug-preview failed safety/bound check (${sysdbg_bytes}B)"
fi

# 8b. AI Context (.md + note) & sensitive file guard + live models discovery
ctx_md="$tmp_dir/context-smoke.md"
printf '# Smoke Context\nPrefer concise answers.\n' >"$ctx_md"
ctx_out="$("$ROOT/bin/aeye" context-preview "Custom note rule" "$ctx_md")"
if [[ $ctx_out == *"Custom note rule"* && $ctx_out == *"Prefer concise answers."* ]]; then
  ok "context-preview merges custom note and .md file"
else
  fail "context-preview failed to merge note and .md"
fi

ctx_guard="$("$ROOT/bin/aeye" context-preview "" "$HOME/.config/omarchy/aeye-keys.json")"
if [[ -z $ctx_guard ]]; then
  ok "context-preview blocks reading aeye-keys.json"
else
  fail "context-preview leaked aeye-keys.json"
fi

if "$ROOT/bin/aeye" models --lang en | jq -e '.gemini and .anthropic and .xai and .openai and .qwen and has("local") and (.gemini | length > 0) and (.xai | length > 0) and (.qwen | length > 0)' >/dev/null; then
  ok "aeye models catalog contract (core + qwen + local with hover details)"
else
  fail "aeye models catalog contract failed"
fi

amem_out="$("$ROOT/bin/aeye" memory-preview)"
amem_bytes="${#amem_out}"
if [[ $amem_bytes -le 4200 ]]; then
  ok "aeye memory-preview bounded (${amem_bytes}B), read-only"
else
  fail "aeye memory-preview exceeded 4KB bound (${amem_bytes}B)"
fi

# 9. QML compliance checks (PlainText, Style.duration, zero hardcoded UI chrome hex colors)
if grep -rnE '^\s*Text\s*\{' "$ROOT/Panel.qml" "$ROOT/BarWidget.qml" "$ROOT/Service.qml" >/dev/null; then
  fail "Bare Text {} found (must use PlainText)"
else
  ok "QML PlainText security compliance"
fi

if grep -rnE 'duration:\s*[1-9][0-9]*' "$ROOT/Panel.qml" "$ROOT/BarWidget.qml" "$ROOT/Service.qml" >/dev/null; then
  fail "Bare animation duration found (must wrap in Style.duration())"
else
  ok "QML Style.duration() motion compliance"
fi

if grep -rnE '#[0-9a-fA-F]{6}' "$ROOT/BarWidget.qml" "$ROOT/Service.qml" >/dev/null; then
  fail "Hardcoded hex color found in BarWidget.qml or Service.qml"
else
  ok "Zero hardcoded UI chrome hex colors in BarWidget/Service"
fi

# 10. Marketplace security baseline & review regression checks
if grep -rn -iE '\b(sudo|pkexec|doas|systemctl)\b' "$ROOT/Panel.qml" "$ROOT/BarWidget.qml" "$ROOT/Service.qml" "$ROOT/bin/" "$ROOT/README.md" >/dev/null; then
  fail "Privilege or service-management baseline token found in runtime/docs"
else
  ok "Zero privilege (sudo/pkexec) or service-management (systemctl) baseline tokens"
fi

if grep -q 'find_new_screenshot' "$ROOT/bin/aeye"; then
  fail "Shared Pictures fallback (find_new_screenshot) still present in bin/aeye"
elif grep -q 'capture_region_isolated' "$ROOT/bin/aeye"; then
  ok "Region capture isolated in 0700 runtime staging dir (no shared Pictures scan)"
else
  fail "capture_region_isolated missing in bin/aeye"
fi

if grep -q 'if (cropProc.running)' "$ROOT/Panel.qml"; then
  ok "Panel.qml blocks sendDraft/launch while cropProc is running"
else
  fail "Panel.qml missing cropProc.running race guard"
fi

api_isolation_out="$(XDG_CONFIG_HOME="$tmp_dir/empty_cfg" ANTHROPIC_API_KEY="" GEMINI_API_KEY="" XAI_API_KEY="" OPENAI_API_KEY="" "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model claude-sonnet-5-5-medium --auth-mode api --mode read 2>&1 || true)"
if [[ $api_isolation_out == *"ERR	API authentication selected"* ]]; then
  ok "Explicit API mode never falls back to CLI session on missing/failed API auth"
else
  fail "Explicit API mode did not enforce strict boundary ($api_isolation_out)"
fi

# 11. CLI security hardening, routing, model resolution, MIME detection & SSE streaming (A1–A5)
if grep -q -- '--dangerously-skip-permissions' "$ROOT/bin/aeye"; then
  fail "--dangerously-skip-permissions still present in bin/aeye"
elif grep -q -- '--sandbox' "$ROOT/bin/aeye"; then
  ok "agy CLI uses --sandbox without --dangerously-skip-permissions"
else
  fail "agy CLI missing --sandbox flag"
fi

if grep -q -- '--permission-mode auto' "$ROOT/bin/aeye"; then
  fail "Claude CLI still uses --permission-mode auto"
elif grep -q -- '--tools Read' "$ROOT/bin/aeye" \
  && grep -q -- '--permission-mode dontAsk' "$ROOT/bin/aeye" \
  && grep -q -- '--strict-mcp-config' "$ROOT/bin/aeye" \
  && grep -q -- '--no-session-persistence' "$ROOT/bin/aeye" \
  && grep -q -- '--output-format stream-json' "$ROOT/bin/aeye"; then
  ok "Claude CLI hardened (Read-only, dontAsk, strict-mcp, no-session, stream-json)"
else
  fail "Claude CLI missing expected hardening or streaming flags"
fi

# 11b. stream_parser.py claude NDJSON unit tests (success stream + is_error failure)
claude_stream_out="$(python3 -B "$ROOT/bin/stream_parser.py" claude "$tmp_dir/claude_parsed.txt" <<'EOF'
{"type":"system","subtype":"init","model":"claude-sonnet-5-5"}
{"type":"stream_event","event":{"type":"content_block_start","content_block":{"type":"tool_use","name":"Read"}}}
{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"thinking_delta","thinking":"checking pixels"}}}
{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"text_delta","text":"Hello "}}}
{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"text_delta","text":"world"}}}
{"type":"result","is_error":false,"result":"Hello world"}
EOF
)"
if [[ $claude_stream_out == *"STEP	Connected to claude-sonnet-5-5"* \
   && $claude_stream_out == *"STEP	Inspecting screenshot pixels…"* \
   && $claude_stream_out == *'THINK	"checking pixels"'* \
   && $claude_stream_out == *'DELTA	"Hello "'* \
   && "$(cat "$tmp_dir/claude_parsed.txt")" == "Hello world" ]]; then
  ok "stream_parser.py claude NDJSON streaming (STEP/THINK/DELTA/result)"
else
  fail "stream_parser.py claude streaming failed ($claude_stream_out)"
fi

if python3 -B "$ROOT/bin/stream_parser.py" claude "$tmp_dir/claude_err.txt" 2>"$tmp_dir/claude_err.stderr" <<'EOF'
{"type":"result","is_error":true,"result":"OAuth expired"}
EOF
then
  fail "stream_parser.py claude should fail on is_error=true"
elif [[ ! -s "$tmp_dir/claude_err.txt" ]] && grep -q 'OAuth expired' "$tmp_dir/claude_err.stderr"; then
  ok "stream_parser.py claude surfaces is_error on stderr with empty output"
else
  fail "stream_parser.py claude error handling unexpected"
fi

# 11c. vision_api.py --resolve, MIME detection & offline Gemini/Anthropic SSE tests
res_gem="$(python3 -B "$ROOT/bin/vision_api.py" --resolve gemini gemini-4-neon-xhigh)"
res_ant="$(python3 -B "$ROOT/bin/vision_api.py" --resolve anthropic claude-sonnet-5-5-medium)"
res_oai="$(python3 -B "$ROOT/bin/vision_api.py" --resolve openai gpt-oss-120b)"
if [[ $res_gem == "gemini-2.5-pro" && $res_ant == "claude-sonnet-4-20250514" && $res_oai == "gpt-4o" ]]; then
  ok "vision_api.py --resolve reports exact API model IDs"
else
  fail "vision_api.py --resolve unexpected ($res_gem / $res_ant / $res_oai)"
fi

python3 -B - "$ROOT/bin" <<'PY' \
  && ok "vision_api.py MIME detection + Gemini/Anthropic SSE consumers" \
  || fail "vision_api.py MIME/SSE unit test failed"
import sys
sys.path.insert(0, sys.argv[1])
import vision_api as va

assert va.detect_image_mime(b"\x89PNG\r\n\x1a\nrest") == "image/png"
assert va.detect_image_mime(b"\xff\xd8\xff\xe0rest") == "image/jpeg"
assert va.detect_image_mime(b"RIFF\x00\x00\x00\x00WEBP") == "image/webp"
assert va.detect_image_mime(b"GIF89arest") == "image/gif"

gem_events = []
gem_lines = [
    b'data: {"candidates":[{"content":{"parts":[{"text":"hmm","thought":true}]}}]}\n',
    b'\n',
    b'data: {"candidates":[{"content":{"parts":[{"text":"Hi "}]}}]}\n',
    b'data: {"candidates":[{"content":{"parts":[{"text":"there"}]}}]}\n',
]
gem_out = va.consume_gemini_sse(gem_lines, emit_fn=lambda k, p: gem_events.append((k, p)))
assert gem_out == "Hi there", gem_out
assert ("THINK", '"hmm"') in gem_events
assert ("DELTA", '"Hi "') in gem_events and ("DELTA", '"there"') in gem_events

ant_events = []
ant_lines = [
    b'event: content_block_delta\n',
    b'data: {"type":"content_block_delta","delta":{"type":"thinking_delta","thinking":"step1"}}\n',
    b'\n',
    b'event: content_block_delta\n',
    b'data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Fix "}}\n',
    b'\n',
    b'event: content_block_delta\n',
    b'data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"applied"}}\n',
    b'\n',
    b'event: message_stop\n',
    b'data: {"type":"message_stop"}\n',
]
ant_out = va.consume_anthropic_sse(ant_lines, emit_fn=lambda k, p: ant_events.append((k, p)))
assert ant_out == "Fix applied", ant_out
assert ("THINK", '"step1"') in ant_events
assert ("DELTA", '"Fix "') in ant_events and ("DELTA", '"applied"') in ant_events
PY

# 11d. Offline auto-auth routing tests (A1 + A4):
# - Gemini + claude installed (no agy) + GEMINI_API_KEY => routes to Gemini API + shows resolved model
# - gpt-oss-* + agy installed + OPENAI_API_KEY => routes to agy CLI
# - cmd_agents with only claude installed => selects Claude instead of grok
fakebin="$tmp_dir/fakebin"
mkdir -p "$fakebin"
for cmd in bash jq mktemp mkdir rm cp mv chmod find dirname basename cat tail tr cut head sed grep readlink timeout id pgrep kill; do
  cmd_path="$(command -v "$cmd" 2>/dev/null || true)"
  [[ -n $cmd_path ]] && ln -sf "$cmd_path" "$fakebin/$cmd"
done
real_python3="$(command -v python3)"
cat >"$fakebin/python3" <<EOF
#!/usr/bin/env bash
for arg in "\$@"; do
  if [[ \$arg == */vision_api.py ]]; then
    for a in "\$@"; do
      if [[ \$a == "--resolve" ]]; then
        exec "$real_python3" "\$@"
      fi
    done
    # Offline stub for vision_api.py --stream <out_raw> ...
    prev=""
    for a in "\$@"; do
      if [[ \$prev == "--stream" ]]; then
        printf 'STUB_GEMINI_API_OK\n' >"\$a"
        printf 'DELTA\t"STUB_GEMINI_API_OK"\n'
        exit 0
      fi
      prev="\$a"
    done
  fi
done
exec "$real_python3" "\$@"
EOF
chmod +x "$fakebin/python3"
printf '#!/usr/bin/env bash\nexit 0\n' >"$fakebin/claude"
chmod +x "$fakebin/claude"

if [[ ! -f "$tmp_dir/test.png" ]]; then
  printf '\x89PNG\r\n\x1a\n' >"$tmp_dir/test.png"
fi

route_gem="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt1" GEMINI_API_KEY="stub-key" ANTHROPIC_API_KEY="" XAI_API_KEY="" OPENAI_API_KEY="" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model gemini-4-neon-xhigh --mode read 2>&1 || true)"
if [[ $route_gem == *"STEP	Calling gemini Vision API (gemini-2.5-pro ← gemini-4-neon-xhigh)…"* && $route_gem == *"OK	"* ]]; then
  ok "Auto-auth routes Gemini to API when claude is installed without agy (and shows resolved model)"
else
  fail "Gemini auto-auth routing with claude-only PATH failed ($route_gem)"
fi

agents_claude="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" "$ROOT/bin/aeye" agents)"
if printf '%s' "$agents_claude" | jq -e '.provider == "anthropic" and .vision == "Claude"' >/dev/null 2>&1; then
  ok "aeye agents falls back to Claude when only claude CLI is installed"
else
  fail "aeye agents Claude-only fallback failed ($agents_claude)"
fi

cat >"$fakebin/agy" <<'EOF'
#!/usr/bin/env bash
printf '{"event":"result","result":{"response":"STUB_AGY_GPTOSS_OK"}}\n'
EOF
chmod +x "$fakebin/agy"
route_oss="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt2" OPENAI_API_KEY="stub-key" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider openai --model gpt-oss-120b --mode read 2>&1 || true)"
oss_ans_path="$(printf '%s\n' "$route_oss" | sed -n 's/^OK\t//p' | tail -n 1)"
if [[ -n $oss_ans_path && -f $oss_ans_path && "$(cat "$oss_ans_path")" == "STUB_AGY_GPTOSS_OK" ]]; then
  ok "Auto-auth routes gpt-oss-* to agy CLI even when OPENAI_API_KEY is set"
else
  fail "gpt-oss-* auto-auth routing failed ($route_oss)"
fi

# 12. agy stream-json error handling (never leak raw JSONL into answer bubble)
cat >"$fakebin/agy" <<'EOF'
#!/usr/bin/env bash
printf '{"event":"init","conversation_id":"test-id","init":{"model":"claude-sonnet-5-5-medium"}}\n'
printf '{"event":"step_update","step_update":{"step_index":1,"state":"DONE","step_type":"error_message"}}\n'
printf '{"event":"result","result":{"conversation_id":"test-id","status":"ERROR","response":"","error":"Third-party quota reached. Please switch to Gemini models. Resets in 4h21m40s."}}\n'
exit 1
EOF
chmod +x "$fakebin/agy"
agy_err_out="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt3" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model claude-sonnet-5-5-medium --mode read 2>&1 || true)"
if [[ $agy_err_out == *"ERR	Third-party quota reached. Please switch to Gemini models. Resets in 4h21m40s."* \
   && $agy_err_out != *"OK	"* \
   && $agy_err_out != *'"event":"init"'* ]]; then
  ok "agy stream-json status=ERROR surfaces clean ERR without leaking raw JSONL"
else
  fail "agy stream-json error leaked raw JSONL or missed error ($agy_err_out)"
fi

# 13. The active handoff has an inline opt-out independent of the running request.
if grep -q 'id: handoffNotice' "$ROOT/Panel.qml" \
  && grep -q 'onPressed: root.pickAutoDelegate(false)' "$ROOT/Panel.qml" \
  && grep -q 'id: reasonOffButton' "$ROOT/Panel.qml" \
  && grep -q 'onPressed: root.pickShowReason(false)' "$ROOT/Panel.qml"; then
  ok "Panel.qml has inline controls for handoff and reasoning"
else
  fail "Panel.qml missing inline conversation controls"
fi

# 14. Additional regression tests from /boost audit
python3 -B - "$ROOT/bin" <<'PY' \
  && ok "vision_api.py & list_models.py SSE errors, JSON-array HTTP err, 4.6/o4-mini & Grok 4.1 label" \
  || fail "vision_api.py / list_models.py audit regression test failed"
import io, sys, urllib.error
sys.path.insert(0, sys.argv[1])
import vision_api as va
import list_models as lm

# Gemini SSE JSON-array HTTP error flattens cleanly to one line
arr_body = b'[\n  {\n    "error": {\n      "message": "Quota exceeded\\nTry again later"\n    }\n  }\n]\n'
http_err = urllib.error.HTTPError("https://example", 429, "Too Many Requests", {}, io.BytesIO(arr_body))
fmt = va._format_http_err(http_err)
assert "\n" not in fmt and "Quota exceeded" in fmt and fmt != "]", fmt

# consume_gemini_sse ignores non-dict / list events without AttributeError
assert va.consume_gemini_sse([b'data: [1, 2, 3]\n\n', b'data: {"candidates":[{"content":{"parts":[{"text":"OK"}]}}]}\n\n'], emit_fn=lambda k, p: None) == "OK"

# consume_openai_sse raises on stream error event
try:
    va.consume_openai_sse([b'data: {"error":{"message":"Invalid key"}}\n\n'], emit_fn=lambda k, p: None)
    assert False, "Expected RuntimeError on OpenAI SSE error"
except RuntimeError as exc:
    assert "Invalid key" in str(exc)

# resolve_anthropic_model preserves claude-*-4-6 IDs
assert va.resolve_anthropic_model("claude-opus-4-6") == "claude-opus-4-6"
assert va.resolve_anthropic_model("claude-sonnet-4-6") == "claude-sonnet-4-6"
assert va.resolve_anthropic_model("claude-sonnet-5-5-medium") == "claude-sonnet-4-20250514"

# _format_grok_display keeps hyphenated subversions
assert lm._format_grok_display("grok-4-1-fast-non-reasoning") == "Grok 4.1 Non-Reasoning"
PY

# 14b. stream_parser.py: agy warning noise doesn't leak on JSON error; claude flattens multiline error & catches api_error without result
if python3 -B "$ROOT/bin/stream_parser.py" agy "$tmp_dir/agy_noise.txt" >/dev/null 2>"$tmp_dir/agy_noise.err" <<'EOF'
warning: noisy notice
{"event":"init","conversation_id":"x","init":{"model":"gemini"}}
{"event":"result","result":{"status":"ERROR","response":"","error":{"message":"Quota\nlimit"}}}
EOF
then
  fail "stream_parser.py agy should fail on dict error even with noisy stdout line"
elif [[ ! -s "$tmp_dir/agy_noise.txt" ]] && [[ "$(cat "$tmp_dir/agy_noise.err")" == "Quota limit" ]]; then
  ok "stream_parser.py agy ignores stdout warning noise and flattens dict errors"
else
  fail "stream_parser.py agy error handling unexpected ($(cat "$tmp_dir/agy_noise.err"))"
fi

if python3 -B "$ROOT/bin/stream_parser.py" claude "$tmp_dir/cl_apierr.txt" 2>"$tmp_dir/cl_apierr.err" <<'EOF'
{"type":"assistant","is_api_error_message":true,"message":{"content":[{"type":"text","text":"Line1\nLine2"}]}}
EOF
then
  fail "stream_parser.py claude should fail on is_api_error_message without result"
elif [[ ! -s "$tmp_dir/cl_apierr.txt" ]] && [[ "$(cat "$tmp_dir/cl_apierr.err")" == "Line1 Line2" ]]; then
  ok "stream_parser.py claude catches is_api_error_message without result and flattens newlines"
else
  fail "stream_parser.py claude api_error handling unexpected ($(cat "$tmp_dir/cl_apierr.err"))"
fi

# 14c. Panel.qml & BarWidget.qml state-machine & silly-bug guards
if grep -q 'function cancelInflightAsk()' "$ROOT/Panel.qml" \
  && grep -q 'pendingAutoReadAfterCrop' "$ROOT/Panel.qml" \
  && grep -q 'answerGen = -1' "$ROOT/Panel.qml" \
  && ! grep -q '"✓ " + root.t("selectedTurn")' "$ROOT/Panel.qml" \
  && grep -q 'agentMemory: svc ? svc.agentMemory === true : false' "$ROOT/BarWidget.qml"; then
  ok "Panel.qml & BarWidget.qml state-machine, crop dispatch, single checkmark & agentMemory defaults"
else
  fail "Panel.qml / BarWidget.qml audit regression guards failed"
fi

# 14d. claude-opus-4-6 prefers claude CLI when installed alongside agy, and o4-mini routes to openai
cat >"$fakebin/claude" <<'EOF'
#!/usr/bin/env bash
printf '{"type":"result","is_error":false,"result":"STUB_CLAUDE_46_OK"}\n'
EOF
chmod +x "$fakebin/claude"
route_c46="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt4" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model claude-opus-4-6 --mode read 2>&1 || true)"
c46_ans="$(printf '%s\n' "$route_c46" | sed -n 's/^OK\t//p' | tail -n 1)"
if [[ -n $c46_ans && -f $c46_ans && "$(cat "$c46_ans")" == "STUB_CLAUDE_46_OK" ]]; then
  ok "claude-opus-4-6 routes to claude CLI when installed alongside agy"
else
  fail "claude-opus-4-6 routing to claude CLI failed ($route_c46)"
fi

o4_err="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt5" OPENAI_API_KEY="" GEMINI_API_KEY="" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model o4-mini --mode read 2>&1 || true)"
if [[ $o4_err == *"ERR	API authentication selected for openai (o4-mini)"* ]]; then
  ok "vendor_for routes o4-mini to openai API-only"
else
  fail "o4-mini vendor routing failed ($o4_err)"
fi

# 15. Auto-discovered Omarchy agents, Local LLM, Qwen CLI/API & qwen3.6 vendor inference
cat >"$fakebin/qwen" <<'EOF'
#!/usr/bin/env bash
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"STUB_QWEN_CLI_OK"}]}}\n'
printf '{"type":"result","subtype":"success","is_error":false,"result":"STUB_QWEN_CLI_OK"}\n'
EOF
cat >"$fakebin/opencode" <<'EOF'
#!/usr/bin/env bash
printf '{"type":"text","part":{"text":"STUB_OPENCODE_OK"}}\n'
EOF
cat >"$fakebin/codex" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
# Simulate an uninstalled Omarchy mise lazy wrapper (must NOT be detected as installed!)
cat >"$fakebin/kimi" <<'EOF'
#!/usr/bin/env bash
exec mise use -g kimi@latest -- kimi "$@"
EOF
chmod +x "$fakebin/qwen" "$fakebin/opencode" "$fakebin/codex" "$fakebin/kimi"

fake_prov="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" AEYE_LOCAL_URL="http://127.0.0.1:41234/v1" \
  "$ROOT/bin/aeye" providers)"
if printf '%s' "$fake_prov" | jq -e '
  any(.[]; .vendor == "qwen" and .hasCli == true and .ready == true)
  and any(.[]; .vendor == "openai" and .hasCli == true and .cliName == "codex" and .ready == true)
  and any(.[]; .vendor == "opencode" and .hasCli == true and .ready == true)
  and any(.[]; .vendor == "local" and .authMode == "local" and .ready == true)
  and (any(.[]; .vendor == "kimi") | not)
' >/dev/null 2>&1; then
  ok "aeye providers auto-discovers installed Omarchy agents + local LLM and ignores mise wrappers"
else
  fail "aeye providers auto-discovery failed ($fake_prov)"
fi

# qwen3.6 even if mistakenly passed with --provider agy must route to qwen (never Gemini!)
route_qwen36="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt6" GEMINI_API_KEY="should-not-be-used" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider agy --model qwen3.6 --mode read 2>&1 || true)"
qwen36_ans="$(printf '%s\n' "$route_qwen36" | sed -n 's/^OK\t//p' | tail -n 1)"
if [[ -n $qwen36_ans && -f $qwen36_ans && "$(cat "$qwen36_ans")" == "STUB_QWEN_CLI_OK" ]]; then
  ok "qwen3.6 routes to Qwen CLI even if provider was agy (never hijacked by Gemini)"
else
  fail "qwen3.6 routing failed ($route_qwen36)"
fi

# opencode CLI streaming parser works end-to-end
route_oc="$(PATH="$fakebin" XDG_CONFIG_HOME="$tmp_dir/empty_cfg" XDG_RUNTIME_DIR="$tmp_dir/rt7" \
  "$ROOT/bin/aeye" ask --image "$tmp_dir/test.png" --provider opencode --model rog3090/qwen3.6-35b-vision --mode read 2>&1 || true)"
oc_ans="$(printf '%s\n' "$route_oc" | sed -n 's/^OK\t//p' | tail -n 1)"
if [[ -n $oc_ans && -f $oc_ans && "$(cat "$oc_ans")" == "STUB_OPENCODE_OK" ]]; then
  ok "opencode CLI provider streams answer end-to-end"
else
  fail "opencode CLI routing failed ($route_oc)"
fi

# Local LLM + vision_api.py Qwen OpenAI-compat + stream_parser qwen/opencode unit checks
python3 -B - "$ROOT/bin" "$tmp_dir" <<'PY' \
  && ok "vision_api.py local/qwen config, shorthand resolve & stream_parser qwen/opencode" \
  || fail "vision_api.py local/qwen or stream_parser check failed"
import inspect, json, os, sys
sys.path.insert(0, sys.argv[1])
import vision_api as va

# Ensure Qwen uses OpenAI-compatible DashScope endpoint and has no broken dict headers
src = inspect.getsource(va.call_qwen)
assert "compatible-mode/v1" in src and "/chat/completions" in src, src
assert "X-DashScope-Request" not in src, src

# Local LLM config discovery from env + synthetic ~/.qwen/settings.json
tmp_home = os.path.join(sys.argv[2], "fake_home")
os.makedirs(os.path.join(tmp_home, ".qwen"), exist_ok=True)
with open(os.path.join(tmp_home, ".qwen", "settings.json"), "w", encoding="utf-8") as f:
    json.dump({
        "modelProviders": {
            "openai": [
                {"id": "qwen3.6-35b-vision", "name": "Qwen 3.6 Vision", "baseUrl": "http://127.0.0.1:41234/v1"}
            ]
        }
    }, f)
old_home = os.environ.get("HOME")
old_local = os.environ.pop("AEYE_LOCAL_URL", None)
os.environ["HOME"] = tmp_home
try:
    cfg = va.discover_local_config()
    assert cfg["baseUrl"] == "http://127.0.0.1:41234/v1", cfg
    rmod, rurl, _ = va.resolve_local_model("qwen3.6")
    assert rmod == "qwen3.6-35b-vision" and rurl == "http://127.0.0.1:41234/v1", (rmod, rurl)
finally:
    if old_home is not None:
        os.environ["HOME"] = old_home
    if old_local is not None:
        os.environ["AEYE_LOCAL_URL"] = old_local
PY

if grep -q 'function inferVendorForModel(' "$ROOT/Panel.qml" \
  && grep -q 'readonly property var providerTabs:' "$ROOT/BarWidget.qml" \
  && grep -q 'low.indexOf("qwen") === 0' "$ROOT/BarWidget.qml" \
  && grep -q 'localKeyPlaceholder' "$ROOT/BarWidget.qml"; then
  ok "Panel.qml & BarWidget.qml infer custom model vendors and render dynamic provider tabs"
else
  fail "Panel.qml / BarWidget.qml dynamic provider & vendor inference guards failed"
fi

# 16. Post-provider image edit flow (bin/aeye edit with Omasnap staging, cancel, in-place editor & read-only fallback)
edit_fakebin="$tmp_dir/edit_fakebin"
mkdir -p "$edit_fakebin"
for cmd in bash mktemp mkdir rm cp mv chmod find dirname basename cat head tail wc sha256sum stat sleep kill od tr timeout; do
  cmd_path="$(command -v "$cmd" 2>/dev/null || true)"
  [[ -n $cmd_path ]] && ln -sf "$cmd_path" "$edit_fakebin/$cmd"
done

# 16a. Fake omasnap that saves a NEW timestamped PNG into OMASNAP_SCREENSHOT_DIR (and lingers briefly like 7s preview)
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
if [[ -n ${OMASNAP_SCREENSHOT_DIR:-} && -d $OMASNAP_SCREENSHOT_DIR ]]; then
  printf 'EDITED_OMASNAP_PNG_BYTES' >"$OMASNAP_SCREENSHOT_DIR/screenshot-2026-12-09_05-30-00.png"
fi
sleep 1.5
EOF
chmod +x "$edit_fakebin/omasnap"

edit_shot="$tmp_dir/edit-target.png"
printf 'ORIGINAL_PNG_BYTES' >"$edit_shot"
edit_out="$(PATH="$edit_fakebin" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit1" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $edit_out == "OK	$edit_shot" && "$(cat "$edit_shot")" == "EDITED_OMASNAP_PNG_BYTES" ]]; then
  ok "aeye edit stages Omasnap save into target path atomically and emits OK"
else
  fail "aeye edit Omasnap staging failed (out='$edit_out', content='$(cat "$edit_shot")')"
fi

# 16b. Fake omasnap cancelled (Esc without saving) => emits UNCHANGED and preserves original file
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$edit_fakebin/omasnap"

printf 'UNCHANGED_PNG_BYTES' >"$edit_shot"
cancel_out="$(PATH="$edit_fakebin" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit2" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $cancel_out == "UNCHANGED" && "$(cat "$edit_shot")" == "UNCHANGED_PNG_BYTES" ]]; then
  ok "aeye edit emits UNCHANGED on cancelled editor without modifying file"
else
  fail "aeye edit cancel handling failed (out='$cancel_out', content='$(cat "$edit_shot")')"
fi

# 16c. Fake in-place editor (OMARCHY_SCREENSHOT_EDITOR) overwrites target directly => emits OK
cat >"$edit_fakebin/myeditor" <<'EOF'
#!/usr/bin/env bash
printf 'INPLACE_EDITED_BYTES' >"$1"
EOF
chmod +x "$edit_fakebin/myeditor"

printf 'BEFORE_INPLACE' >"$edit_shot"
inplace_out="$(PATH="$edit_fakebin" OMARCHY_SCREENSHOT_EDITOR="myeditor" XDG_RUNTIME_DIR="$tmp_dir/rt_edit3" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $inplace_out == "OK	$edit_shot" && "$(cat "$edit_shot")" == "INPLACE_EDITED_BYTES" ]]; then
  ok "aeye edit detects in-place editor modification and emits OK"
else
  fail "aeye edit in-place detection failed (out='$inplace_out', content='$(cat "$edit_shot")')"
fi

# 16d. Read-only target directory fallback => writes edited file into runtime_dir and emits OK\t<fallback>
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
printf 'READONLY_FALLBACK_BYTES' >"$OMASNAP_SCREENSHOT_DIR/screenshot-ro.png"
EOF
chmod +x "$edit_fakebin/omasnap"
ro_dir="$tmp_dir/ro_dir"
mkdir -p "$ro_dir"
printf 'RO_ORIG' >"$ro_dir/shot.png"
chmod 500 "$ro_dir"
ro_out="$(PATH="$edit_fakebin" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit4" \
  "$ROOT/bin/aeye" edit "$ro_dir/shot.png" 2>&1 || true)"
chmod 700 "$ro_dir"
ro_path="${ro_out#OK	}"
if [[ $ro_out == OK$'\t'* && -f $ro_path && "$(cat "$ro_path")" == "READONLY_FALLBACK_BYTES" ]]; then
  ok "aeye edit falls back to runtime_dir when source directory is read-only"
else
  fail "aeye edit read-only fallback failed (out='$ro_out')"
fi

# 16e. OMARCHY_SCREENSHOT_EDITOR=satty passes --filename / --output-filename instead of bare positional path
cat >"$edit_fakebin/satty" <<'EOF'
#!/usr/bin/env bash
src="" dst=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --filename) src="$2"; shift 2 ;;
    --output-filename) dst="$2"; shift 2 ;;
    --copy-command) shift 2 ;;
    *) exit 2 ;;
  esac
done
[[ -n $src && -n $dst ]] || exit 2
printf 'SATTY_EDITED_BYTES' >"$dst"
EOF
chmod +x "$edit_fakebin/satty"
printf 'BEFORE_SATTY' >"$edit_shot"
satty_out="$(PATH="$edit_fakebin" OMARCHY_SCREENSHOT_EDITOR="satty" XDG_RUNTIME_DIR="$tmp_dir/rt_edit5" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $satty_out == "OK	$edit_shot" && "$(cat "$edit_shot")" == "SATTY_EDITED_BYTES" ]]; then
  ok "aeye edit dispatches OMARCHY_SCREENSHOT_EDITOR=satty with --filename/--output-filename"
else
  fail "aeye edit satty env dispatch failed (out='$satty_out', content='$(cat "$edit_shot")')"
fi

# 16f. Omasnap Ctrl+C (copy-only PNG to clipboard, no saved file) => captures updated PNG via wl-paste
clip_store="$tmp_dir/clip_store.png"
python3 -B - "$clip_store" "$edit_shot" <<'PY'
import struct, sys, zlib
def make_png(w, h, rgb):
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    raw = b"".join(b"\x00" + bytes(rgb) * w for _ in range(h))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")
open(sys.argv[2], "wb").write(make_png(4, 4, (255, 0, 0)))
open(sys.argv[1] + ".orig", "wb").write(make_png(4, 4, (10, 10, 10)))
open(sys.argv[1] + ".edited", "wb").write(make_png(6, 6, (0, 255, 0)))
PY
cp "$clip_store.orig" "$clip_store"
cat >"$edit_fakebin/wl-paste" <<EOF
#!/usr/bin/env bash
cat "$clip_store"
EOF
chmod +x "$edit_fakebin/wl-paste"
cat >"$edit_fakebin/omasnap" <<EOF
#!/usr/bin/env bash
cp "$clip_store.edited" "$clip_store"
EOF
chmod +x "$edit_fakebin/omasnap"
clip_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="wayland-test" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit6" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $clip_out == "OK	$edit_shot" && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.edited" | cut -d' ' -f1)" ]]; then
  ok "aeye edit detects Omasnap Ctrl+C clipboard-only PNG edit and applies it atomically"
else
  fail "aeye edit clipboard-only detection failed (out='$clip_out')"
fi

# 16g. Omasnap Esc cancel with unchanged clipboard PNG still emits UNCHANGED
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$edit_fakebin/omasnap"
clip_cancel_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="wayland-test" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit7" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $clip_cancel_out == "UNCHANGED" ]]; then
  ok "aeye edit emits UNCHANGED on Esc even when Wayland clipboard already holds a PNG"
else
  fail "aeye edit false positive on pre-existing clipboard PNG (out='$clip_cancel_out')"
fi

# 16h. Slow PNG write waits for complete PNG IEND chunk before copying
cat >"$edit_fakebin/omasnap" <<EOF
#!/usr/bin/env bash
out="\$OMASNAP_SCREENSHOT_DIR/slow.png"
head -c 24 "$clip_store.edited" >"\$out"
sleep 0.35
tail -c +25 "$clip_store.edited" >>"\$out"
sleep 1.0
EOF
chmod +x "$edit_fakebin/omasnap"
cp "$clip_store.orig" "$edit_shot"
slow_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit8" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $slow_out == "OK	$edit_shot" && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.edited" | cut -d' ' -f1)" ]]; then
  ok "aeye edit waits for complete PNG IEND chunk before copying staged file"
else
  fail "aeye edit truncated PNG copy during slow write (out='$slow_out')"
fi

# 16i. Missing OMARCHY_SCREENSHOT_EDITOR (e.g. legacy satty after upgrading to Omarchy 4.5+) falls back to omasnap
rm -f "$edit_fakebin/satty"
cat >"$edit_fakebin/omasnap" <<EOF
#!/usr/bin/env bash
cp "$clip_store.edited" "\$OMASNAP_SCREENSHOT_DIR/fallback-omasnap.png"
EOF
chmod +x "$edit_fakebin/omasnap"
cp "$clip_store.orig" "$edit_shot"
missing_ed_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="" OMARCHY_SCREENSHOT_EDITOR="satty" XDG_RUNTIME_DIR="$tmp_dir/rt_edit9" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $missing_ed_out == "OK	$edit_shot" && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.edited" | cut -d' ' -f1)" ]]; then
  ok "aeye edit falls back to omasnap when OMARCHY_SCREENSHOT_EDITOR points to a missing editor"
else
  fail "aeye edit failed to fall back to omasnap with missing OMARCHY_SCREENSHOT_EDITOR (out='$missing_ed_out')"
fi

# 16j. Omasnap Ctrl+C clipboard edit while process stays alive (7s preview) applies promptly without waiting for exit
cp "$clip_store.orig" "$clip_store"
cp "$clip_store.orig" "$edit_shot"
linger_pidfile="$tmp_dir/omasnap_linger.pid"
cat >"$edit_fakebin/omasnap" <<EOF
#!/usr/bin/env bash
printf '%s' "\$\$" >"$linger_pidfile"
sleep 0.15
cp "$clip_store.edited" "$clip_store"
sleep 5
EOF
chmod +x "$edit_fakebin/omasnap"
t_start="$(python3 -c 'import time; print(time.monotonic())')"
linger_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="wayland-test" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit10" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
t_elapsed="$(python3 -c "import time; print(f'{time.monotonic() - float(\"$t_start\"):.2f}')")"
if [[ -f $linger_pidfile ]]; then
  linger_pid="$(cat "$linger_pidfile" 2>/dev/null || true)"
  [[ -n $linger_pid ]] && kill "$linger_pid" 2>/dev/null || true
fi
if [[ $linger_out == "OK	$edit_shot" \
  && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.edited" | cut -d' ' -f1)" ]] \
  && python3 -c "import sys; sys.exit(0 if float('$t_elapsed') < 2.5 else 1)"; then
  ok "aeye edit detects Ctrl+C clipboard edit promptly while Omasnap stays alive (${t_elapsed}s)"
else
  fail "aeye edit live clipboard polling failed (out='$linger_out', elapsed=${t_elapsed}s)"
fi

# 16k. Non-PNG clipboard content during Omasnap session does not false-positive
printf 'plain clipboard text' >"$clip_store"
cp "$clip_store.orig" "$edit_shot"
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
sleep 0.5
EOF
chmod +x "$edit_fakebin/omasnap"
text_clip_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="wayland-test" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit11" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $text_clip_out == "UNCHANGED" && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.orig" | cut -d' ' -f1)" ]]; then
  ok "aeye edit ignores non-PNG clipboard content during live polling"
else
  fail "aeye edit false positive on non-PNG clipboard content (out='$text_clip_out')"
fi

# 16l. Truncated/corrupt PNG left on disk when editor crashes never overwrites original screenshot
cp "$clip_store.orig" "$edit_shot"
cat >"$edit_fakebin/omasnap" <<EOF
#!/usr/bin/env bash
head -c 24 "$clip_store.edited" >"\$OMASNAP_SCREENSHOT_DIR/corrupt-partial.png"
exit 1
EOF
chmod +x "$edit_fakebin/omasnap"
corrupt_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit12" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $corrupt_out == "UNCHANGED" && "$(sha256sum "$edit_shot" | cut -d' ' -f1)" == "$(sha256sum "$clip_store.orig" | cut -d' ' -f1)" ]]; then
  ok "aeye edit rejects truncated PNG on editor crash without overwriting original file"
else
  fail "aeye edit overwrote original with truncated PNG (out='$corrupt_out')"
fi

# 16m. Non-PNG clipboard failure does not trigger duplicate fallback wl-paste call
wl_log="$tmp_dir/wl_paste_calls.log"
: >"$wl_log"
cat >"$edit_fakebin/wl-paste" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$wl_log"
exit 1
EOF
chmod +x "$edit_fakebin/wl-paste"
cat >"$edit_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$edit_fakebin/omasnap"
single_probe_out="$(PATH="$edit_fakebin" WAYLAND_DISPLAY="wayland-test" OMARCHY_SCREENSHOT_EDITOR="" XDG_RUNTIME_DIR="$tmp_dir/rt_edit13" \
  "$ROOT/bin/aeye" edit "$edit_shot" 2>&1 || true)"
if [[ $single_probe_out == "UNCHANGED" ]] && ! grep -qv -- '--no-newline' "$wl_log"; then
  ok "aeye edit avoids redundant fallback wl-paste invocation on non-PNG clipboard"
else
  fail "aeye edit triggered redundant wl-paste fallback (out='$single_probe_out', log='$(cat "$wl_log")')"
fi

# 17. Panel.qml post-provider edit state-machine & Omarchy 4.5 / 4.6+ (Qt 6.12) compatibility guards
python3 -B - "$ROOT" <<'PY' \
  && ok "Qt 6.12 / Omarchy 4.5+ compatibility (qualified Commons.Color + BarWidget vertical bar)" \
  || fail "Qt 6.12 / Omarchy 4.5+ compatibility check failed"
import os, re, sys

root = sys.argv[1]
for name in ("Panel.qml", "Service.qml", "EyeMark.qml", "BarWidget.qml"):
    p = os.path.join(root, name)
    with open(p, "r", encoding="utf-8") as f:
        text = f.read()
    assert "import qs.Commons as Commons" in text, f"{name} missing 'import qs.Commons as Commons'"
    for idx, line in enumerate(text.splitlines(), 1):
        assert not re.search(r"(?<![A-Za-z0-9_.])Color(?![A-Za-z0-9_])", line), f"{name}:{idx} unqualified Color: {line}"

with open(os.path.join(root, "BarWidget.qml"), "r", encoding="utf-8") as f:
    bw = f.read()
assert "root.vertical" in bw and "root.barSize" in bw, "BarWidget.qml missing vertical bar handling"
PY

python3 -B - "$ROOT/Panel.qml" <<'PY' \
  && ok "Panel.qml post-provider image edit & re-analysis state-machine guards" \
  || fail "Panel.qml post-provider edit guards failed"
import re, sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    src = f.read()

# refreshShot must NOT clear imagePath = "" (which previously broke finishEdit & noteShot launch)
m = re.search(r"function refreshShot\([^)]*\)\s*\{([^}]+(?:\{[^}]*\}[^}]*)*)\}", src)
assert m, "refreshShot not found"
assert 'imagePath = ""' not in m.group(1), "refreshShot must not synchronously clear imagePath"

# finishEdit & noteShot must route through reanalyzeAfterEdit and never pass mode "ask"
assert "function reanalyzeAfterEdit(" in src, "reanalyzeAfterEdit missing"
assert "function onEditLine(" in src, "onEditLine missing"
assert 'launch(inflight !== "" ? inflight : "ask"' not in src, 'stale launch(... "ask") call still present'
assert 'root.launch(root.inflight !== "" ? root.inflight : "ask"' not in src, 'stale quota retry launch("ask") still present'
assert "if (editing) return" in src, "noteShot missing editing guard"
assert "lastEditedWatchPath" in src, "noteShot missing post-edit dedup guard"
assert "root.muted" not in src, "undefined root.muted reference present"
assert "function cancelInflightEdit()" in src, "cancelInflightEdit missing"
assert "editProc.gen === root.editGen" in src, "editProc missing generation guard"
assert "if (editProc.gen !== editGen) return" in src, "onEditLine missing generation guard"
assert "root.fullscreen && !root.editing" in src, "fullscreen mask must allow pass-through while editing"
assert "root.effectiveDocked && !root.editing" in src, "docked mask must allow pass-through while editing"
assert "EyeMark {" in src and "id: dragGrip" in src, "HUD header must show Aeye EyeMark logo"
assert "root.fileUrl(root.imagePath, root.imageVersion)" in src, "main shot Image.source must explicitly bind root.imageVersion"
assert "root.fileUrl(modelData.imagePath, root.imageVersion)" in src, "chat card Image.source must explicitly bind root.imageVersion"
assert "editedShotAttached" in src and "editedShotPrompt" in src, "editedShot i18n keys missing"

# onCropLine must set pendingEditedShot = true even when pendingSendAfterCrop is true (so crop+Send with empty draft never silently aborts)
m_crop = re.search(r"function onCropLine\([^)]*\)\s*\{(.*?)\n  \}", src, re.S)
assert m_crop, "onCropLine not found"
assert "pendingEditedShot = true" in m_crop.group(1), "onCropLine missing pendingEditedShot = true"
assert "!pendingSendAfterCrop && (chatHistory.length" not in m_crop.group(1), "onCropLine must not skip pendingEditedShot when pendingSendAfterCrop is true"

# reanalyzeAfterEdit must preserve previous completed answer in chatHistory before buildPriorTranscript, avoid archiving mid-stream fragments, cancel inflight crops, and enable Send in manual pre-turn mode
m_re = re.search(r"function reanalyzeAfterEdit\([^)]*\)\s*\{(.*?)\n  \}", src, re.S)
assert m_re, "reanalyzeAfterEdit not found"
re_body = m_re.group(1)
assert "pendingEditedShot = true" in re_body, "reanalyzeAfterEdit must set pendingEditedShot = true on pre-turn manual edit"
assert "cancelInflightCrop()" in re_body, "reanalyzeAfterEdit must cancel inflight crop before relaunching"
assert 'inflight === ""' in re_body, "reanalyzeAfterEdit must not archive mid-stream partial answer into chatHistory"
assert "parseMarkdownBlocks(answer)" in re_body, "reanalyzeAfterEdit must ensure archived answer has parsed blocks"
assert re_body.index("chatHistory = nextHist") < re_body.index("buildPriorTranscript()"), "reanalyzeAfterEdit must push answer to chatHistory before buildPriorTranscript()"

m_beg = re.search(r"function beginEdit\([^)]*\)\s*\{(.*?)\n  \}", src, re.S)
assert m_beg and "cancelInflightCrop()" in m_beg.group(1), "beginEdit must cancel inflight crop"

m_esc = re.search(r"function handleEscape\([^)]*\)\s*\{(.*?)\n  \}", src, re.S)
assert m_esc and "if (editing)" in m_esc.group(1), "handleEscape must exit edit mode instead of closing HUD"

assert "id: doneEditBtn" in src and "parent.width - doneEditBtn.width - parent.spacing" in src, "compact edit strip hint must wrap within card width"

# Chat copy (selection Ctrl+C/Ctrl+Shift+C + detached wl-copy) & non-stealing scroll + Super+Q close guard
assert "function copyRawText(" in src and 'Quickshell.execDetached([binPath(), "copy", txt])' in src, "copyRawText must use detached bin/aeye copy"
assert "function handleTextEditKey(" in src and "StandardKey.Copy" in src, "handleTextEditKey must handle Ctrl+C via wl-copy"
assert src.count("handleTextEditKey(") >= 8, "handleTextEditKey must be wired to all chat TextEdit blocks and draftInput"
assert "id: middleWheel" in src and "id: stealthWheel" in src, "middleScroll and stealthScroll must use WheelHandler with interactive: false so text selection works"
assert 'Quickshell.execDetached([binPath(), "hypr-close-guard"])' in src, "showWindow must arm hypr-close-guard so Super+Q closes Aeye"
assert "event.key === Qt.Key_Q || event.key === Qt.Key_W" in src, "winRoot must also handle Meta+Q/W close fallback"
PY

echo "=== 18. Copy & Hyprland Super+Q close guard ==="
# 18a. aeye copy invokes wl-copy --type text/plain with exact stdin payload
COPY_BIN="$tmp_dir/mock-copy-bin"
mkdir -p "$COPY_BIN"
cat > "$COPY_BIN/wl-copy" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$MOCK_COPY_ARGS"
cat > "$MOCK_COPY_OUT"
EOF
chmod +x "$COPY_BIN/wl-copy"
MOCK_COPY_ARGS="$tmp_dir/copy-args.txt"
MOCK_COPY_OUT="$tmp_dir/copy-out.txt"
PATH="$COPY_BIN:$PATH" MOCK_COPY_ARGS="$MOCK_COPY_ARGS" MOCK_COPY_OUT="$MOCK_COPY_OUT" \
  "$ROOT/bin/aeye" copy $'- line 1\n- line 2'
if [[ "$(cat "$MOCK_COPY_ARGS" 2>/dev/null)" == "--type text/plain" ]] \
  && [[ "$(cat "$MOCK_COPY_OUT" 2>/dev/null)" == $'- line 1\n- line 2' ]]; then
  ok "aeye copy writes exact text via wl-copy --type text/plain"
else
  fail "aeye copy failed: args=$(cat "$MOCK_COPY_ARGS" 2>/dev/null) out=$(cat "$MOCK_COPY_OUT" 2>/dev/null)"
fi

# 18b. aeye hypr-close-guard only wraps stock SUPER+Q/W close binds and leaves custom binds alone
HYPR_BIN="$tmp_dir/mock-hypr-bin"
mkdir -p "$HYPR_BIN"
cat > "$HYPR_BIN/hyprctl" <<'EOF'
#!/usr/bin/env bash
if [[ $1 == "binds" && $2 == "-j" ]]; then
  cat <<'JSON'
[
  {"modmask": 64, "key": "Q", "dispatcher": "HL.Dispatcher(close)", "arg": "103"},
  {"modmask": 64, "key": "W", "dispatcher": "HL.Dispatcher(exec_cmd)", "arg": "custom-w"}
]
JSON
  exit 0
fi
if [[ $1 == "eval" ]]; then
  printf '%s' "$2" > "$MOCK_HYPR_LUA"
  exit 0
fi
exit 0
EOF
chmod +x "$HYPR_BIN/hyprctl"
MOCK_HYPR_LUA="$tmp_dir/hypr-guard.lua"
PATH="$HYPR_BIN:$PATH" HYPRLAND_INSTANCE_SIGNATURE="test-sig" MOCK_HYPR_LUA="$MOCK_HYPR_LUA" \
  "$ROOT/bin/aeye" hypr-close-guard
if [[ -s "$MOCK_HYPR_LUA" ]] \
  && grep -q '"SUPER + Q"' "$MOCK_HYPR_LUA" \
  && ! grep -q '"SUPER + W"' "$MOCK_HYPR_LUA" \
  && grep -q 'namespace = "aeye"' "$MOCK_HYPR_LUA" \
  && grep -q 'namespace = "omasnap"' "$MOCK_HYPR_LUA" \
  && grep -q 'hl.dsp.window.close()' "$MOCK_HYPR_LUA"; then
  ok "aeye hypr-close-guard wraps only stock Super+Q/W close binds with layer-safe fallback"
else
  fail "aeye hypr-close-guard generated unexpected Lua: $(cat "$MOCK_HYPR_LUA" 2>/dev/null)"
fi

echo "=== 19. Dedicated Aeye screenshots folder, gallery & lightweight UI upgrades ==="
# 19a. aeye screenshots-dir & list-screenshots (empty, filtering, mtime ordering, limit)
aeye_shots_test_dir="$tmp_dir/aeye_shots_dir"
got_shots_dir="$(AEYE_SCREENSHOT_DIR="$aeye_shots_test_dir" "$ROOT/bin/aeye" screenshots-dir)"
empty_list="$(AEYE_SCREENSHOT_DIR="$aeye_shots_test_dir" "$ROOT/bin/aeye" list-screenshots 10)"
if [[ $got_shots_dir == "$aeye_shots_test_dir" && -d $aeye_shots_test_dir && $empty_list == "[]" ]]; then
  ok "aeye screenshots-dir creates dedicated folder and list-screenshots returns [] when empty"
else
  fail "aeye screenshots-dir / empty list failed (dir='$got_shots_dir', list='$empty_list')"
fi

printf '\x89PNG\r\n\x1a\nold' >"$aeye_shots_test_dir/aeye-older.png"
touch -d "2026-01-01 10:00:00" "$aeye_shots_test_dir/aeye-older.png"
printf '\x89PNG\r\n\x1a\nnew' >"$aeye_shots_test_dir/aeye-newer.png"
touch -d "2026-01-02 11:30:00" "$aeye_shots_test_dir/aeye-newer.png"
printf '\x89PNG\r\n\x1a\nhidden' >"$aeye_shots_test_dir/.hidden.png"
: >"$aeye_shots_test_dir/empty.png"
printf 'not-an-image' >"$aeye_shots_test_dir/notes.txt"

shots_list="$(AEYE_SCREENSHOT_DIR="$aeye_shots_test_dir" "$ROOT/bin/aeye" list-screenshots 10)"
if printf '%s' "$shots_list" | jq -e '
  length == 2
  and .[0].name == "aeye-newer.png"
  and .[1].name == "aeye-older.png"
  and (.[0] | has("path") and has("timeLabel") and has("mtime"))
' >/dev/null 2>&1; then
  ok "aeye list-screenshots filters dotfiles/0B/non-images and sorts newest-first"
else
  fail "aeye list-screenshots unexpected output ($shots_list)"
fi

shots_limited="$(AEYE_SCREENSHOT_DIR="$aeye_shots_test_dir" "$ROOT/bin/aeye" list-screenshots 0001)"
if printf '%s' "$shots_limited" | jq -e 'length == 1 and .[0].name == "aeye-newer.png"' >/dev/null 2>&1; then
  ok "aeye list-screenshots respects limit parameter"
else
  fail "aeye list-screenshots limit failed ($shots_limited)"
fi

# 19b. capture-path saves into AEYE_SCREENSHOT_DIR via isolated staging dir and handles cancel + same-second collision
cap_fakebin="$tmp_dir/cap_fakebin"
mkdir -p "$cap_fakebin"
for cmd in bash mktemp mkdir rm cp mv chmod find dirname basename date sleep head cat id; do
  cmd_path="$(command -v "$cmd" 2>/dev/null || true)"
  [[ -n $cmd_path ]] && ln -sf "$cmd_path" "$cap_fakebin/$cmd"
done
rm "$cap_fakebin/date"
printf '#!/bin/bash\nprintf "2026-01-01_00-00-00\\n"\n' >"$cap_fakebin/date"
chmod +x "$cap_fakebin/date"
printf '#!/usr/bin/env bash\ncat >/dev/null\n' >"$cap_fakebin/wl-copy"
cat >"$cap_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
printf '\x89PNG\r\n\x1a\nCAP_BYTES' >"$OMASNAP_SCREENSHOT_DIR/raw-shot.png"
EOF
chmod +x "$cap_fakebin/wl-copy" "$cap_fakebin/omasnap"

cap_dest="$tmp_dir/cap_aeye_folder"
cap_pids=()
for n in {1..8}; do
  PATH="$cap_fakebin" AEYE_SCREENSHOT_DIR="$cap_dest" XDG_RUNTIME_DIR="$tmp_dir/rt_cap1" \
    "$ROOT/bin/aeye" capture-path >"$tmp_dir/capture-$n.out" 2>&1 &
  cap_pids+=("$!")
done
for pid in "${cap_pids[@]}"; do wait "$pid"; done
if python3 -B - "$tmp_dir" "$cap_dest" <<'PYTEST'
from pathlib import Path
import sys

output_dir, gallery = map(Path, sys.argv[1:])
paths = []
for output in sorted(output_dir.glob("capture-*.out")):
    status, path = output.read_text().rstrip("\n").split("\t", 1)
    path = Path(path)
    assert status == "OK" and path.parent == gallery
    assert path.name.startswith("aeye-2026-01-01_00-00-00")
    assert path.read_bytes() == b"\x89PNG\r\n\x1a\nCAP_BYTES"
    paths.append(path)
assert len(set(paths)) == len(paths) == 8, paths
PYTEST
then
  ok "concurrent capture-path calls keep all same-second screenshots"
else
  fail "concurrent capture-path calls lost screenshots or returned incorrect paths"
fi

cat >"$cap_fakebin/omasnap" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$cap_fakebin/omasnap"
cap_cancel_dir="$tmp_dir/cap_cancel_folder"
cap_cancel="$(PATH="$cap_fakebin" AEYE_SCREENSHOT_DIR="$cap_cancel_dir" XDG_RUNTIME_DIR="$tmp_dir/rt_cap2" "$ROOT/bin/aeye" capture-path 2>&1 || true)"
if [[ $cap_cancel == "CANCEL" && ! -d $cap_cancel_dir ]]; then
  ok "aeye capture-path cancel emits CANCEL without creating stray files in Aeye folder"
else
  fail "aeye capture-path cancel unexpected (out='$cap_cancel')"
fi

# A saved conversation can still point at the first crop after a second crop.
if command -v magick >/dev/null 2>&1; then
  first_crop="$(XDG_RUNTIME_DIR="$tmp_dir/crop-runtime" "$ROOT/bin/aeye" crop "$tmp_dir/test.png" '50x40+0+0')"
  second_crop="$(XDG_RUNTIME_DIR="$tmp_dir/crop-runtime" "$ROOT/bin/aeye" crop "$tmp_dir/test.png" '30x20+4+4')"
  if [[ $first_crop == OK$'\t'* && $second_crop == OK$'\t'* && $first_crop != "$second_crop" \
     && -s ${first_crop#*$'\t'} && -s ${second_crop#*$'\t'} ]]; then
    ok "a new crop preserves earlier images referenced by chat history"
  else
    fail "crop removed a screenshot still referenced by chat history"
  fi
fi

# 19c-19h. Static QML & Service contract guards for all requested UX changes
python3 -B - "$ROOT" <<'PY' \
  && ok "QML guards: error-detect removed, hidden msg actions, provider hide/restore, sticky prompts, inline gray suggestions, autoscaling & screenshots folder drawer" \
  || fail "QML feature regression guard failed"
import os, re, sys

root = sys.argv[1]
panel = open(os.path.join(root, "Panel.qml"), encoding="utf-8").read()
bar = open(os.path.join(root, "BarWidget.qml"), encoding="utf-8").read()
svc = open(os.path.join(root, "Service.qml"), encoding="utf-8").read()

# 19c. Error detect completely removed
for forbidden in ("id: recBanner", "computeRecommendedModel", "recommendedModelIdx", "recommendedCategoryLabel", "recCode:"):
    assert forbidden not in panel, f"Error-detect symbol still present in Panel.qml: {forbidden}"

# 19d. Hidden message actions (Select/Save/Copy behind message, pop up on click without double-toggle)
assert "property int revealedActionsTurn: -2" in panel, "revealedActionsTurn missing"
assert "function toggleMessageActions(" in panel, "toggleMessageActions missing"
assert "readonly property bool actionsShown:" in panel, "actionsShown missing"
assert "selectedText.length === 0) root.toggleMessageActions(" in panel, "TextEdit TapHandler guard missing"
# Ensure answerCard / pastAiCard do not have ancestor TapHandler double-toggling with TextEdit TapHandler
m_ans = re.search(r"id: answerCard\b(.*?)id: answerCol\b", panel, re.S)
assert m_ans and "TapHandler" not in m_ans.group(1) and "MouseArea" in m_ans.group(1), "answerCard must use background MouseArea, not ancestor TapHandler"
m_past = re.search(r"id: pastAiCard\b(.*?)id: pastAiCol\b", panel, re.S)
assert m_past and "TapHandler" not in m_past.group(1) and "MouseArea" in m_past.group(1), "pastAiCard must use background MouseArea, not ancestor TapHandler"
# saveDrawer lives in bottomSection (after middleScroll closes) so Save works from any message turn
assert panel.index("id: bottomSection") < panel.index("id: saveDrawer"), "saveDrawer must be inside bottomSection"

# 19e. Provider removal & restoration
for sym in ("hiddenProviders", "setProviderHidden", "isProviderHidden", "readyHudModels"):
    assert sym in panel, f"Panel.qml missing provider removal symbol: {sym}"
for sym in ("hiddenProviders", "isProviderHidden", "visibleProviderStatuses", "hiddenProviderStatuses", "requestSetProviderHidden"):
    assert sym in bar, f"BarWidget.qml missing provider removal symbol: {sym}"
assert "property var hiddenProviders: []" in svc and "requestSetProviderHidden" in svc, "Service.qml missing hiddenProviders wiring"

# 19f. Sticky prompts
for sym in ("property string stickyPrompt", "function setStickyPrompt(", "function toggleStickyPrompt(", "promptsDrawerOpen", "id: activeStickyPill"):
    assert sym in panel, f"Panel.qml missing sticky prompt symbol: {sym}"
assert "readonly property string stickyPrompt:" in bar and "requestSetStickyPrompt" in bar, "BarWidget.qml missing sticky prompt wiring"
assert "property string stickyPrompt:" in svc and "requestSetStickyPrompt" in svc, "Service.qml missing stickyPrompt wiring"

# 19g. Gray inline auto-suggestions in input field + no bulky chipsFlow underneath
for sym in ("inlineSuggestions", "activeGhostSuggestion", "matchingGhostSuffix", "function acceptGhostSuggestion(", "function cycleSuggestion(", "Keys.onTabPressed", "Keys.onUpPressed", "Keys.onDownPressed", "id: emptyGhostText", "id: suffixGhostText"):
    assert sym in panel, f"Panel.qml missing inline ghost suggestion symbol: {sym}"
assert "id: chipsFlow" not in panel, "Bulky chipsFlow underneath input bar must be removed"

# 19h. Lightweight autoscaling + previous screenshots folder icon & drawer
for sym in ("readonly property real uiScale:", "function sp(", "function fs(", "id: shotsFolderBtn", "id: screenshotsDrawer", "screenshotsDrawerOpen", "list-screenshots", "open-screenshots-dir", "screenshotsDirDisplay", "id: shotsFlick"):
    assert sym in panel, f"Panel.qml missing autoscaling / screenshots drawer symbol: {sym}"

# 19i. Regression guards for docked uiScale, watch dedup, saveTargetTurn, all-hidden providers, sticky initial analyze & contentWidth suffix
assert "win.screen && win.screen.width" in panel, "uiScale must read screen dimensions so docked mode does not collapse scale"
assert "lastComposedPath" in panel and "lastComposedMs" in panel, "Panel.qml must deduplicate watch events against recent compose() captures"
assert "saveTargetTurn" in panel and "root.saveTargetTurn === 999999" in panel and "root.saveTargetTurn === turnIdx" in panel, "saveDrawer ownership must be isolated per message turn"
assert "function startInitialAnalyze(" in panel and "showingStickyPlaceholder" in panel, "stickyPrompt must apply across initial analyze and align with emptyGhostText"
assert "Math.ceil(draftInput.contentWidth)" in panel, "suffixGhostText must align via reactive draftInput.contentWidth"
assert "model: root.modelPickerOpen ? root.readyHudModels : []" in panel, "HUD picker must use ready models only"
assert "return filtered.length > 0 ? filtered : fallback" not in bar, "BarWidget.qml must not resurrect hidden fallback providers when all are hidden"
assert "tipAutoScan:" in bar and "suggests switching to the best active AI model" not in bar, "BarWidget.qml must not advertise removed error-detect switch banner"

# 19j. Specialist hint, terminal handoff, answer actions, and fixed screenshot tools
assert "id: specialistHintRow" in panel and "function updateSpecialistHint(" in panel, "Panel.qml missing subtle specialist model hint"
assert "hintBetterCode" in panel and "hintSwitch" in panel, "Panel.qml missing localized specialist hint keys"
assert 'Quickshell.execDetached([binPath(), "terminal", text])' in panel, "openTerminal must launch detached"
m_term = re.search(r"function openTerminal\([^)]*\)\s*\{(.*?)\n  \}", panel, re.S)
assert m_term and "closeWindow()" in m_term.group(1), "openTerminal must close Aeye HUD immediately"
assert "id: answerActionsBar" in panel and "id: pastActionsBar" in panel, "Select/Save/Copy must live in bottom action bars inside answerCard and pastAiCard"
assert "id: ansHeaderRight" not in panel and "id: pastAiHeaderRight" not in panel, "Select/Save/Copy must no longer sit in top message header row"
assert "previewOpen" not in panel and "anchors.top: shotSection.bottom" in panel, "Screenshot must stay above the scrolling transcript"
assert 'markIcon: modelData.id' in panel and 'prominent: modelData.id === "crop"' in panel, "Screenshot tools must use icons and highlight Crop"
assert "prompt: root.activeTurnSticky" in panel and "sticky: activeTurnSticky" in panel, "Show the prompt that was used even if the active pin changes"
PY

# 19k. aeye terminal copies payload, launches omarchy-agent detached, and focuses the new Hyprland window
TERM_BIN="$tmp_dir/mock-term-bin"
mkdir -p "$TERM_BIN"
TERM_STATE="$tmp_dir/term-state"
mkdir -p "$TERM_STATE"
cat > "$TERM_BIN/wl-copy" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" > "$TERM_STATE/wl-args"
cat > "$TERM_STATE/wl-body"
EOF
cat > "$TERM_BIN/omarchy-agent" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" > "$TERM_STATE/agent-args"
touch "$TERM_STATE/spawned"
EOF
cat > "$TERM_BIN/hyprctl" <<EOF
#!/usr/bin/env bash
if [[ \$1 == "clients" && \$2 == "-j" ]]; then
  if [[ -f "$TERM_STATE/polled" ]]; then
    echo '[{"address":"0x111","class":"kitty"},{"address":"0x333","class":"other-agent"},{"address":"0x222","class":"org.omarchy.agent"}]'
  elif [[ -f "$TERM_STATE/spawned" ]]; then
    touch "$TERM_STATE/polled"
    echo '[{"address":"0x111","class":"kitty"},{"address":"0x333","class":"other-agent"}]'
  else
    echo '[{"address":"0x111","class":"kitty"}]'
  fi
  exit 0
fi
if [[ \$1 == "dispatch" && \$2 == "focuswindow" ]]; then
  printf '%s' "\$3" > "$TERM_STATE/focused"
  exit 0
fi
exit 0
EOF
chmod +x "$TERM_BIN/wl-copy" "$TERM_BIN/omarchy-agent" "$TERM_BIN/hyprctl"
PATH="$TERM_BIN:$PATH" HYPRLAND_INSTANCE_SIGNATURE="test-sig" "$ROOT/bin/aeye" terminal "hello-terminal-handoff"
if [[ "$(cat "$TERM_STATE/wl-args" 2>/dev/null)" == "--type text/plain" ]] \
  && [[ "$(cat "$TERM_STATE/wl-body" 2>/dev/null)" == "hello-terminal-handoff" ]] \
  && grep -q "hello-terminal-handoff" "$TERM_STATE/agent-args" 2>/dev/null \
  && [[ "$(cat "$TERM_STATE/focused" 2>/dev/null)" == "address:0x222" ]]; then
  ok "aeye terminal launches omarchy-agent detached and focuses spawned window in Hyprland"
else
  fail "aeye terminal follow failed: focused=$(cat "$TERM_STATE/focused" 2>/dev/null) args=$(cat "$TERM_STATE/agent-args" 2>/dev/null)"
fi

if [[ -x /usr/lib/qt6/bin/qmltestrunner && -f "$ROOT/tests/tst_hud_interactions.qml" ]]; then
  if QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input "$ROOT/tests/tst_hud_interactions.qml" >/dev/null 2>&1; then
    ok "Qt 6.12 qmltestrunner HUD interaction tests (click-reveal, drag-select, saveTargetTurn, Tab/Right/Up/Down ghost + sticky, no-jitter provider ×)"
  else
    fail "Qt 6.12 qmltestrunner HUD interaction tests failed"
  fi
fi

echo ""
echo "Results: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
