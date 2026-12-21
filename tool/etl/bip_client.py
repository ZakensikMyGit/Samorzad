"""Grzeczny klient HTTP do BIP: cache na dysku + przerwa między zapytaniami.

Zasady:
- każda odpowiedź ląduje w cache; załączniki (PDF) nie zmieniają się,
  więc pobieramy je TYLKO RAZ, a strony HTML odświeżamy najwyżej raz na dobę,
- między prawdziwymi zapytaniami do serwera czekamy `delay` sekund,
- przedstawiamy się neutralnym User-Agentem (bez danych autora).
"""

from __future__ import annotations

import hashlib
import time
import urllib.error
import urllib.request
from pathlib import Path

USER_AGENT = "JawnySamorzadETL/0.1 (+polite; cached; 1 req / few s)"


class BipClient:
    def __init__(self, cache_dir: Path, delay: float = 3.0, html_ttl_hours: float = 24):
        self.cache_dir = cache_dir
        self.delay = delay
        self.html_ttl = html_ttl_hours * 3600
        self._last_request = 0.0
        self.network_hits = 0
        cache_dir.mkdir(parents=True, exist_ok=True)

    def _cache_path(self, url: str) -> Path:
        return self.cache_dir / hashlib.sha1(url.encode()).hexdigest()

    def get(self, url: str, *, immutable: bool = False) -> bytes:
        """Zwraca treść spod `url`. `immutable=True` = nigdy nie pobieraj ponownie."""
        path = self._cache_path(url)
        if path.exists():
            age = time.time() - path.stat().st_mtime
            if immutable or age < self.html_ttl:
                return path.read_bytes()

        data = self._fetch(url)
        path.write_bytes(data)
        return data

    def _fetch(self, url: str, retries: int = 2) -> bytes:
        for attempt in range(retries + 1):
            wait = self.delay - (time.monotonic() - self._last_request)
            if wait > 0:
                time.sleep(wait)
            self._last_request = time.monotonic()
            self.network_hits += 1
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            try:
                with urllib.request.urlopen(req, timeout=30) as resp:
                    return resp.read()
            except urllib.error.HTTPError as e:
                # 429/5xx = serwer prosi o spokój -> długa przerwa i ponowienie.
                if e.code in (429, 500, 502, 503, 504) and attempt < retries:
                    time.sleep(60)
                    continue
                raise
            except (urllib.error.URLError, TimeoutError, ConnectionError):
                # Chwilowy problem z siecią/serwerem: przerwa i ponowienie.
                if attempt < retries:
                    time.sleep(30)
                    continue
                raise
        raise RuntimeError("unreachable")
