#!/usr/bin/env python3
"""Stream NDJSON output from agy, grok, or claude into live Aeye IPC lines + final raw file.

Emits tab-separated lines to stdout (flushed immediately):
  STEP\t<short progress status>
  THINK\t<json string chunk>
  DELTA\t<json string chunk>

Writes the complete extracted response text to <out_file> at EOF.
"""

import json
import os
import sys


def emit(kind, payload):
    sys.stdout.write(f"{kind}\t{payload}\n")
    sys.stdout.flush()


def _extract_err(val):
    if isinstance(val, dict):
        return str(val.get("message") or val.get("error") or val)
    return str(val or "")


def _fail_stream(out_path, msg):
    clean = " ".join(_extract_err(msg or "CLI error").splitlines()).strip() or "CLI error"
    sys.stderr.write(clean + "\n")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("")
    sys.exit(1)


def handle_agy(out_path):
    chunks = []
    final_response = ""
    plain_lines = []
    seen_json_event = False
    error_msg = ""

    for line in sys.stdin:
        s = line.strip()
        if not s:
            continue
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            # Buffer non-JSON lines; only treat as fallback response if no JSON stream ever arrives
            plain_lines.append(line)
            continue
        if not isinstance(ev, dict):
            continue

        etype = ev.get("event", "")
        if etype:
            seen_json_event = True
        if etype == "init":
            model = (ev.get("init") or {}).get("model", "")
            emit("STEP", f"Connected to {model}" if model else "Model initialized")
        elif etype == "step_update":
            su = ev.get("step_update") or {}
            stype = su.get("step_type", "")
            state = su.get("state", "")
            usage = su.get("usage") or {}
            think_tok = usage.get("thinking_tokens", 0) or 0
            su_err = _extract_err(su.get("error")).strip()
            if su_err:
                error_msg = su_err

            if stype == "tool":
                tname = su.get("tool_name", "tool")
                dur = su.get("duration_seconds")
                if state == "ACTIVE":
                    if tname in ("read_file", "view_file"):
                        emit("STEP", "Inspecting screenshot pixels…")
                    else:
                        emit("STEP", f"Running {tname}…")
                elif state == "DONE":
                    if tname in ("read_file", "view_file"):
                        dtxt = f" ({dur:.1f}s)" if isinstance(dur, (int, float)) else ""
                        emit("STEP", f"Screenshot loaded{dtxt} — reasoning…")
            elif stype == "agent_response":
                delta = su.get("text_delta")
                thinking_delta = su.get("thinking_delta") or su.get("reasoning_delta")
                if isinstance(thinking_delta, str) and thinking_delta:
                    emit("THINK", json.dumps(thinking_delta))
                if isinstance(delta, str) and delta:
                    chunks.append(delta)
                    emit("DELTA", json.dumps(delta))
                elif state == "DONE" and think_tok > 0 and not chunks:
                    emit("STEP", f"Visual analysis ({think_tok} thinking tokens)…")
        elif etype == "result":
            res = ev.get("result") or {}
            status = str(res.get("status") or "").upper()
            err = _extract_err(res.get("error")).strip()
            resp = res.get("response")
            if status in ("ERROR", "CANCELED", "INTERRUPTED", "INVALID") or (
                err and not (isinstance(resp, str) and resp.strip())
            ):
                _fail_stream(out_path, err or error_msg or f"agy exited with status {status or 'ERROR'}")
            if isinstance(resp, str) and resp.strip():
                final_response = resp.strip()

    text = final_response or "".join(chunks).strip()
    if not text:
        if seen_json_event and error_msg:
            _fail_stream(out_path, error_msg)
        if plain_lines:
            raw_plain = "".join(plain_lines).strip()
            low_plain = raw_plain.lower()
            if any(k in low_plain for k in ("credit", "quota", "balance", "rate limit", "token", "error id:", "error:", "failed", "unauthorized")):
                _fail_stream(out_path, raw_plain)
            elif raw_plain:
                text = raw_plain
                emit("DELTA", json.dumps(text))
        if not text:
            _fail_stream(out_path, error_msg or "agy returned no response")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(text)


def handle_grok(out_path):
    chunks = []
    raw_lines = []
    seen_text = False

    for line in sys.stdin:
        s = line.strip()
        if not s:
            continue
        raw_lines.append(s)
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            continue
        if not isinstance(ev, dict):
            continue

        etype = ev.get("type", "")
        if etype == "error":
            err = ev.get("error") or ev.get("message") or ev.get("data")
            if isinstance(err, dict):
                err = err.get("message") or str(err)
            _fail_stream(out_path, err or "Grok CLI error")
        elif etype == "text":
            data = ev.get("data", "")
            if isinstance(data, str) and data:
                if not seen_text:
                    seen_text = True
                    emit("STEP", "Streaming response…")
                chunks.append(data)
                emit("DELTA", json.dumps(data))
        elif etype in ("thinking", "reasoning"):
            data = ev.get("data", "")
            if isinstance(data, str) and data:
                emit("THINK", json.dumps(data))
        elif etype == "tool_call":
            tname = ev.get("name", "read_file")
            if tname == "read_file":
                emit("STEP", "Inspecting screenshot pixels…")
            else:
                emit("STEP", f"Running {tname}…")
        elif etype == "usage":
            rtok = ((ev.get("usage") or {}).get("reasoning_tokens") or 0)
            if rtok > 0 and not seen_text:
                emit("STEP", f"Visual reasoning ({rtok} tokens)…")
        elif etype == "end":
            if ev.get("is_error") or ev.get("error"):
                err = ev.get("error") or ev.get("result")
                if isinstance(err, dict):
                    err = err.get("message") or str(err)
                _fail_stream(out_path, err or "Grok CLI error")
            res = ev.get("result")
            if isinstance(res, str) and res.strip() and not chunks:
                chunks.append(res.strip())

    text = "".join(chunks).strip()
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(text)


