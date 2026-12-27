#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Provider-agnostic client for the skill's image/text generation.

Configuration via environment variables (also loaded from .env files - see
load_env below): DESIGN_PROVIDER (google, default | openai for
OpenAI-compatible endpoints such as local ollama), DESIGN_API_KEY (+ per-mode
overrides DESIGN_IMAGE_API_KEY / DESIGN_LLM_API_KEY), DESIGN_IMAGE_MODEL
(fast/default), DESIGN_IMAGE_PRO_MODEL (pro), DESIGN_LLM_MODEL (text output),
DESIGN_OPENAI_BASE_URL (default http://localhost:11434/v1),
DESIGN_GOOGLE_BASE_URL (default
https://generativelanguage.googleapis.com/v1beta). Model ids are never
hardcoded - set the ids your provider exposes.
"""

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path


def load_env():
    """Load .env files in priority order"""
    env_paths = [
        Path(__file__).parent.parent / ".env",
        Path.home() / ".claude" / "skills" / ".env",
        Path.home() / ".claude" / ".env"
    ]
    for env_path in env_paths:
        if env_path.exists():
            with open(env_path) as f:
                for line in f:
                    line = line.strip()
                    if line and not line.startswith('#') and '=' in line:
                        key, value = line.split('=', 1)
                        if key not in os.environ:
                            os.environ[key] = value.strip('"\'')


def provider_name():
    """Return the configured provider name: 'google' (default) or 'openai'."""
    name = os.environ.get("DESIGN_PROVIDER", "google").strip().lower()
    if name not in ("google", "openai"):
        print(f"Error: unknown DESIGN_PROVIDER '{name}' (expected 'google' or 'openai')")
        sys.exit(1)
    return name


def api_key(role):
    """Return the API key for the given role ('image' or 'llm'), or None.

    DESIGN_IMAGE_API_KEY / DESIGN_LLM_API_KEY override DESIGN_API_KEY per role.
    """
    override = "DESIGN_IMAGE_API_KEY" if role == "image" else "DESIGN_LLM_API_KEY"
    return os.environ.get(override) or os.environ.get("DESIGN_API_KEY")


def image_models():
    """Return (fast, pro) image model ids from the environment."""
    fast = os.environ.get("DESIGN_IMAGE_MODEL")
    if not fast:
        print("Error: DESIGN_IMAGE_MODEL not set (image generation). Set it to the image model id your provider exposes.")
        sys.exit(1)
    pro = os.environ.get("DESIGN_IMAGE_PRO_MODEL")
    return fast, pro


def llm_model():
    """Return the text model id from the environment."""
    model = os.environ.get("DESIGN_LLM_MODEL")
    if not model:
        print("Error: DESIGN_LLM_MODEL not set (icon/text generation). Set it to the text model id your provider exposes.")
        sys.exit(1)
    return model


def text(prompt, temperature=0.7, max_output_tokens=4096):
    """Generate text via the configured provider (google or openai dialect)."""
    name = provider_name()
    key = api_key("llm")

    if name == "google":
        if not key:
            print("Error: no API key configured. Set DESIGN_API_KEY (or DESIGN_LLM_API_KEY) for the google provider.")
            sys.exit(1)
        base = os.environ.get("DESIGN_GOOGLE_BASE_URL", "https://generativelanguage.googleapis.com/v1beta")
        url = f"{base}/models/{llm_model()}:generateContent"
        headers = {
            "Content-Type": "application/json",
            "x-goog-api-key": key,
        }
        body = {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {
                "temperature": temperature,
                "maxOutputTokens": max_output_tokens,
            },
        }
    else:
        base = os.environ.get("DESIGN_OPENAI_BASE_URL", "http://localhost:11434/v1")
        url = f"{base}/chat/completions"
        headers = {"Content-Type": "application/json"}
        if key:
            headers["Authorization"] = f"Bearer {key}"
        body = {
            "model": llm_model(),
            "messages": [{"role": "user", "content": prompt}],
            "temperature": temperature,
            "max_tokens": max_output_tokens,
        }

    try:
        req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"),
                                     headers=headers, method="POST")
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        print(f"{url} returned HTTP {e.code} {e.reason}")
        sys.exit(1)
    except urllib.error.URLError as e:
        print(f"Error: cannot reach {base} - {e.reason}")
        sys.exit(1)

    if name == "google":
        parts = data.get("candidates", [{}])[0].get("content", {}).get("parts", [])
        output = "".join(p.get("text", "") for p in parts if isinstance(p, dict))
    else:
        output = data.get("choices", [{}])[0].get("message", {}).get("content", "")

    if not output:
        raise RuntimeError("Provider returned no text")
    return output


def image(prompt, aspect_ratio="1:1", pro=False, logo_image=None):
    """Generate an image via the configured provider.

    logo_image: PNG bytes used as the input image (google image-editing
    dialect only; the openai-compatible path rejects it with a clear error).
    """
    name = provider_name()
    key = api_key("image")
    fast, pro_model = image_models()
    if pro:
        if not pro_model:
            print("Error: DESIGN_IMAGE_PRO_MODEL not set (pro image generation). Set it to the pro image model id your provider exposes.")
            sys.exit(1)
        model = pro_model
    else:
        model = fast

    if name == "google":
        if not key:
            print("Error: no API key configured. Set DESIGN_API_KEY (or DESIGN_IMAGE_API_KEY) for the google provider.")
            sys.exit(1)
        base = os.environ.get("DESIGN_GOOGLE_BASE_URL", "https://generativelanguage.googleapis.com/v1beta")
        url = f"{base}/models/{model}:generateContent"
        headers = {
            "Content-Type": "application/json",
            "x-goog-api-key": key,
        }
        parts = [{"text": prompt}]
        if logo_image is not None:
            parts.append({
                "inlineData": {
                    "mimeType": "image/png",
                    "data": base64.b64encode(logo_image).decode("ascii"),
                }
            })
        body = {
            "contents": [{"parts": parts}],
            "generationConfig": {
                "responseModalities": ["IMAGE"],
                "imageConfig": {"aspectRatio": aspect_ratio},
            },
        }

        try:
            req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"),
                                         headers=headers, method="POST")
            with urllib.request.urlopen(req) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            print(f"{url} returned HTTP {e.code} {e.reason}")
            sys.exit(1)
        except urllib.error.URLError as e:
            print(f"Error: cannot reach {base} - {e.reason}")
            sys.exit(1)

        for part in data.get("candidates", [{}])[0].get("content", {}).get("parts", []):
            if isinstance(part, dict) and "inlineData" in part:
                return base64.b64decode(part["inlineData"]["data"])
        raise RuntimeError("Provider returned no image parts")

    # openai-compatible path
    if logo_image is not None:
        print("Error: the openai-compatible endpoint path does not support logo image editing (image-in, image-out is a google-provider capability). Run without --logo, or configure DESIGN_PROVIDER=google.")
        sys.exit(1)
    base = os.environ.get("DESIGN_OPENAI_BASE_URL", "http://localhost:11434/v1")
    url = f"{base}/images/generations"
    headers = {"Content-Type": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    sizes = {
        "16:9": "1792x1024",
        "9:16": "1024x1792",
        "1:1": "1024x1024",
    }
    body = {"model": model, "prompt": prompt, "n": 1}
    if aspect_ratio in sizes:
        body["size"] = sizes[aspect_ratio]

    try:
        req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"),
                                     headers=headers, method="POST")
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        if e.code in (404, 405, 501):
            print(f"Error: the configured provider does not support image generation (HTTP {e.code} on /images/generations): {e.reason}")
            sys.exit(1)
        print(f"{url} returned HTTP {e.code} {e.reason}")
        sys.exit(1)
    except urllib.error.URLError as e:
        print(f"Error: cannot reach {base} - {e.reason}")
        sys.exit(1)

    for item in data.get("data", []):
        if isinstance(item, dict) and item.get("b64_json"):
            return base64.b64decode(item["b64_json"])
    raise RuntimeError("Provider returned a URL; only base64 image responses are supported")


def main():
    parser = argparse.ArgumentParser(description="Generate an image using the configured provider")
    parser.add_argument("--prompt", "-p", required=True, help="Image prompt")
    parser.add_argument("--aspect", choices=["1:1", "16:9", "9:16", "4:3", "3:4"],
                        default="1:1", help="Aspect ratio (default: 1:1)")
    parser.add_argument("--pro", action="store_true",
                        help="Use the pro image model (DESIGN_IMAGE_PRO_MODEL)")
    parser.add_argument("--output", "-o", required=True, help="Output PNG file path")
    args = parser.parse_args()

    load_env()
    data = image(args.prompt, aspect_ratio=args.aspect, pro=args.pro)

    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(data)

    fast, pro_model = image_models()
    model_id = pro_model if args.pro else fast
    print(f"Wrote {output} ({len(data)} bytes) using model {model_id}")


if __name__ == "__main__":
    main()
