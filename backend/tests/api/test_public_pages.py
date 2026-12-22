"""The home page that Google sign-in links to, and the pages that the Play Store listing links to."""

from __future__ import annotations


def test_home_page(client):
    r = client.get("/")
    assert r.status_code == 200
    assert r.headers["content-type"].startswith("text/html")
    body = r.text
    # Google's sign-in consent screen needs the app name, its purpose and a privacy policy link here.
    assert "<h1>AdvocateMate</h1>" in body and "Signing in with Google" in body
    assert 'href="/privacy"' in body and 'href="/delete-account"' in body
    assert "not an official court service" in body
    assert "<script" not in body


def test_privacy_policy_page(client):
    r = client.get("/privacy")
    assert r.status_code == 200
    assert r.headers["content-type"].startswith("text/html")
    assert "default-src 'none'" in r.headers["content-security-policy"]
    body = r.text
    assert "AdvocateMate Privacy Policy" in body
    assert "MADALA RAMAKRISHNA" in body and "advocatemate2026@gmail.com" in body
    assert 'href="/delete-account"' in body
    assert "<script" not in body


def test_delete_account_page(client):
    r = client.get("/delete-account")
    assert r.status_code == 200
    body = r.text
    # Google Play requires the app name and developer name on the deletion page.
    assert "Delete your AdvocateMate account" in body and "MADALA RAMAKRISHNA" in body
    assert "mailto:advocatemate2026@gmail.com" in body
    assert 'href="/privacy"' in body
    assert "<script" not in body


def test_pages_are_not_in_the_api_schema(client):
    paths = client.get("/openapi.json").json()["paths"]
    assert "/" not in paths and "/privacy" not in paths and "/delete-account" not in paths
