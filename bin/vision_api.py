#!/usr/bin/env python3
"""Direct HTTPS vision API client for Gemini, Anthropic, xAI (Grok), and OpenAI.

Uses only the Python standard library so Aeye works on any Omarchy system
even when a vendor's CLI agent is not installed. Supports `--stream <out_file>`
to emit live `STEP\t`, `THINK\t`, and `DELTA\t` chunks directly to the Aeye HUD
in a single network roundtrip (no extra tool-call turn needed to read the image),
and `--resolve <vendor> <model>` to report the exact API model ID invoked.
"""

import base64
import json
import os
import pathlib
import shutil
import sys
import urllib.error
import urllib.parse
import urllib.request


TIMEOUT_SEC = 65
MAX_RESPONSE_BYTES = 2 * 1024 * 1024
MAX_TOKENS = 2048


def emit(kind: str, payload: str) -> None:
    sys.stdout.write(f"{kind}\t{payload}\n")
    sys.stdout.flush()


def _clean_err(msg: str) -> str:
    return " ".join(str(msg or "").splitlines()).strip()


def _format_http_err(exc: urllib.error.HTTPError) -> str:
    body = ""
    try:
        body = exc.read(4096).decode("utf-8", errors="replace")
        parsed = json.loads(body)
        if isinstance(parsed, list) and parsed and isinstance(parsed[0], dict):
            parsed = parsed[0]
        if isinstance(parsed, dict):
            err = parsed.get("error")
            if isinstance(err, dict) and err.get("message"):
                body = str(err["message"])
            elif isinstance(err, str) and err.strip():
                body = err
    except Exception:
        pass
    clean = _clean_err(body) or _clean_err(getattr(exc, "reason", ""))
    return f"HTTP {exc.code}: {clean}"[:220]


def detect_image_mime(raw: bytes) -> str:
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if raw.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if len(raw) >= 12 and raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
        return "image/webp"
    if raw.startswith((b"GIF87a", b"GIF89a")):
        return "image/gif"
    return "image/png"


def post_json(url, headers, payload):
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT_SEC) as resp:
            raw = resp.read(MAX_RESPONSE_BYTES)
            return json.loads(raw.decode("utf-8", errors="replace"))
    except urllib.error.HTTPError as exc:
        sys.stderr.write(_format_http_err(exc) + "\n")
        sys.exit(1)
    except Exception as exc:
        sys.stderr.write(f"API request failed: {_clean_err(exc)}\n")
        sys.exit(1)


def iter_sse_json(lines):
    """Yield parsed JSON objects from an SSE byte or text line stream."""
    data_buf: list[str] = []

    def _flush():
        if not data_buf:
            return None, False
        body = "\n".join(data_buf).strip()
        data_buf.clear()
        if not body:
            return None, False
        if body == "[DONE]":
            return None, True
        try:
            return json.loads(body), False
        except json.JSONDecodeError:
            return None, False

    for raw_line in lines:
        line = (
            raw_line.decode("utf-8", errors="replace")
            if isinstance(raw_line, (bytes, bytearray))
            else str(raw_line)
        )
        line = line.rstrip("\r\n")
        if not line:
            ev, done = _flush()
            if done:
                return
            if ev is not None:
                yield ev
            continue
        if line.startswith(":"):
            continue
        if line.startswith("data:"):
            piece = line[5:]
            if piece.startswith(" "):
                piece = piece[1:]
            stripped = piece.strip()
            if stripped == "[DONE]":
                ev, _ = _flush()
                if ev is not None:
                    yield ev
                return
            if not data_buf:
                try:
                    yield json.loads(stripped)
                    continue
                except json.JSONDecodeError:
                    pass
            data_buf.append(piece)

    ev, done = _flush()
    if not done and ev is not None:
        yield ev


def resolve_gemini_model(model: str) -> str:
    m = (model or "").strip()
    low = m.lower()
    if not low or low.startswith("gemini-3.8-flash"):
        return "gemini-2.5-flash"
    if low.startswith("gemini-4-") or low.startswith("gemini-pro-orchestrator"):
        return "gemini-2.5-pro"
    return m


def resolve_anthropic_model(model: str) -> str:
    m = (model or "").strip()
    low = m.lower()
    if low.startswith("claude-opus-5-5"):
        return "claude-opus-4-20250514"
    if not low or low.startswith("claude-sonnet-5-5"):
        return "claude-sonnet-4-20250514"
    return m


