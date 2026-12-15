"""Server settings, read once from ``WOGM_*`` environment variables (M8a).

Every limit that protects upstream services (NOAA NOMADS, AWS Open Data) or the
host lives here, so operators change one place. Defaults are the planner's
values accepted by the user (harness/PLAN.md, decision 5). No ``.env`` loader yet (M8).

Tests override settings by monkeypatching ``wogm.config.settings`` with
``Settings(...)`` or ``from_env({...})``; code must therefore read
``config.settings.<name>`` at call time instead of importing the object.

M8b adds the disk-cache caps, the per-client rate limits, ``WOGM_TRUST_PROXY`` and ``WOGM_DOCS``.
M6 adds ``WOGM_CORS_ORIGINS`` (opt-in CORS, off by default) and ``WOGM_PUBLIC_URL`` (base of the
absolute tile URLs in TileJSON documents). M8c adds ``WOGM_NOMADS_DISCOVERY_RESERVE`` and lowers
the ``WOGM_COLD_TILE_PER_MIN`` default from 30 to 10 (round-4 decision 7).

``WOGM_DATA_DIR`` stays in ``wogm.gfs`` (it is needed before any other module loads).
"""

from __future__ import annotations

import ipaddress
import os
import re
from collections.abc import Mapping
from dataclasses import dataclass
from urllib.parse import urlsplit


