"""
Fetch a webpage and extract main text (no images/embeds). Used for deck-from-URL.
"""

from __future__ import annotations

import ipaddress
import os
import re
from urllib.parse import urlparse

import httpx
import trafilatura

FETCH_TIMEOUT_S = 15.0
MAX_REDIRECTS = 5
# Stop reading HTML past this size to bound memory.
MAX_RESPONSE_BYTES = 2 * 1024 * 1024
# Deck builder sends text to the model; keep a generous but safe cap.
MAX_TEXT_CHARS_FOR_DECK = 20_000

# Headless render for JS-heavy pages (e.g. retail SPAs). Set to 0/false/no to skip.
def _playwright_enabled() -> bool:
    v = os.environ.get("ZENOCAB_PLAYWRIGHT", "1").strip().lower()
    return v not in ("0", "false", "no", "off")


def _playwright_timeout_ms() -> int:
    try:
        sec = float(os.environ.get("ZENOCAB_PLAYWRIGHT_TIMEOUT_S", "45"))
    except ValueError:
        sec = 45.0
    return max(5_000, int(sec * 1000))


# Plain Chrome UA (no custom product token)—many retail/WAF stacks flag unusual suffixes.
CHROME_USER_AGENT = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)


def _browser_headers() -> dict[str, str]:
    return {
        "User-Agent": CHROME_USER_AGENT,
        "Accept": (
            "text/html,application/xhtml+xml,application/xml;q=0.9,"
            "image/avif,image/webp,image/apng,*/*;q=0.8"
        ),
        "Accept-Language": "de-CH,de;q=0.9,en-US;q=0.8,en;q=0.7",
        "Accept-Encoding": "gzip, deflate, br",
        "Upgrade-Insecure-Requests": "1",
        "Sec-Fetch-Dest": "document",
        "Sec-Fetch-Mode": "navigate",
        "Sec-Fetch-Site": "none",
        "Sec-Fetch-User": "?1",
        "Cache-Control": "max-age=0",
    }


class WebExtractError(Exception):
    """User-facing fetch or extraction failure."""


def _allow_private_urls() -> bool:
    return os.environ.get("ZENOCAB_ALLOW_PRIVATE_URLS", "").strip().lower() in (
        "1",
        "true",
        "yes",
    )


def _host_literal_blocked(host: str | None) -> bool:
    if not host:
        return True
    h = host.lower().strip(".")
    if h == "localhost":
        return True
    try:
        ip = ipaddress.ip_address(h)
        if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved:
            return True
    except ValueError:
        pass
    return False


def assert_url_allowed_for_fetch(url: str) -> None:
    parsed = urlparse(url.strip())
    if parsed.scheme not in ("http", "https"):
        raise WebExtractError("Only http and https URLs are supported.")
    if _host_literal_blocked(parsed.hostname):
        if not _allow_private_urls():
            raise WebExtractError("That URL host is not allowed.")


def _fetch_with_httpx(url: str) -> str:
    """Download HTML; raises httpx errors on failure."""
    limits = httpx.Limits(max_keepalive_connections=5, max_connections=10)
    with httpx.Client(
        follow_redirects=True,
        max_redirects=MAX_REDIRECTS,
        timeout=FETCH_TIMEOUT_S,
        limits=limits,
        headers=_browser_headers(),
    ) as client:
        with client.stream("GET", url) as response:
            final = str(response.url)
            assert_url_allowed_for_fetch(final)
            response.raise_for_status()

            chunks: list[bytes] = []
            total = 0
            for chunk in response.iter_bytes(chunk_size=65536):
                total += len(chunk)
                if total > MAX_RESPONSE_BYTES:
                    raise WebExtractError("Page is too large to download.")
                chunks.append(chunk)

    raw = b"".join(chunks)
    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError:
        return raw.decode("utf-8", errors="replace")


def _fetch_with_curl_cffi(url: str) -> str:
    """
    Fallback fetch using Chrome TLS/JA3 impersonation. Many sites return HTTP 403 to plain httpx
    but accept browser-like TLS fingerprints (e.g. some retail CDNs).
    """
    try:
        from curl_cffi import requests as curl_requests
        from curl_cffi.requests.exceptions import RequestException as CurlRequestException
    except ImportError as exc:
        raise WebExtractError(
            "This page blocked the request. Install curl-cffi on the server or paste the text instead."
        ) from exc

    assert_url_allowed_for_fetch(url)
    try:
        response = curl_requests.get(
            url,
            impersonate="chrome131",
            timeout=FETCH_TIMEOUT_S,
            allow_redirects=True,
            max_redirects=MAX_REDIRECTS,
            headers=_browser_headers(),
        )
    except CurlRequestException as exc:
        raise WebExtractError("Could not download the page. Check the link and try again.") from exc

    final = str(response.url)
    assert_url_allowed_for_fetch(final)
    if response.status_code != 200:
        raise WebExtractError(f"The server returned HTTP {response.status_code}.")

    raw = response.content
    if len(raw) > MAX_RESPONSE_BYTES:
        raise WebExtractError("Page is too large to download.")

    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError:
        return raw.decode("utf-8", errors="replace")


