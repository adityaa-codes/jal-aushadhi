#!/usr/bin/env python3
"""Verifies repository metadata consistency and static Cloudflare Pages security hygiene."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
SITE_DIR = ROOT / 'deploy' / 'cloudflare-pages'

PRIVACY_URL = 'https://jal-aushadhi.pages.dev/privacy'

BANNED_STRINGS = [
    'privacy-jal-aushadhi.pages.dev',
    'cdn.tailwindcss.com',
    'fonts.googleapis.com',
    'fonts.gstatic.com',
    'testflight',
    'ios-beta',
    '14.2 mb',
    'jal_aushadhi_audit.pdf',
    'device-local-9021',
    '96.4%',
    'mean variance',
    'adverse reaction',
    '4A92 C108',
]


def read_text(path: Path) -> str:
    if not path.is_file():
        raise AssertionError(f'Missing required file: {path.relative_to(ROOT)}')
    return path.read_text(encoding='utf-8')


def extract_pubspec_version(pubspec_text: str) -> tuple[str, str]:
    match = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)', pubspec_text, re.M)
    if not match:
        raise AssertionError('Could not parse version: X.Y.Z+N from pubspec.yaml')
    return match.group(1), match.group(2)


def verify_headers_and_redirects() -> None:
    if (SITE_DIR / 'privacy.html').exists():
        raise AssertionError('Duplicate deploy/cloudflare-pages/privacy.html must remain deleted')

    redirects = read_text(SITE_DIR / '_redirects')
    if '/privacy.html /privacy 301' not in redirects:
        raise AssertionError('deploy/cloudflare-pages/_redirects missing 301 rule for /privacy.html')

    headers = read_text(SITE_DIR / '_headers')
    required_headers = [
        'X-Frame-Options: DENY',
        'X-Content-Type-Options: nosniff',
        'Strict-Transport-Security:',
        'Content-Security-Policy:',
        "default-src 'self'",
        "script-src 'self'",
        "style-src 'self'",
        "font-src 'self'",
        "object-src 'none'",
        "frame-ancestors 'none'",
    ]
    for marker in required_headers:
        if marker not in headers:
            raise AssertionError(f'deploy/cloudflare-pages/_headers missing: {marker}')
    if "'unsafe-inline'" in headers or "'unsafe-eval'" in headers:
        raise AssertionError('CSP in _headers must not allow unsafe-inline or unsafe-eval')


def verify_html_security_and_assets(html_path: Path, version_tag: str) -> None:
    html = read_text(html_path)
    rel = html_path.relative_to(ROOT)

    if version_tag not in html:
        raise AssertionError(f'{rel} does not match pubspec version {version_tag}')

    if re.search(r'<script(?![^>]*\bsrc=["\']/)', html, re.I):
        raise AssertionError(f'{rel} contains inline <script> without local src=')

    if re.search(r'\son[a-z]+\s*=', html, re.I):
        raise AssertionError(f'{rel} contains inline on* event attribute')

    if re.search(r'\sstyle\s*=', html, re.I):
        raise AssertionError(f'{rel} contains inline style= attribute blocked by strict CSP')

    for attr in ('src', 'href'):
        for m in re.finditer(rf'\b{attr}\s*=\s*["\']([^"\']+)["\']', html, re.I):
            val = m.group(1)
            if attr == 'src' and (val.startswith('http://') or val.startswith('https://') or val.startswith('//')):
                raise AssertionError(f'{rel} loads external src: {val}')
            if attr == 'href' and re.search(r'<(?:link)\b[^>]*' + re.escape(val), html, re.I):
                if val.startswith('http://') or val.startswith('https://') or val.startswith('//'):
                    if 'rel="canonical"' not in html and 'property="og:' not in html:
                        raise AssertionError(f'{rel} references external link resource: {val}')
            if val.startswith('/') and not val.startswith('//'):
                target = val.split('#', 1)[0].split('?', 1)[0]
                if target in ('/', '/privacy'):
                    continue
                asset_path = SITE_DIR / target.lstrip('/')
                if not asset_path.exists():
                    raise AssertionError(f'{rel} references missing local asset: {val}')

    for link_tag in re.findall(r'<link\b[^>]+>', html, re.I):
        href_match = re.search(r'href=["\']([^"\']+)["\']', link_tag, re.I)
        rel_match = re.search(r'rel=["\']([^"\']+)["\']', link_tag, re.I)
        rel_val = rel_match.group(1).lower() if rel_match else ''
        if rel_val != 'canonical' and href_match and not href_match.group(1).startswith('/'):
            raise AssertionError(f'{rel} loads external <link> resource: {link_tag}')


def verify_consistency() -> None:
    pubspec_text = read_text(ROOT / 'pubspec.yaml')
    sem_ver, build_num = extract_pubspec_version(pubspec_text)
    full_ver = f'{sem_ver}+{build_num}'

    app_metadata = read_text(ROOT / 'lib' / 'core' / 'constants' / 'app_metadata.dart')
    if f"version = '{sem_ver}'" not in app_metadata or f"buildNumber = '{build_num}'" not in app_metadata:
        raise AssertionError('app_metadata.dart version/buildNumber out of sync with pubspec.yaml')
    if f"privacyPolicyUrl = '{PRIVACY_URL}'" not in app_metadata:
        raise AssertionError(f'app_metadata.dart privacyPolicyUrl must equal {PRIVACY_URL}')

    readme = read_text(ROOT / 'README.md')
    if PRIVACY_URL not in readme:
        raise AssertionError(f'README.md must link canonical {PRIVACY_URL}')

    read_text(ROOT / 'SECURITY.md')

    styles_css = read_text(SITE_DIR / 'styles.css')
    for m in re.finditer(r"url\(['\"]?([^'\")]+)['\"]?\)", styles_css):
        target = m.group(1).split('?', 1)[0]
        if target.startswith('http://') or target.startswith('https://') or target.startswith('//'):
            raise AssertionError(f'styles.css loads external URL: {target}')
        if target.startswith('/'):
            if not (SITE_DIR / target.lstrip('/')).is_file():
                raise AssertionError(f'styles.css references missing asset: {target}')

    if (SITE_DIR / 'assets' / 'screenshots').exists():
        raise AssertionError('Unused screenshots must stay in docs/screenshots/, not deploy/cloudflare-pages/')

    read_text(SITE_DIR / 'app.js')

    index_html = SITE_DIR / 'index.html'
    privacy_html = SITE_DIR / 'privacy' / 'index.html'
    verify_html_security_and_assets(index_html, f'v{full_ver}')
    verify_html_security_and_assets(privacy_html, f'v{full_ver}')

    if f'<link rel="canonical" href="{PRIVACY_URL}"' not in read_text(privacy_html):
        raise AssertionError('privacy/index.html missing canonical URL')

    if 'twitter:card" content="summary_large_image"' in read_text(index_html):
        if not (SITE_DIR / 'assets' / 'og-image.png').is_file():
            raise AssertionError('summary_large_image requires deploy/cloudflare-pages/assets/og-image.png')
        if '/assets/og-image.png' not in read_text(index_html):
            raise AssertionError('index.html must reference /assets/og-image.png with summary_large_image')

    files_to_scan = [
        ROOT / 'README.md',
        ROOT / 'SECURITY.md',
        ROOT / 'lib' / 'core' / 'constants' / 'app_metadata.dart',
        index_html,
        privacy_html,
        SITE_DIR / 'styles.css',
        SITE_DIR / 'app.js',
    ]
    for path in files_to_scan:
        content_lower = read_text(path).lower()
        for banned in BANNED_STRINGS:
            if banned.lower() in content_lower:
                raise AssertionError(f'Banned stale claim "{banned}" found in {path.relative_to(ROOT)}')


def main() -> int:
    try:
        verify_headers_and_redirects()
        verify_consistency()
    except AssertionError as exc:
        print(f'SITE VERIFICATION FAILED: {exc}', file=sys.stderr)
        return 1
    print('Site & metadata consistency verification passed cleanly.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