def resolve_xai_model(model: str) -> str:
    m = (model or "").strip()
    if not m or m == "grok-4.7-build-fast":
        return "grok-4.7"
    if m == "grok-4-1-fast-non-reasoning":
        return "grok-4.20-0309-non-reasoning"
    return m


def resolve_openai_model(model: str) -> str:
    m = (model or "").strip()
    if not m:
        return "gpt-4o-mini"
    if m.startswith("gpt-oss"):
        return "gpt-4o"
    return m


def _normalize_openai_base_url(url: str) -> str:
    u = str(url or "").strip().rstrip("/")
    if not u:
        return ""
    if not u.startswith(("http://", "https://")):
        u = "http://" + u
    if u.endswith("/chat/completions"):
        u = u[: -len("/chat/completions")].rstrip("/")
    if not u.endswith("/v1") and "/v1/" not in u:
        u = u + "/v1"
    return u


def _endpoint_host_label(url: str, fallback_name: str = "") -> str:
    try:
        p = urllib.parse.urlparse(url)
        host = p.netloc or url
    except Exception:
        host = url
    if fallback_name:
        return f"{fallback_name} ({host})"
    return host


def discover_local_config() -> dict:
    """Discover local/LAN OpenAI-compatible LLM endpoints and models from documented user configs."""
    cfg_dir = pathlib.Path(os.environ.get("XDG_CONFIG_HOME") or (pathlib.Path.home() / ".config"))
    aeye_cfg = cfg_dir / "omarchy" / "aeye.json"
    aeye_keys = cfg_dir / "omarchy" / "aeye-keys.json"

    explicit_url = ""
    explicit_key = ""
    if aeye_cfg.is_file():
        try:
            data = json.loads(aeye_cfg.read_text(encoding="utf-8", errors="replace"))
            if isinstance(data, dict):
                explicit_url = str(data.get("localEndpoint") or "").strip()
        except Exception:
            pass
    if aeye_keys.is_file():
        try:
            kdata = json.loads(aeye_keys.read_text(encoding="utf-8", errors="replace"))
            if isinstance(kdata, dict):
                explicit_key = str(kdata.get("local") or "").strip()
        except Exception:
            pass

    env_url = (
        os.environ.get("AEYE_LOCAL_URL")
        or os.environ.get("LOCAL_LLM_BASE_URL")
        or os.environ.get("OLLAMA_HOST")
        or ""
    ).strip()
    env_key = (os.environ.get("AEYE_LOCAL_API_KEY") or os.environ.get("LOCAL_LLM_API_KEY") or "").strip()

    models: list[dict] = []
    seen_ids: set[str] = set()
    discovered_url = ""
    discovered_key = ""
    discovered_label = ""

    # 1. Read ~/.qwen/settings.json (local/LAN OpenAI-compatible providers configured for Qwen Code)
    qwen_cfg = pathlib.Path.home() / ".qwen" / "settings.json"
    if qwen_cfg.is_file():
        try:
            qd = json.loads(qwen_cfg.read_text(encoding="utf-8", errors="replace"))
            qenv = qd.get("env") if isinstance(qd.get("env"), dict) else {}
            provs = (qd.get("modelProviders") or {}).get("openai") or []
            if isinstance(provs, list):
                for entry in provs:
                    if not isinstance(entry, dict):
                        continue
                    mid = str(entry.get("id") or "").strip()
                    burl = _normalize_openai_base_url(str(entry.get("baseUrl") or ""))
                    if not mid or not burl:
                        continue
                    name = str(entry.get("name") or mid).strip()
                    ekey_name = str(entry.get("envKey") or "").strip()
                    ekey = str(qenv.get(ekey_name) or os.environ.get(ekey_name, "") or "").strip() if ekey_name else ""
                    gcfg = entry.get("generationConfig") if isinstance(entry.get("generationConfig"), dict) else {}
                    mods = gcfg.get("modalities") if isinstance(gcfg.get("modalities"), dict) else {}
                    has_vision = bool(mods.get("image") is True or "vision" in mid.lower() or "-vl" in mid.lower())
                    if not discovered_url:
                        discovered_url = burl
                        discovered_key = ekey
                        discovered_label = _endpoint_host_label(burl, "Local")
                    if mid not in seen_ids:
                        seen_ids.add(mid)
                        models.append({
                            "id": mid,
                            "label": name,
                            "baseUrl": burl,
                            "apiKey": ekey,
                            "vision": has_vision,
                            "source": "qwen",
                        })
            m_obj = qd.get("model") if isinstance(qd.get("model"), dict) else {}
            if not discovered_url and m_obj.get("baseUrl"):
                discovered_url = _normalize_openai_base_url(str(m_obj.get("baseUrl") or ""))
                discovered_label = _endpoint_host_label(discovered_url, "Local")
        except Exception:
            pass

    # 2. Read ~/.config/opencode/opencode.json (OpenAI-compatible providers configured for OpenCode)
    oc_cfg = cfg_dir / "opencode" / "opencode.json"
    if oc_cfg.is_file():
        try:
            od = json.loads(oc_cfg.read_text(encoding="utf-8", errors="replace"))
            oprov = od.get("provider") if isinstance(od.get("provider"), dict) else {}
            for pkey, pval in oprov.items():
                if not isinstance(pval, dict):
                    continue
                opts = pval.get("options") if isinstance(pval.get("options"), dict) else {}
                burl = _normalize_openai_base_url(str(opts.get("baseURL") or opts.get("baseUrl") or ""))
                if not burl:
                    continue
                pname = str(pval.get("name") or pkey).strip()
                pkey_val = str(opts.get("apiKey") or "").strip()
                if not discovered_url:
                    discovered_url = burl
                    discovered_key = pkey_val
                    discovered_label = _endpoint_host_label(burl, pname)
                omods = pval.get("models") if isinstance(pval.get("models"), dict) else {}
                for mid, mval in omods.items():
                    mid = str(mid or "").strip()
                    if not mid or mid in seen_ids:
                        continue
                    mname = str((mval or {}).get("name") if isinstance(mval, dict) else mid).strip() or mid
                    has_vision = "vision" in mid.lower() or "-vl" in mid.lower() or "vision" in mname.lower()
                    seen_ids.add(mid)
                    models.append({
                        "id": mid,
                        "label": mname,
                        "baseUrl": burl,
                        "apiKey": pkey_val,
                        "vision": has_vision,
                        "source": "opencode",
                        "providerSlug": str(pkey),
                    })
        except Exception:
            pass

    base_url = _normalize_openai_base_url(explicit_url or env_url or discovered_url)
    api_key = explicit_key or env_key or discovered_key
    label = ""
    if explicit_url:
        label = _endpoint_host_label(base_url, "Local")
    elif env_url:
        label = _endpoint_host_label(base_url, "Local")
    elif discovered_url:
        label = discovered_label or _endpoint_host_label(base_url, "Local")
    elif shutil.which("ollama"):
        base_url = "http://127.0.0.1:11434/v1"
        label = "Ollama (127.0.0.1:11434)"

    # Prefer vision-capable models first
    models.sort(key=lambda m: (0 if m.get("vision") else 1, m.get("id", "")))
    return {
        "ready": bool(base_url),
        "baseUrl": base_url,
        "apiKey": api_key,
        "label": label,
        "models": models,
    }


