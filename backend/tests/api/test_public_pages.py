"""The privacy policy and account deletion pages that the Play Store listing links to."""

from __future__ import annotations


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
    assert "/privacy" not in paths and "/delete-account" not in paths
