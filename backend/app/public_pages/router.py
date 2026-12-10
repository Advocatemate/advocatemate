"""Public web pages the app stores link to: the privacy policy and the account deletion page.

Plain HTML with no scripts or outside resources, served from files next to this module.
"""

from __future__ import annotations

from pathlib import Path

from fastapi import FastAPI
from fastapi.responses import HTMLResponse

_DIR = Path(__file__).parent
_PAGES = {"/privacy": "privacy.html", "/delete-account": "delete-account.html"}
_HEADERS = {
    "Cache-Control": "public, max-age=3600",
    "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'",
}


def install(app: FastAPI) -> None:
    for path, name in _PAGES.items():
        app.add_api_route(path, _endpoint((_DIR / name).read_text(encoding="utf-8")), methods=["GET"],
                          include_in_schema=False, name=name.removesuffix(".html"))


def _endpoint(html: str):
    def page() -> HTMLResponse:
        return HTMLResponse(html, headers=_HEADERS)

    return page