def fetch_html(url: str) -> str:
    assert_url_allowed_for_fetch(url)
    try:
        return _fetch_with_httpx(url)
    except httpx.HTTPStatusError as exc:
        code = exc.response.status_code
        if code == 403:
            try:
                return _fetch_with_curl_cffi(url)
            except WebExtractError:
                raise WebExtractError(
                    "This page refused access (HTTP 403). The site may block automated fetching—"
                    "open the page in your browser, copy the text, and paste it here instead."
                ) from None
        raise WebExtractError(f"The server returned HTTP {code}.") from exc
    except httpx.TimeoutException as exc:
        raise WebExtractError("The page took too long to load.") from exc
    except httpx.RequestError as exc:
        raise WebExtractError("Could not download the page. Check the link and try again.") from exc


def html_to_article_text(html: str) -> str:
    extracted = trafilatura.extract(
        html,
        include_comments=False,
        include_tables=True,
        no_fallback=False,
    )
    text = (extracted or "").strip()
    if not text:
        from bs4 import BeautifulSoup

        soup = BeautifulSoup(html, "html.parser")
        for tag in soup(["script", "style", "noscript", "template"]):
            tag.decompose()
        text = soup.get_text(separator="\n", strip=True)
        text = re.sub(r"\n{3,}", "\n\n", text).strip()
    return text


def truncate_for_deck(text: str) -> str:
    text = text.strip()
    if len(text) <= MAX_TEXT_CHARS_FOR_DECK:
        return text
    return text[:MAX_TEXT_CHARS_FOR_DECK].rsplit(" ", 1)[0] + "…"


def _looks_like_javascript_required_placeholder(text: str) -> bool:
    """SPAs often return 200 with a noscript shell; avoid useless decks from that boilerplate."""
    if len(text) > 900:
        return False
    lower = text.lower()
    if "javascript" not in lower:
        return False
    hints = (
        "enable javascript",
        "javascript aktivieren",
        "javascript einschalten",
        "activer javascript",
        "full functionality",
        "fonctionnalités",
        "funktionsumfang",
    )
    return any(h in lower for h in hints)


def _extract_visible_text_playwright(url: str) -> str:
    """
    Render URL in headless Chromium and read visible body text.
    Used when static HTML only contains a noscript/JS-enable shell.
    Returns "" if Playwright is missing, the browser fails, or navigation is blocked.
    """
    try:
        from playwright.sync_api import sync_playwright
        from playwright.sync_api import TimeoutError as PlaywrightTimeoutError
    except ImportError:
        return ""

    try:
        assert_url_allowed_for_fetch(url)
    except WebExtractError:
        return ""

    timeout_ms = _playwright_timeout_ms()
    inner = ""
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=True)
            try:
                context = browser.new_context(
                    user_agent=CHROME_USER_AGENT,
                    locale="de-CH",
                    extra_http_headers={"Accept-Language": "de-CH,de;q=0.9,en-US;q=0.8,en;q=0.7"},
                )
                page = context.new_page()
                page.goto(url, wait_until="domcontentloaded", timeout=timeout_ms)
                try:
                    assert_url_allowed_for_fetch(page.url)
                except WebExtractError:
                    return ""
                try:
                    page.wait_for_function(
                        "document.body && document.body.innerText && document.body.innerText.trim().length > 400",
                        timeout=min(timeout_ms, 25_000),
                    )
                except PlaywrightTimeoutError:
                    pass
                inner = page.evaluate(
                    """() => {
                        const b = document.body;
                        return b && b.innerText ? b.innerText.trim() : '';
                    }"""
                )
            finally:
                browser.close()
    except Exception:
        return ""

    inner = (inner or "").strip()
    inner = re.sub(r"\n{3,}", "\n\n", inner)
    return inner.strip()


def fetch_and_extract_text(url: str) -> str:
    html = fetch_html(url)
    text = html_to_article_text(html)
    if not text:
        raise WebExtractError("Could not extract readable text from this page.")
    if _looks_like_javascript_required_placeholder(text):
        if _playwright_enabled():
            rendered = _extract_visible_text_playwright(url)
            if rendered and not _looks_like_javascript_required_placeholder(rendered) and len(rendered) > 200:
                return truncate_for_deck(rendered)
        raise WebExtractError(
            "This page loads its content with JavaScript, so we only see a short placeholder. "
            "Open the page in your browser, copy the article or product text, and paste it here instead. "
            "On the server, run `uv run playwright install chromium` so we can render JavaScript pages automatically."
        )
    return truncate_for_deck(text)
