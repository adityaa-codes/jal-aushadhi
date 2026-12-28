#!/usr/bin/env python3
"""Generates a calm, responsive GitHub Pages landing page for the self-hosted F-Droid repo."""

from __future__ import annotations

import argparse
import html
import json
import sys
import urllib.parse
from pathlib import Path

try:
    import qrcode
    import qrcode.image.svg
except ImportError as exc:
    raise SystemExit(
        "Missing dependency: install python3-qrcode (or `pip install qrcode`)."
    ) from exc


def build_qr_svg(payload: str) -> str:
    factory = qrcode.image.svg.SvgPathImage
    img = qrcode.make(
        payload,
        image_factory=factory,
        border=2,
        error_correction=qrcode.constants.ERROR_CORRECT_M,
    )
    svg = img.to_string(encoding="unicode")
    # Ensure dark modules stay scannable on light quiet-zone background in both light and dark modes.
    svg = svg.replace('fill="#000000"', 'fill="#181c21"')
    svg = svg.replace("<svg ", '<svg role="img" aria-label="qr code to add jal aushadhi repo in f-droid" class="qr-svg" ')
    return svg


def build_obtainium_url(config_path: Path) -> str:
    cfg = json.loads(config_path.read_text(encoding="utf-8"))
    compact = json.dumps(cfg, separators=(",", ":"))
    deep = "obtainium://app/" + urllib.parse.quote(compact, safe="")
    return "https://apps.obtainium.imranr.dev/redirect.html?r=" + urllib.parse.quote(deep, safe="")


def format_mib(num_bytes: int) -> str:
    return f"{num_bytes / (1024 * 1024):.1f} MiB"


def abi_label(filename: str) -> str:
    if "arm64-v8a" in filename:
        return "arm64-v8a (recommended)"
    if "armeabi-v7a" in filename:
        return "armeabi-v7a (32-bit)"
    if "x86_64" in filename:
        return "x86_64 (emulator)"
    return filename