def handle_claude(out_path):
    chunks = []
    assistant_texts = []
    final_response = ""
    error_msg = ""
    seen_text = False

    for line in sys.stdin:
        s = line.strip()
        if not s:
            continue
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            continue
        if not isinstance(ev, dict):
            continue

        etype = ev.get("type", "")
        if etype == "system":
            if ev.get("subtype") == "init":
                model = ev.get("model", "")
                emit("STEP", f"Connected to {model}" if model else "Model initialized")
        elif etype == "stream_event":
            inner = ev.get("event") or {}
            itype = inner.get("type", "")
            if itype == "content_block_start":
                cb = inner.get("content_block") or {}
                cb_type = cb.get("type")
                if cb_type == "tool_use":
                    tname = cb.get("name", "tool")
                    if tname == "Read":
                        emit("STEP", "Inspecting screenshot pixels…")
                    else:
                        emit("STEP", f"Running {tname}…")
                elif cb_type == "text" and chunks and not chunks[-1].endswith(("\n", " ")):
                    chunks.append("\n\n")
                    emit("DELTA", json.dumps("\n\n"))
            elif itype == "content_block_delta":
                delta = inner.get("delta") or {}
                dtype = delta.get("type", "")
                if dtype == "thinking_delta":
                    t_chunk = delta.get("thinking")
                    if isinstance(t_chunk, str) and t_chunk:
                        emit("THINK", json.dumps(t_chunk))
                elif dtype == "text_delta":
                    t_chunk = delta.get("text")
                    if isinstance(t_chunk, str) and t_chunk:
                        if not seen_text:
                            seen_text = True
                            emit("STEP", "Streaming response…")
                        chunks.append(t_chunk)
                        emit("DELTA", json.dumps(t_chunk))
        elif etype == "assistant":
            msg = ev.get("message") or {}
            blocks = msg.get("content") or []
            texts = [
                b.get("text", "")
                for b in blocks
                if isinstance(b, dict) and b.get("type") == "text" and b.get("text")
            ]
            joined = "".join(texts).strip()
            if ev.get("is_api_error_message") or ev.get("error"):
                err_val = joined or _extract_err(ev.get("error")).strip()
                if err_val:
                    error_msg = err_val
            elif joined:
                assistant_texts.append(joined)
        elif etype == "result":
            resp = ev.get("result")
            if ev.get("is_error"):
                err = resp.strip() if isinstance(resp, str) and resp.strip() else (error_msg or "Claude CLI error")
                _fail_stream(out_path, err)
            if isinstance(resp, str) and resp.strip():
                final_response = resp.strip()

    text = final_response or "".join(chunks).strip() or "\n".join(assistant_texts).strip()
    if not text and error_msg:
        _fail_stream(out_path, error_msg)
    if text and not chunks:
        emit("DELTA", json.dumps(text))
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(text)


