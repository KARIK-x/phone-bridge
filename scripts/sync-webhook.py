#!/usr/bin/env python3
"""Point the WhatsApp Cloud API webhook at a public URL.

Uses the phone-number-level override so the bridge keeps receiving messages
even though the app-level callback may point somewhere else.

Usage: sync-webhook.py https://example.trycloudflare.com
"""
import json
import os
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load_env():
    env = {}
    with open(os.path.join(ROOT, ".env")) as f:
        for line in f:
            s = line.strip()
            if s and not s.startswith("#") and "=" in s:
                k, v = s.split("=", 1)
                env[k.strip()] = v.strip()
    return env


def main():
    if len(sys.argv) < 2:
        print("usage: sync-webhook.py <public-base-url>")
        return 2
    base = sys.argv[1].rstrip("/")
    url = base if base.endswith("/webhook") else base + "/webhook"
    env = load_env()
    body = json.dumps({
        "webhook_configuration": {
            "override_callback_uri": url,
            "verify_token": env["WHATSAPP_VERIFY_TOKEN"],
        },
        "access_token": env["WHATSAPP_ACCESS_TOKEN"],
    }).encode()
    req = urllib.request.Request(
        f"https://graph.facebook.com/v20.0/{env['WHATSAPP_PHONE_NUMBER_ID']}",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=25) as r:
            ok = json.loads(r.read() or b"{}").get("success")
        print(f"webhook -> {url} ({'ok' if ok else 'unknown'})")
        return 0 if ok else 1
    except Exception as e:
        detail = ""
        try:
            detail = e.read().decode()[:200]
        except Exception:
            pass
        print(f"webhook sync failed: {e} {detail}".strip())
        return 1


if __name__ == "__main__":
    sys.exit(main())