def abi_sort_key(path: Path) -> int:
    name = path.name
    if "arm64-v8a" in name:
        return 0
    if "armeabi-v7a" in name:
        return 1
    if "x86_64" in name:
        return 2
    return 3


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--site-dir", required=True, type=Path)
    parser.add_argument("--repo-url", required=True)
    parser.add_argument("--repo-owner", required=True)
    parser.add_argument("--repo-name", required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--fingerprint", required=True)
    parser.add_argument("--obtainium-json", required=True, type=Path)
    args = parser.parse_args()

    site_dir: Path = args.site_dir
    repo_dir = site_dir / "fdroid" / "repo"
    repo_url = args.repo_url.rstrip("/")
    owner = args.repo_owner
    repo_name = args.repo_name
    tag = args.tag
    fingerprint = args.fingerprint.upper().replace(":", "").strip()

    fdroid_link = f"fdroidrepos://{owner}.github.io/{repo_name}/fdroid/repo?fingerprint={fingerprint}"
    obtainium_url = build_obtainium_url(args.obtainium_json)
    qr_svg = build_qr_svg(fdroid_link)

    apks = sorted(repo_dir.glob("*.apk"), key=abi_sort_key) if repo_dir.is_dir() else []
    apk_items: list[str] = []
    for apk in apks:
        size_label = format_mib(apk.stat().st_size)
        label = html.escape(abi_label(apk.name))
        href = html.escape(f"/{repo_name}/fdroid/repo/{apk.name}")
        apk_items.append(
            f'          <li>\n'
            f'            <a class="row-link" href="{href}">\n'
            f'              <span>{label}</span>\n'
            f'              <span class="mono muted nowrap">{size_label}</span>\n'
            f'            </a>\n'
            f'          </li>'
        )
    if not apk_items:
        apk_items.append(
            '          <li><span class="row-link muted"><span>offline APKs appear after CI runs</span></span></li>'
        )
    apks_html = "\n".join(apk_items)

    esc_repo_url = html.escape(repo_url)
    esc_fp = html.escape(fingerprint)
    esc_tag = html.escape(tag)
    esc_fdroid_link = html.escape(fdroid_link)
    esc_obtainium_url = html.escape(obtainium_url)
    esc_github_url = html.escape(f"https://github.com/{owner}/{repo_name}")
    esc_releases_url = html.escape(f"https://github.com/{owner}/{repo_name}/releases")
    esc_obtainium_href = html.escape(f"/{repo_name}/obtainium.json")

    doc = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <meta name="color-scheme" content="light dark" />
  <title>jal aushadhi · f-droid repo</title>
  <meta name="description" content="self-hosted f-droid repository for offline-only, zero-firebase builds of jal aushadhi." />
  <style>
    :root {{
      color-scheme: light dark;
      --canvas: light-dark(#f8f9ff, #101419);
      --surface-low: light-dark(#f1f3fb, #181c21);
      --surface: light-dark(#ebeef5, #1c2025);
      --surface-high: light-dark(#e5e8ef, #262a30);
      --ink: light-dark(#181c21, #e0e2ea);
      --muted: light-dark(#41474e, #c1c7cf);
      --outline: light-dark(#c1c7cf, #41474e);
      --water: light-dark(#286088, #98ccf9);
      --on-water: light-dark(#ffffff, #003350);
      --sage: light-dark(#39684f, #a0d2b3);
      --on-sage: light-dark(#ffffff, #043823);
    }}
    *, *::before, *::after {{ box-sizing: border-box; }}
    html {{
      background: var(--canvas);
      color: var(--ink);
      font-family: ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    }}
    body {{
      margin: 0;
      min-height: 100dvh;
      display: flex;
      flex-direction: column;
      line-height: 1.5;
      -webkit-font-smoothing: antialiased;
    }}
    a {{ color: inherit; text-decoration: none; }}
    button {{ font: inherit; color: inherit; cursor: pointer; }}
    :focus-visible {{ outline: 2px solid var(--water); outline-offset: 3px; border-radius: 6px; }}
    .wrap {{
      width: 100%;
      max-width: 54rem;
      margin-inline: auto;
      padding: 2rem 1.25rem 3rem;
      display: flex;
      flex-direction: column;
      gap: 1.25rem;
      flex: 1;
    }}
    .brand {{
      display: inline-flex;
      align-items: center;
      gap: 0.6rem;
      font-size: 1.15rem;
      font-weight: 600;
      letter-spacing: -0.02em;
    }}
    .drop {{ fill: color-mix(in oklab, var(--water) 24%, transparent); stroke: var(--water); }}
    .cap {{ fill: color-mix(in oklab, var(--sage) 32%, transparent); stroke: var(--sage); }}
    .hero {{ display: flex; flex-direction: column; gap: 0.9rem; }}
    .badge {{
      display: inline-flex;
      align-items: center;
      gap: 0.45rem;
      width: fit-content;
      padding: 0.3rem 0.75rem;
      border-radius: 999px;
      background: var(--surface-low);
      color: var(--sage);
      font-size: 0.78rem;
      font-weight: 500;
    }}
    h1 {{
      margin: 0;
      font-size: clamp(1.85rem, 4vw, 2.5rem);
      font-weight: 600;
      letter-spacing: -0.03em;
      line-height: 1.15;
    }}
    h2 {{
      margin: 0 0 0.75rem;
      font-size: 1rem;
      font-weight: 600;
      color: var(--ink);
    }}
    p {{ margin: 0; color: var(--muted); font-size: 0.94rem; }}
    .lead {{ max-width: 38rem; }}
    .grid {{
      display: grid;
      grid-template-columns: 1fr;
      gap: 1.15rem;
      align-items: stretch;
    }}
    .card {{
      border-radius: 1.15rem;
      background: var(--surface-low);
      padding: 1.35rem;
      display: flex;
      flex-direction: column;
      gap: 1rem;
    }}
    .qr-card {{
      align-items: center;
      justify-content: center;
      text-align: center;
    }}
    .qr-frame {{
      background: #ffffff;
      border-radius: 0.9rem;
      padding: 0.75rem;
      width: 11.5rem;
      height: 11.5rem;
      display: flex;
      align-items: center;
      justify-content: center;
      box-shadow: 0 6px 20px rgba(0, 0, 0, 0.14);
    }}
    .qr-svg {{ width: 100%; height: 100%; display: block; }}
    .qr-caption {{ font-size: 0.8rem; color: var(--muted); max-width: 14rem; }}
    .mono {{
      font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
      font-variant-numeric: tabular-nums;
    }}
    .muted {{ color: var(--muted); }}
    .nowrap {{ white-space: nowrap; flex-shrink: 0; }}
    .field {{
      display: flex;
      flex-direction: column;
      gap: 0.35rem;
    }}
    .field-label {{ font-size: 0.78rem; font-weight: 600; color: var(--muted); }}
    .copy-box {{
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 0.75rem;
      padding: 0.65rem 0.75rem;
      border-radius: 0.75rem;
      background: var(--surface);
    }}
    .copy-box code {{
      font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
      font-size: 0.78rem;
      color: var(--ink);
      word-break: break-all;
      min-width: 0;
    }}
    .copy-btn {{
      flex-shrink: 0;
      min-height: 2rem;
      padding: 0 0.75rem;
      border: 0;
      border-radius: 999px;
      background: var(--surface-high);
      color: var(--ink);
      font-size: 0.78rem;
      font-weight: 600;
    }}
    .copy-btn:hover {{ opacity: 0.88; }}
    .actions {{
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 0.65rem;
    }}
    .btn {{
      display: inline-flex;
      align-items: center;
      justify-content: center;
      min-height: 2.4rem;
      padding: 0 1.15rem;
      border-radius: 999px;
      font-size: 0.85rem;
      font-weight: 600;
      white-space: nowrap;
    }}
    .btn:hover {{ opacity: 0.9; }}
    .btn-sage {{ background: var(--sage); color: var(--on-sage); }}
    .btn-water {{ background: var(--water); color: var(--on-water); }}
    .btn-soft {{ background: var(--surface); color: var(--ink); }}
    .hint {{ font-size: 0.8rem; color: var(--muted); }}
    .list {{
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 0.5rem;
    }}
    .row-link {{
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 1rem;
      min-height: 2.75rem;
      padding: 0.65rem 0.9rem;
      border-radius: 0.75rem;
      background: var(--surface);
      font-size: 0.86rem;
      color: var(--ink);
    }}
    .row-link:hover {{ background: var(--surface-high); }}
    .footer {{
      width: 100%;
      max-width: 54rem;
      margin-inline: auto;
      padding: 1.5rem 1.25rem 2rem;
      border-top: 1px solid color-mix(in oklab, var(--outline) 32%, transparent);
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: center;
      gap: 0.75rem 1.25rem;
      font-size: 0.8125rem;
      color: var(--muted);
    }}
    .footer nav {{ display: flex; flex-wrap: wrap; gap: 1.15rem; }}
    .footer a {{ display: inline-flex; align-items: center; min-height: 2rem; }}
    .footer a:hover {{ color: var(--ink); }}
    .toast {{
      position: fixed;
      bottom: 1.25rem;
      left: 50%;
      transform: translate(-50%, 0.5rem);
      padding: 0.55rem 0.95rem;
      border-radius: 999px;
      background: var(--surface-high);
      color: var(--ink);
      font-size: 0.8rem;
      font-weight: 500;
      box-shadow: 0 10px 26px rgba(0, 0, 0, 0.28);
      opacity: 0;
      pointer-events: none;
      transition: opacity 160ms ease-out, transform 160ms ease-out;
    }}
    .toast.is-visible {{ opacity: 1; transform: translate(-50%, 0); }}
    @media (min-width: 48rem) {{
      .wrap {{ padding: 2.5rem 2rem 3.5rem; gap: 1.5rem; }}
      .grid {{ grid-template-columns: minmax(0, 1fr) 15.5rem; }}
      .footer {{ padding-inline: 2rem; }}
    }}
    @media (forced-colors: active) {{
      .card, .btn, .copy-box, .row-link {{ border: 1px solid CanvasText; }}
    }}
  </style>
</head>
<body>
  <main class="wrap">
    <header class="hero">
      <a class="brand" href="https://jal-aushadhi.pages.dev/">
        <svg width="26" height="26" viewBox="0 0 28 28" fill="none" aria-hidden="true">
          <path class="drop" d="M11 4.5C11 4.5 5 11.4 5 15.8C5 19.1 7.7 21.8 11 21.8C14.3 21.8 17 19.1 17 15.8C17 11.4 11 4.5 11 4.5Z" stroke-width="1.5" />
          <rect class="cap" x="14.5" y="13" width="8.5" height="4.5" rx="2.25" transform="rotate(-25 14.5 13)" stroke-width="1.4" />
        </svg>
        <span>jal aushadhi</span>
      </a>
      <span class="badge">self-hosted f-droid repo · {esc_tag}</span>
      <h1>offline-only android builds</h1>
      <p class="lead">zero firebase and zero internet permission. add this repo inside the f-droid android app (or droid-ify / neo store); it is separate from f-droid.org.</p>
    </header>

    <section class="grid" aria-label="add repository">
      <div class="card">
        <div class="actions">
          <a class="btn btn-sage" href="{esc_fdroid_link}">open in f-droid</a>
          <a class="btn btn-water" href="{esc_obtainium_url}">add to obtainium</a>
          <a class="btn btn-soft" href="{esc_obtainium_href}">obtainium json</a>
        </div>
        <p class="hint">open in f-droid works on android devices with f-droid installed. on desktop, scan the qr code with the f-droid app.</p>

        <div class="field">
          <span class="field-label">repository url</span>
          <div class="copy-box">
            <code id="repoUrl">{esc_repo_url}</code>
            <button class="copy-btn" type="button" data-copy-target="repoUrl" data-copy-label="repo url copied">copy</button>
          </div>
        </div>

        <div class="field">
          <span class="field-label">sha-256 fingerprint</span>
          <div class="copy-box">
            <code id="repoFp">{esc_fp}</code>
            <button class="copy-btn" type="button" data-copy-target="repoFp" data-copy-label="fingerprint copied">copy</button>
          </div>
        </div>
      </div>

      <div class="card qr-card">
        <div class="qr-frame">{qr_svg}</div>
        <p class="qr-caption">scan from f-droid android app: settings → repositories → +</p>
      </div>
    </section>

    <section class="card" aria-labelledby="apk-heading">
      <div>
        <h2 id="apk-heading">direct offline apks · {esc_tag}</h2>
        <p class="hint">signed with the same release key as github releases, built with <code>OFFLINE_ONLY=true</code>.</p>
      </div>
      <ul class="list" role="list">
{apks_html}
      </ul>
      <div class="actions">
        <a class="btn btn-soft" href="{esc_releases_url}">full builds on github releases</a>
      </div>
    </section>
  </main>

  <footer class="footer">
    <span>jal aushadhi · mit open source</span>
    <nav aria-label="footer">
      <a href="https://jal-aushadhi.pages.dev/">landing page</a>
      <a href="https://jal-aushadhi.pages.dev/privacy">privacy</a>
      <a href="{esc_github_url}">github</a>
    </nav>
  </footer>

  <div id="toast" class="toast" role="status" aria-live="polite" aria-atomic="true"></div>
  <script>
    (function () {{
      const toast = document.getElementById('toast');
      let timer;
      function notify(msg) {{
        if (!toast) return;
        clearTimeout(timer);
        toast.textContent = msg;
        toast.classList.add('is-visible');
        timer = setTimeout(() => toast.classList.remove('is-visible'), 2000);
      }}
      for (const btn of document.querySelectorAll('[data-copy-target]')) {{
        btn.addEventListener('click', async () => {{
          const el = document.getElementById(btn.dataset.copyTarget);
          if (!el) return;
          const text = el.textContent.trim();
          try {{
            await navigator.clipboard.writeText(text);
            notify(btn.dataset.copyLabel || 'copied');
          }} catch {{
            const range = document.createRange();
            range.selectNodeContents(el);
            const sel = window.getSelection();
            sel.removeAllRanges();
            sel.addRange(range);
            notify('selected text, press copy');
          }}
        }});
      }}
    }})();
  </script>
</body>
</html>
"""

    (site_dir / "index.html").write_text(doc, encoding="utf-8")
    (site_dir / "fdroid").mkdir(parents=True, exist_ok=True)
    (site_dir / "fdroid" / "index.html").write_text(doc, encoding="utf-8")
    print(f"Rendered F-Droid Pages HTML with {len(apks)} APK link(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