def resolve_local_model(model: str, local_cfg: dict | None = None) -> tuple[str, str, str]:
    """Resolve a model ID against discovered local configs; returns (model_id, base_url, api_key)."""
    cfg = local_cfg if local_cfg is not None else discover_local_config()
    raw = (model or "").strip()
    low = raw.lower()
    # Strip optional provider prefix like "rog-3090/qwen3.6-35b-vision" or "local/..."
    bare = raw.split("/", 1)[1] if "/" in raw else raw
    bare_low = bare.lower()
    mods = cfg.get("models") or []

    # 1. Exact match (preferring vision variant if user passed non-vision shorthand)
    for m in mods:
        if m["id"].lower() in (low, bare_low):
            return m["id"], m.get("baseUrl") or cfg["baseUrl"], m.get("apiKey") or cfg["apiKey"]
    # 2. Prefix match (e.g. "qwen3.6" -> "qwen3.6-35b-vision" because vision models are sorted first)
    if bare_low:
        for m in mods:
            if m["id"].lower().startswith(bare_low):
                return m["id"], m.get("baseUrl") or cfg["baseUrl"], m.get("apiKey") or cfg["apiKey"]
    # 3. Default to first discovered model if empty
    if not bare and mods:
        m0 = mods[0]
        return m0["id"], m0.get("baseUrl") or cfg["baseUrl"], m0.get("apiKey") or cfg["apiKey"]
    return bare or raw, cfg.get("baseUrl", ""), cfg.get("apiKey", "")


def resolve_qwen_model(model: str) -> str:
    m = (model or "").strip()
    low = m.lower()
    if not low:
        return "qwen-vl-max"
    if low == "qwen-vl-max-latest":
        return "qwen-vl-max"
    return m