@dataclass(frozen=True)
class Settings:
    # Run window: explicit ``run`` ids outside the newest N cycles of a source get 404.
    keep_runs_gfs: int = 4  # 6-hourly cycles -> 24 h
    keep_runs_dafs: int = 6  # hourly cycles -> 6 h
    keep_runs_gtgn: int = 8  # 15-min nowcasts -> 2 h (M4b)
    # Process-wide upstream budgets (HTTP requests per sliding minute, per host family).
    nomads_per_min: int = 60  # NOMADS allows 120 hits/min per IP (2021 notice); we use half
    # Of those, kept for latest-run discovery (M8c): field loads stop at nomads_per_min - this.
    # Capped at nomads_per_min // 2 (Settings.effective_nomads_reserve).
    nomads_discovery_reserve: int = 10
    aws_per_min: int = 120
    # Field loads (download + decode) running at the same time.
    max_concurrent_downloads: int = 4
    # Seconds a request waits for a free download slot before answering 503 + Retry-After.
    download_wait_s: float = 15.0
    # Width (grid cells, 3 km each) of the transparent strip along the DAFS GTG eastern
    # boundary (M5c; measured band 9-12 cells). 0 disables the mask.
    gtg_east_edge_mask: int = 12
    # Disk caches (M8b): rendered tiles under data/tiles, GRIB records under data/gfs + data/dafs.
    # Pruning deletes out-of-window runs first, then the oldest files, down to 90 % of the cap.
    tile_cache_mb: int = 2048
    grib_cache_mb: int = 3072
    # Background pruning: every ``prune_interval_s`` or after ``prune_every_files`` new files.
    prune_interval_s: float = 600.0
    prune_every_files: int = 500
    # Per-client token buckets (M8b), keyed by client IP. Over the limit -> 429 + Retry-After.
    # Tile defaults raised by user decision (2026-12-11): 120/600 gave 429s on a 4K load, fast
    # zoom/pan and hourly slider stepping; 600/1200 measured 0 x 429 in all three (WORKLOG M8b).
    tile_rate_per_min: int = 1200  # all tile requests (cached or not): refill rate
    tile_burst: int = 600  # tile bucket size: requests a client may send at once
    # tile requests that had to load their field (download or decode); M8c: 30 -> 10 so one
    # client's allowance (<= 2 NOMADS hits per DAFS load) stays well inside the shared budget
    cold_tile_per_min: int = 10
    api_rate_per_min: int = 30  # AWC proxy endpoints (/api/pireps, /api/advisories)
    max_tracked_clients: int = 10_000  # LRU bound on the number of tracked client addresses
    # Number of reverse proxies in front of the server whose X-Forwarded-For entries are trusted.
    # 0 (default): use the TCP peer address and ignore X-Forwarded-For. 1: one proxy (nginx,
    # Caddy, ...) -> the rightmost X-Forwarded-For entry, i.e. the address that proxy saw.
    trust_proxy: int = 0
    # Serve /docs, /redoc and /openapi.json (WOGM_DOCS=0 hides them, e.g. on public hosts).
    docs: bool = True
    # Cross-origin embedding (M6, user decision 4: off by default). Empty = no CORS headers at all.
    # Otherwise a tuple of exact origins ("https://maps.example.org") or ("*",) for any site.
    # Applies to GET/HEAD on /tiles/, /tilejson/ and /api/ only; credentials are never allowed.
    cors_origins: tuple[str, ...] = ()
    # Public base URL of this server ("https://wx.example.org" or "https://example.org/wogm").
    # When set, TileJSON tile URLs are built from it and the request's Host header is ignored.
    # Empty: built from the request (scheme + validated Host header + root path).
    public_url: str = ""

    @property
    def effective_nomads_reserve(self) -> int:
        """``nomads_discovery_reserve`` capped so at least half the NOMADS budget (and >= 1
        request) stays usable by field loads (e.g. ``WOGM_NOMADS_PER_MIN=6`` -> reserve 3)."""
        return max(0, min(self.nomads_discovery_reserve, self.nomads_per_min // 2, self.nomads_per_min - 1))

    def keep_runs(self, source: str) -> int:
        """Run-window length for a source name (``gfs``, ``dafs``, ``gtgn``)."""
        try:
            return {"gfs": self.keep_runs_gfs, "dafs": self.keep_runs_dafs, "gtgn": self.keep_runs_gtgn}[
                source
            ]
        except KeyError:
            raise KeyError(f"no run window configured for source {source!r}") from None


def env_int(env: Mapping[str, str], name: str, default: int, lo: int, hi: int) -> int:
    """Integer env var with bounds; empty/unset -> default; anything else invalid -> ValueError."""
    raw = env.get(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
    except ValueError as exc:
        raise ValueError(f"{name} must be an integer, got {raw!r}") from exc
    if not (lo <= value <= hi):
        raise ValueError(f"{name} must be in {lo}..{hi}, got {value}")
    return value


def env_bool(env: Mapping[str, str], name: str, default: bool) -> bool:
    """Boolean env var: 1/true/yes/on or 0/false/no/off (any case); empty/unset -> default."""
    raw = env.get(name, "").strip().lower()
    if not raw:
        return default
    if raw in {"1", "true", "yes", "on"}:
        return True
    if raw in {"0", "false", "no", "off"}:
        return False
    raise ValueError(f"{name} must be 0 or 1, got {raw!r}")


_HOST_LABEL = r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?"
_HOSTNAME_RE = re.compile(rf"{_HOST_LABEL}(?:\.{_HOST_LABEL})*")
_DEFAULT_PORTS = {"http": 80, "https": 443}


def valid_host(host: str) -> bool:
    """True for a DNS name (letters, digits, hyphens, dots), an IPv4 address or an IPv6 address."""
    if not host or len(host) > 253 or "%" in host:  # no IPv6 zone ids
        return False
    try:
        ipaddress.ip_address(host)
        return True
    except ValueError:
        return bool(_HOSTNAME_RE.fullmatch(host.lower()))


def _split_http_url(name: str, raw: str, allow_path: bool) -> tuple[str, str, int | None, str]:
    """(scheme, host, port, path) of an http(s) URL, or ValueError naming the env var."""
    try:
        u = urlsplit(raw)
        port = u.port
    except ValueError as exc:
        raise ValueError(f"{name}: invalid URL {raw!r}: {exc}") from None
    scheme = u.scheme.lower()
    if scheme not in _DEFAULT_PORTS:
        raise ValueError(f"{name}: {raw!r} must start with http:// or https://")
    if u.username is not None or u.password is not None or "@" in u.netloc:
        raise ValueError(f"{name}: {raw!r} must not contain user info")
    if u.query or u.fragment or "?" in raw or "#" in raw:
        raise ValueError(f"{name}: {raw!r} must not contain a query or fragment")
    host = (u.hostname or "").lower()
    if not valid_host(host):
        raise ValueError(f"{name}: {raw!r} has no valid host name")
    if port == 0:
        raise ValueError(f"{name}: port 0 in {raw!r}")
    path = u.path.rstrip("/")
    if path and not allow_path:
        raise ValueError(f"{name}: an origin has no path, got {raw!r} (use scheme://host[:port])")
    if path and not re.fullmatch(r"(/[A-Za-z0-9._~!$&'()*+,;=:@%-]+)+", path):
        raise ValueError(f"{name}: invalid path in {raw!r}")
    if port == _DEFAULT_PORTS[scheme]:
        port = None  # browsers send origins without the default port
    return scheme, host, port, path


def _join_netloc(host: str, port: int | None) -> str:
    h = f"[{host}]" if ":" in host else host  # IPv6 literal
    return h if port is None else f"{h}:{port}"


def parse_cors_origins(raw: str, name: str = "WOGM_CORS_ORIGINS") -> tuple[str, ...]:
    """Comma list of exact origins, or ``*``; empty -> ``()`` (CORS off). Invalid -> ValueError.

    Each origin is normalised the way browsers send the ``Origin`` header: lower-case scheme and
    host, no default port, no trailing slash. Paths, queries, wildcards inside host names and
    ``*`` mixed with other origins are refused.
    """
    items = [item.strip() for item in raw.split(",")]
    items = [item for item in items if item]
    if not items:
        return ()
    if "*" in items:
        if len(items) > 1:
            raise ValueError(f"{name}: '*' cannot be combined with other origins, got {raw!r}")
        return ("*",)
    out: list[str] = []
    for item in items:
        if "*" in item:
            raise ValueError(f"{name}: wildcards inside an origin are not supported, got {item!r}")
        scheme, host, port, _ = _split_http_url(name, item, allow_path=False)
        origin = f"{scheme}://{_join_netloc(host, port)}"
        if origin not in out:
            out.append(origin)
    return tuple(out)


def parse_public_url(raw: str, name: str = "WOGM_PUBLIC_URL") -> str:
    """``scheme://host[:port][/prefix]`` without a trailing slash; empty -> ``""``. Invalid -> ValueError."""
    raw = raw.strip()
    if not raw:
        return ""
    scheme, host, port, path = _split_http_url(name, raw, allow_path=True)
    return f"{scheme}://{_join_netloc(host, port)}{path}"


def from_env(env: Mapping[str, str] | None = None) -> Settings:
    """Build settings from ``env`` (default: ``os.environ``)."""
    e = os.environ if env is None else env
    d = Settings()
    return Settings(
        keep_runs_gfs=env_int(e, "WOGM_KEEP_RUNS_GFS", d.keep_runs_gfs, 1, 200),
        keep_runs_dafs=env_int(e, "WOGM_KEEP_RUNS_DAFS", d.keep_runs_dafs, 1, 200),
        keep_runs_gtgn=env_int(e, "WOGM_KEEP_RUNS_GTGN", d.keep_runs_gtgn, 1, 200),
        nomads_per_min=env_int(e, "WOGM_NOMADS_PER_MIN", d.nomads_per_min, 1, 10_000),
        nomads_discovery_reserve=env_int(
            e, "WOGM_NOMADS_DISCOVERY_RESERVE", d.nomads_discovery_reserve, 0, 10_000
        ),
        aws_per_min=env_int(e, "WOGM_AWS_PER_MIN", d.aws_per_min, 1, 10_000),
        max_concurrent_downloads=env_int(
            e, "WOGM_MAX_CONCURRENT_DOWNLOADS", d.max_concurrent_downloads, 1, 64
        ),
        gtg_east_edge_mask=env_int(e, "WOGM_GTG_EAST_EDGE_MASK", d.gtg_east_edge_mask, 0, 200),
        tile_cache_mb=env_int(e, "WOGM_TILE_CACHE_MB", d.tile_cache_mb, 1, 10_000_000),
        grib_cache_mb=env_int(e, "WOGM_GRIB_CACHE_MB", d.grib_cache_mb, 1, 10_000_000),
        tile_rate_per_min=env_int(e, "WOGM_TILE_RATE_PER_MIN", d.tile_rate_per_min, 1, 1_000_000),
        tile_burst=env_int(e, "WOGM_TILE_BURST", d.tile_burst, 1, 1_000_000),
        cold_tile_per_min=env_int(e, "WOGM_COLD_TILE_PER_MIN", d.cold_tile_per_min, 1, 1_000_000),
        api_rate_per_min=env_int(e, "WOGM_API_RATE_PER_MIN", d.api_rate_per_min, 1, 1_000_000),
        trust_proxy=env_int(e, "WOGM_TRUST_PROXY", d.trust_proxy, 0, 5),
        docs=env_bool(e, "WOGM_DOCS", d.docs),
        cors_origins=parse_cors_origins(e.get("WOGM_CORS_ORIGINS", "")),
        public_url=parse_public_url(e.get("WOGM_PUBLIC_URL", "")),
    )


HITS_PER_COLD_LOAD = 2  # a cold DAFS field load: one idx GET + one range GET (GFS fallback: 1-2)


def budget_warnings(s: Settings) -> list[str]:
    """Startup warnings about limits that let one client use up a shared budget (M8c)."""
    out: list[str] = []
    reserve = s.effective_nomads_reserve
    if reserve != s.nomads_discovery_reserve:
        out.append(
            f"WOGM_NOMADS_DISCOVERY_RESERVE={s.nomads_discovery_reserve} capped to {reserve} "
            f"(at most half of WOGM_NOMADS_PER_MIN={s.nomads_per_min})"
        )
    loads = s.nomads_per_min - reserve
    if HITS_PER_COLD_LOAD * s.cold_tile_per_min > loads:
        out.append(
            f"WOGM_COLD_TILE_PER_MIN={s.cold_tile_per_min} lets one client spend up to "
            f"{HITS_PER_COLD_LOAD * s.cold_tile_per_min} NOMADS hits/min, more than the "
            f"{loads}/min left for field loads (WOGM_NOMADS_PER_MIN={s.nomads_per_min} minus "
            f"{reserve} reserved for discovery): one client can starve the others"
        )
    return out


def describe(s: Settings) -> list[str]:
    """Human-readable lines about the embedding settings, logged at startup (M6)."""
    if not s.cors_origins:
        cors = "CORS off (WOGM_CORS_ORIGINS empty): only same-origin pages can read the API"
    elif s.cors_origins == ("*",):
        cors = "CORS on for any origin ('*', GET/HEAD, no credentials) on /tiles, /tilejson, /api"
    else:
        origins = ", ".join(s.cors_origins)
        cors = f"CORS on for {origins} (GET/HEAD, no credentials) on /tiles, /tilejson, /api"
    if s.public_url:
        base = f"TileJSON tile URLs use WOGM_PUBLIC_URL={s.public_url} (request Host header ignored)"
    else:
        base = (
            "TileJSON tile URLs use the request's scheme and Host header (set WOGM_PUBLIC_URL behind a proxy)"
        )
    return [cors, base]


settings: Settings = from_env()