def handle_qwen(out_path):
    """Parse Qwen Code (`qwen -o stream-json --include-partial-messages`) or Gemini CLI stream-json."""
    chunks = []
    assistant_texts = []
    plain_lines = []
    final_response = ""
    error_msg = ""
    seen_json = False
    seen_text = False

    for line in sys.stdin:
        s = line.strip()
        if not s:
            continue
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            plain_lines.append(line)
            continue
        if not isinstance(ev, dict):
            continue
        seen_json = True

        etype = ev.get("type", "")
        if etype == "system":
            if ev.get("subtype") == "init":
                model = ev.get("model", "")
                emit("STEP", f"Connected to {model}" if model else "Model initialized")
        elif etype == "init":
            model = ev.get("model", "")
            emit("STEP", f"Connected to {model}" if model else "Model initialized")
        elif etype == "stream_event":
            inner = ev.get("event") or {}
            itype = inner.get("type", "")
            if itype == "content_block_start":
                cb = inner.get("content_block") or {}
                if cb.get("type") == "tool_use":
                    tname = cb.get("name", "tool")
                    emit("STEP", "Inspecting screenshot pixels…" if "read" in tname.lower() else f"Running {tname}…")
                elif cb.get("type") == "text" and chunks and not chunks[-1].endswith(("\n", " ")):
                    chunks.append("\n\n")
                    emit("DELTA", json.dumps("\n\n"))
            elif itype == "content_block_delta":
                delta = inner.get("delta") or {}
                dtype = delta.get("type", "")
                if dtype == "thinking_delta":
                    t_chunk = delta.get("thinking")
                    if isinstance(t_chunk, str) and t_chunk:
                        emit("THINK", json.dumps(t_chunk))
                elif dtype == "text_delta":
                    t_chunk = delta.get("text")
                    if isinstance(t_chunk, str) and t_chunk:
                        if not seen_text:
                            seen_text = True
                            emit("STEP", "Streaming response…")
                        chunks.append(t_chunk)
                        emit("DELTA", json.dumps(t_chunk))
        elif etype == "message":
            if ev.get("role") == "assistant":
                content = ev.get("content", "")
                if isinstance(content, str) and content:
                    if not seen_text:
                        seen_text = True
                        emit("STEP", "Streaming response…")
                    chunks.append(content)
                    emit("DELTA", json.dumps(content))
        elif etype == "tool_use":
            tname = ev.get("tool_name") or ev.get("name") or "tool"
            emit("STEP", "Inspecting screenshot pixels…" if "read" in str(tname).lower() else f"Running {tname}…")
        elif etype == "assistant":
            msg = ev.get("message") or {}
            blocks = msg.get("content") or []
            if isinstance(blocks, str) and blocks.strip():
                assistant_texts.append(blocks.strip())
            elif isinstance(blocks, list):
                texts = [
                    b.get("text", "")
                    for b in blocks
                    if isinstance(b, dict) and b.get("type") == "text" and b.get("text")
                ]
                joined = "".join(texts).strip()
                if ev.get("is_api_error_message") or ev.get("error"):
                    err_val = joined or _extract_err(ev.get("error")).strip()
                    if err_val:
                        error_msg = err_val
                elif joined:
                    assistant_texts.append(joined)
        elif etype == "error":
            err = _extract_err(ev.get("error") or ev.get("message") or ev.get("data")).strip()
            if err:
                error_msg = err
        elif etype == "result":
            status = str(ev.get("status") or "").lower()
            if ev.get("is_error") or status == "error":
                err = _extract_err(ev.get("error") or ev.get("result") or error_msg).strip()
                _fail_stream(out_path, err or "CLI error")
            resp = ev.get("result") or ev.get("response")
            if isinstance(resp, str) and resp.strip():
                final_response = resp.strip()

    text = final_response or "".join(chunks).strip() or "\n".join(assistant_texts).strip()
    if not text:
        if seen_json:
            _fail_stream(out_path, error_msg or "CLI returned no response")
        if plain_lines:
            text = "".join(plain_lines).strip()
            if text:
                emit("DELTA", json.dumps(text))
    elif text and not chunks:
        emit("DELTA", json.dumps(text))
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(text)


def handle_opencode(out_path):
    """Parse OpenCode (`opencode run --format json`) NDJSON events."""
    chunks = []
    plain_lines = []
    seen_json = False
    seen_text = False
    error_msg = ""

    for line in sys.stdin:
        s = line.strip()
        if not s:
            continue
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            plain_lines.append(line)
            continue
        if not isinstance(ev, dict):
            continue
        seen_json = True

        etype = str(ev.get("type") or "").lower()
        part = ev.get("part") if isinstance(ev.get("part"), dict) else {}
        if etype == "error" or ev.get("error"):
            err = _extract_err(ev.get("error") or part.get("error") or ev.get("message")).strip()
            if err:
                error_msg = err
        elif etype == "text" or part.get("type") == "text":
            txt = part.get("text") or ev.get("text") or ""
            if isinstance(txt, str) and txt:
                if not seen_text:
                    seen_text = True
                    emit("STEP", "Streaming response…")
                chunks.append(txt)
                emit("DELTA", json.dumps(txt))
        elif etype in ("reasoning", "thinking") or part.get("type") == "reasoning":
            rtxt = part.get("text") or ev.get("text") or ""
            if isinstance(rtxt, str) and rtxt:
                emit("THINK", json.dumps(rtxt))
        elif etype == "tool_use" or part.get("type") == "tool":
            tname = part.get("tool") or ev.get("tool") or "tool"
            emit("STEP", f"Running {tname}…")

    text = "".join(chunks).strip()
    if not text:
        if seen_json:
            _fail_stream(out_path, error_msg or "OpenCode returned no response")
        if plain_lines:
            text = "".join(plain_lines).strip()
            if text:
                emit("DELTA", json.dumps(text))
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(text)


def main():
    if len(sys.argv) < 3:
        sys.exit(2)
    provider = sys.argv[1]
    out_path = sys.argv[2]
    if provider == "agy":
        handle_agy(out_path)
    elif provider == "grok":
        handle_grok(out_path)
    elif provider == "claude":
        handle_claude(out_path)
    elif provider in ("qwen", "gemini"):
        handle_qwen(out_path)
    elif provider == "opencode":
        handle_opencode(out_path)
    else:
        data = sys.stdin.read().strip()
        with open(out_path, "w", encoding="utf-8") as f:
            f.write(data)


if __name__ == "__main__":
    main()