def resolve_model(vendor: str, model: str) -> str:
    v = (vendor or "").strip().lower()
    if v == "gemini":
        return resolve_gemini_model(model)
    if v == "anthropic":
        return resolve_anthropic_model(model)
    if v == "xai":
        return resolve_xai_model(model)
    if v == "openai":
        return resolve_openai_model(model)
    if v == "qwen":
        return resolve_qwen_model(model)
    if v == "local":
        resolved, _, _ = resolve_local_model(model)
        return resolved
    return (model or "").strip()


def consume_gemini_sse(lines, emit_fn=emit) -> str:
    chunks: list[str] = []
    seen_text = False
    try:
        for ev in iter_sse_json(lines):
            if isinstance(ev, list):
                ev = ev[0] if ev and isinstance(ev[0], dict) else None
            if not isinstance(ev, dict):
                continue
            if isinstance(ev.get("error"), dict):
                msg = _clean_err(ev["error"].get("message") or ev["error"])
                if not chunks:
                    raise RuntimeError(f"Gemini stream error: {msg}")
                break
            candidates = ev.get("candidates") or []
            for cand in candidates:
                if not isinstance(cand, dict):
                    continue
                parts = (cand.get("content") or {}).get("parts") or []
                for part in parts:
                    if not isinstance(part, dict):
                        continue
                    txt = part.get("text")
                    if not isinstance(txt, str) or not txt:
                        continue
                    if part.get("thought") is True:
                        emit_fn("THINK", json.dumps(txt))
                        continue
                    if not seen_text:
                        seen_text = True
                        emit_fn("STEP", "Streaming response…")
                    chunks.append(txt)
                    emit_fn("DELTA", json.dumps(txt))
    except Exception:
        if not chunks:
            raise
    return "".join(chunks).strip()


def consume_anthropic_sse(lines, emit_fn=emit) -> str:
    chunks: list[str] = []
    seen_text = False
    try:
        for ev in iter_sse_json(lines):
            if not isinstance(ev, dict):
                continue
            etype = ev.get("type", "")
            if etype == "error":
                err = ev.get("error") or {}
                msg = _clean_err(err.get("message") if isinstance(err, dict) else err)
                if not chunks:
                    raise RuntimeError(f"Anthropic stream error: {msg or 'unknown error'}")
                break
            if etype == "content_block_delta":
                delta = ev.get("delta") or {}
                dtype = delta.get("type", "")
                if dtype == "thinking_delta":
                    t_chunk = delta.get("thinking")
                    if isinstance(t_chunk, str) and t_chunk:
                        emit_fn("THINK", json.dumps(t_chunk))
                elif dtype == "text_delta":
                    t_chunk = delta.get("text")
                    if isinstance(t_chunk, str) and t_chunk:
                        if not seen_text:
                            seen_text = True
                            emit_fn("STEP", "Streaming response…")
                        chunks.append(t_chunk)
                        emit_fn("DELTA", json.dumps(t_chunk))
            elif etype == "message_stop":
                break
    except Exception:
        if not chunks:
            raise
    return "".join(chunks).strip()


def consume_openai_sse(lines, emit_fn=emit) -> str:
    chunks: list[str] = []
    seen_text = False
    try:
        for ev in iter_sse_json(lines):
            if not isinstance(ev, dict):
                continue
            if ev.get("error"):
                err = ev.get("error")
                msg = _clean_err(err.get("message") if isinstance(err, dict) else err)
                if not chunks:
                    raise RuntimeError(f"Stream error: {msg or 'unknown error'}")
                break
            choices = ev.get("choices") or []
            if not choices:
                continue
            delta = (choices[0] if isinstance(choices[0], dict) else {}).get("delta") or {}
            r_chunk = delta.get("reasoning_content") or delta.get("reasoning")
            if isinstance(r_chunk, str) and r_chunk:
                emit_fn("THINK", json.dumps(r_chunk))
            t_chunk = delta.get("content")
            if isinstance(t_chunk, str) and t_chunk:
                if not seen_text:
                    seen_text = True
                    emit_fn("STEP", "Streaming response…")
                chunks.append(t_chunk)
                emit_fn("DELTA", json.dumps(t_chunk))
    except Exception:
        if not chunks:
            raise
    return "".join(chunks).strip()


def _post_sse(url, headers, payload, consumer) -> str:
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT_SEC) as resp:
            return consumer(resp)
    except urllib.error.HTTPError as exc:
        sys.stderr.write(_format_http_err(exc) + "\n")
        sys.exit(1)
    except Exception as exc:
        sys.stderr.write(f"API stream failed: {_clean_err(exc)}\n")
        sys.exit(1)


def call_gemini(api_key, model, prompt, img_b64, stream=False, mime_type="image/png"):
    api_model = resolve_gemini_model(model)
    safe_model = urllib.parse.quote(api_model, safe="")
    headers = {
        "Content-Type": "application/json",
        "x-goog-api-key": api_key,
    }
    payload = {
        "contents": [
            {
                "parts": [
                    {"text": prompt},
                    {"inline_data": {"mime_type": mime_type, "data": img_b64}},
                ]
            }
        ]
    }
    if stream:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{safe_model}:streamGenerateContent?alt=sse"
        return _post_sse(url, headers, payload, consume_gemini_sse)

    url = f"https://generativelanguage.googleapis.com/v1beta/models/{safe_model}:generateContent"
    res = post_json(url, headers, payload)
    candidates = res.get("candidates") or []
    for cand in candidates:
        parts = (cand.get("content") or {}).get("parts") or []
        texts = [
            p.get("text", "")
            for p in parts
            if isinstance(p, dict) and p.get("text") and p.get("thought") is not True
        ]
        if texts:
            return "\n".join(texts).strip()
    return ""


def call_anthropic(api_key, model, prompt, img_b64, stream=False, mime_type="image/png"):
    api_model = resolve_anthropic_model(model)
    url = "https://api.anthropic.com/v1/messages"
    headers = {
        "Content-Type": "application/json",
        "x-api-key": api_key,
        "anthropic-version": "2023-06-01",
    }
    payload = {
        "model": api_model,
        "max_tokens": MAX_TOKENS,
        "stream": bool(stream),
        "messages": [
            {
                "role": "user",
                "content": [
                    {
                        "type": "image",
                        "source": {
                            "type": "base64",
                            "media_type": mime_type,
                            "data": img_b64,
                        },
                    },
                    {"type": "text", "text": prompt},
                ],
            }
        ],
    }
    if stream:
        return _post_sse(url, headers, payload, consume_anthropic_sse)

    res = post_json(url, headers, payload)
    blocks = res.get("content") or []
    texts = [b.get("text", "") for b in blocks if isinstance(b, dict) and b.get("type") == "text"]
    return "\n".join(texts).strip()


def call_openai_compat(url, api_key, api_model, prompt, img_b64, stream=False, mime_type="image/png"):
    headers = {
        "Content-Type": "application/json",
        "User-Agent": "aeye/2.5",
    }
    if api_key and api_key.lower() != "none":
        headers["Authorization"] = f"Bearer {api_key}"
    low_model = (api_model or "").strip().lower()
    token_key = (
        "max_completion_tokens"
        if "api.openai.com" in url and low_model.startswith(("o1", "o3", "o4", "gpt-5"))
        else "max_tokens"
    )
    payload = {
        "model": api_model,
        token_key: MAX_TOKENS,
        "stream": bool(stream),
        "messages": [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {
                        "type": "image_url",
                        "image_url": {"url": f"data:{mime_type};base64,{img_b64}"},
                    },
                ],
            }
        ],
    }
    if not stream:
        res = post_json(url, headers, payload)
        choices = res.get("choices") or []
        if choices:
            msg = choices[0].get("message") or {}
            content = msg.get("content")
            if isinstance(content, str):
                return content.strip()
            if isinstance(content, list):
                texts = [c.get("text", "") for c in content if isinstance(c, dict) and c.get("text")]
                return "\n".join(texts).strip()
        return ""

    return _post_sse(url, headers, payload, consume_openai_sse)


def call_xai(api_key, model, prompt, img_b64, stream=False, mime_type="image/png"):
    api_model = resolve_xai_model(model)
    return call_openai_compat(
        "https://api.x.ai/v1/chat/completions",
        api_key,
        api_model,
        prompt,
        img_b64,
        stream=stream,
        mime_type=mime_type,
    )


def call_openai(api_key, model, prompt, img_b64, stream=False, mime_type="image/png"):
    api_model = resolve_openai_model(model)
    return call_openai_compat(
        "https://api.openai.com/v1/chat/completions",
        api_key,
        api_model,
        prompt,
        img_b64,
        stream=stream,
        mime_type=mime_type,
    )


def call_qwen(api_key, model, prompt, img_b64, stream=False, mime_type="image/png", endpoint=""):
    """Call Alibaba DashScope OpenAI-compatible vision endpoint."""
    api_model = resolve_qwen_model(model)
    base = (os.environ.get("DASHSCOPE_BASE_URL") or "").strip().rstrip("/")
    if not base:
        if endpoint == "cn":
            base = "https://dashscope.aliyuncs.com/compatible-mode/v1"
        else:
            base = "https://dashscope-intl.aliyuncs.com/compatible-mode/v1"
    url = f"{base}/chat/completions"
    return call_openai_compat(
        url,
        api_key,
        api_model,
        prompt,
        img_b64,
        stream=stream,
        mime_type=mime_type,
    )


def call_local(api_key, model, prompt, img_b64, stream=False, mime_type="image/png", base_url=""):
    """Call a local or LAN OpenAI-compatible vision endpoint (Ollama, llama-swap, LM Studio, etc.)."""
    cfg = discover_local_config()
    resolved_model, disc_url, disc_key = resolve_local_model(model, cfg)
    eff_base = _normalize_openai_base_url(base_url) or disc_url
    if not eff_base:
        sys.stderr.write("No local LLM endpoint configured. Set localEndpoint in Aeye or configure ~/.qwen/settings.json / Ollama.\n")
        sys.exit(1)
    eff_key = api_key if (api_key and api_key.lower() not in ("local", "none")) else disc_key
    url = f"{eff_base}/chat/completions"
    return call_openai_compat(
        url,
        eff_key,
        resolved_model,
        prompt,
        img_b64,
        stream=stream,
        mime_type=mime_type,
    )


def main():
    args = sys.argv[1:]
    if len(args) >= 1 and args[0] == "--local-info":
        cfg = discover_local_config()
        # Never expose raw API keys in --local-info metadata output
        safe = {
            "ready": cfg["ready"],
            "baseUrl": cfg["baseUrl"],
            "label": cfg["label"],
            "models": [
                {
                    "id": m["id"],
                    "label": m["label"],
                    "baseUrl": m["baseUrl"],
                    "vision": m["vision"],
                    "source": m["source"],
                    "providerSlug": m.get("providerSlug", ""),
                }
                for m in cfg["models"]
            ],
        }
        sys.stdout.write(json.dumps(safe, ensure_ascii=False) + "\n")
        return

    if len(args) >= 3 and args[0] == "--resolve":
        sys.stdout.write(resolve_model(args[1], args[2]) + "\n")
        return

    stream_out = ""
    if len(args) >= 2 and args[0] == "--stream":
        stream_out = args[1]
        args = args[2:]

    if len(args) < 5:
        sys.stderr.write(
            "Usage: vision_api.py [--local-info | --resolve <vendor> <model> | [--stream <out_file>] <vendor> <model> <image_path> <prompt_file> <key_file> [<endpoint>]]\n"
        )
        sys.exit(2)

    vendor = args[0].strip().lower()
    model = args[1].strip()
    image_path = pathlib.Path(args[2])
    prompt = pathlib.Path(args[3]).read_text(encoding="utf-8", errors="replace")
    api_key = pathlib.Path(args[4]).read_text(encoding="utf-8", errors="replace").strip()

    if not api_key and vendor != "local":
        sys.stderr.write(f"Missing API key for {vendor}\n")
        sys.exit(1)

    img_bytes = image_path.read_bytes()
    mime_type = detect_image_mime(img_bytes)
    img_b64 = base64.b64encode(img_bytes).decode("ascii")
    is_stream = bool(stream_out)

    if vendor == "gemini":
        out = call_gemini(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type)
    elif vendor == "anthropic":
        out = call_anthropic(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type)
    elif vendor == "xai":
        out = call_xai(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type)
    elif vendor == "openai":
        out = call_openai(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type)
    elif vendor == "qwen":
        endpoint = args[5] if len(args) > 5 else ""
        out = call_qwen(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type, endpoint=endpoint)
    elif vendor == "local":
        base_url = args[5] if len(args) > 5 else ""
        out = call_local(api_key, model, prompt, img_b64, stream=is_stream, mime_type=mime_type, base_url=base_url)
    else:
        sys.stderr.write(f"Unknown API vendor: {vendor}\n")
        sys.exit(1)

    if is_stream:
        pathlib.Path(stream_out).write_text(out or "", encoding="utf-8")
    elif out:
        sys.stdout.write(out)


if __name__ == "__main__":
    main()
