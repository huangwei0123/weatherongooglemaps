"""NOAA Aviation Weather Center (AWC) Data API client: PIREPs, SIGMETs and G-AIRMETs as GeoJSON.

Endpoints (verified 2026-12-10, ``format=json``):

- ``/api/data/pirep``: needs ``bbox=minLat,minLon,maxLat,maxLon`` (or stations); ``age`` in hours.
  At most 400 reports are returned (newest first), so a busy CONUS window is truncated.
  ``date=YYYYMMDD_HHMM`` + ``age`` returns the window ending at ``date`` (both ends inclusive);
  a fractional ``age=0.5`` and a ``date`` in the near future are accepted (verified 2026-12-11).
  :func:`pireps` therefore splits a request into fixed, cacheable half-hour windows (M5c),
  fetched concurrently (M8a). Since M8c they are always fetched for one fixed region
  (``PIREP_REGION``, CONUS) and filtered locally to the client's bbox, so the upstream cache
  keys never depend on client input: every request draws on the same ``2 * MAX_AGE_H`` keys.
- ``/api/data/airsigmet``: US domestic SIGMETs (incl. convective) / AIRMETs; altitudes in ft.
- ``/api/data/isigmet``: international SIGMETs (ICAO format); ``coords`` is a ring, or a list
  of rings when ``geom == "AREAS"``.
- ``/api/data/gairmet``: CONUS G-AIRMETs (SIERRA / TANGO / ZULU); lat/lon come as strings;
  base/top in hundreds of feet as strings (``"FZL"`` and ``"SFC"`` occur).

AWC asks clients to send a descriptive User-Agent, keep requests small and infrequent (limit
100 requests/min) and cache. Every upstream response is cached per (endpoint, params) for
``TTL_S`` seconds (5 min); closed PIREP windows (ended more than 10 min ago) for
``CLOSED_TTL_S`` (1 h). Concurrent misses of the same (endpoint, params) collapse to one
upstream request, a global sliding-window guard keeps us far below the AWC limit, and a stale
copy (up to ``STALE_MAX_S``) is served when AWC is unreachable. The key set is fixed (M8c:
``2 * MAX_AGE_H`` PIREP windows + ``len(ADVISORY_TYPES)`` advisories), and an import-time check
keeps it within the guard, so a cold start of every key fits in one minute and no client can
starve others by choosing bboxes or ages. When the guard refuses, :class:`AwcRateLimited` carries
``retry_after`` (seconds until the oldest guard entry leaves the minute).
"""

from __future__ import annotations

import logging
import math
import threading
import time
from collections import deque
from collections.abc import Callable
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime, timedelta
from typing import Any

import httpx

from wogm.limits import KeyedLocks

log = logging.getLogger("wogm.awc")

BASE_URL = "https://aviationweather.gov/api/data"
USER_AGENT = "wogm/0.1 (aviation weather tile viewer)"  # generic; never put personal data here
TIMEOUT = httpx.Timeout(10.0)
TTL_S = 300.0  # 5 min per (endpoint, params)
CLOSED_TTL_S = 3600.0  # PIREP windows whose end is CLOSED_AFTER_S in the past change rarely
CLOSED_AFTER_S = 600.0  # late reports still arrive for ~10 min after a window ends
WINDOW_MIN = 30  # PIREP window length in minutes (aligned to :00 / :30 UTC)
STALE_MAX_S = 3600.0  # serve a cached copy up to 1 h old when AWC fails
MAX_UPSTREAM_PER_MIN = 20  # our own guard, well below AWC's 100 requests/min
MAX_CACHE_ENTRIES = 128  # PIREP windows are cached individually
MAX_RESULTS = 400  # AWC returns at most 400 entries; a full page means "truncated"
PIREP_FETCH_WORKERS = 6  # PIREP windows fetched in parallel (all 5 of the default 2 h request)

ENDPOINTS = {"pirep", "airsigmet", "isigmet", "gairmet"}
ADVISORY_TYPES = {"sigmet": "airsigmet", "isigmet": "isigmet", "gairmet": "gairmet"}

CONUS_BBOX = (20.0, -130.0, 55.0, -60.0)  # minLat, minLon, maxLat, maxLon (AWC order)
# M8c (user decision 1): upstream PIREPs are only ever requested for this region; a client's
# bbox is a local filter, clipped to it.
PIREP_REGION = CONUS_BBOX
DEFAULT_AGE_H = 2
MAX_AGE_H = 6
PIREP_KEYS = 2 * MAX_AGE_H  # distinct upstream PIREP windows at any moment (see pirep_windows)


def check_guard_fits_all_keys() -> None:
    """A cold start of every upstream key (all PIREP windows + all advisory types) must fit in
    the guard's minute, so no mix of client requests can make one key starve another (M8c)."""
    keys = PIREP_KEYS + len(ADVISORY_TYPES)
    if keys > MAX_UPSTREAM_PER_MIN:
        raise RuntimeError(f"{keys} AWC upstream keys exceed the guard of {MAX_UPSTREAM_PER_MIN}/min")


check_guard_fits_all_keys()
FL_TOLERANCE = 20  # hundreds of feet: ±2000 ft

# Intensity words -> category. Ranges such as "LGT-MOD" take the upper bound (hazard display).
_TURB_CAT = {
    "NEG": "none", "SMTH": "none", "SMTH-LGT": "light", "LGT": "light", "LGT-MOD": "moderate",
    "MOD": "moderate", "MOD-SEV": "severe", "SEV": "severe", "SEV-EXTM": "severe", "EXTM": "severe",
}  # fmt: skip
_ICE_CAT = {
    "NEG": "none", "TRC": "light", "TRC-LGT": "light", "LGT": "light",
    "LGT-MOD": "moderate", "MOD": "moderate", "MOD-SEV": "severe", "HVY": "severe", "SEV": "severe",
}  # fmt: skip
_RANK = {None: -1, "none": 0, "light": 1, "moderate": 2, "severe": 3}


class AwcError(RuntimeError):
    """AWC could not be reached (or answered an error) and no usable cached copy exists."""


class AwcRateLimited(AwcError):
    """Our own upstream guard refused a request and no cached copy exists.

    ``retry_after``: seconds until the oldest guard entry leaves the sliding minute (>= 1).
    """

    def __init__(self, message: str, retry_after: float = 60.0) -> None:
        super().__init__(message)
        self.retry_after = max(1, math.ceil(retry_after))


# ---------------------------------------------------------------- cache + fetch


class AwcClient:
    """Cached, rate-guarded JSON fetcher for the AWC Data API.

    ``clock`` and ``transport`` are injectable for tests (monkeypatched time, httpx.MockTransport).
    """

    def __init__(
        self,
        clock: Callable[[], float] = time.monotonic,
        transport: httpx.BaseTransport | None = None,
        ttl_s: float = TTL_S,
    ) -> None:
        self.clock = clock
        self.transport = transport
        self.ttl_s = ttl_s
        self.upstream_requests = 0
        # key -> (clock time, UTC ISO, data, ttl seconds)
        self._cache: dict[tuple, tuple[float, str, Any, float]] = {}
        self._recent: deque[float] = deque()
        self._lock = threading.Lock()  # guards the cache and the guard deque; never held during I/O
        self._fetch_locks = KeyedLocks()  # single-flight per (endpoint, params)

    def clear(self) -> None:
        with self._lock:
            self._cache.clear()
            self._recent.clear()

    def _client(self) -> httpx.Client:
        return httpx.Client(
            timeout=TIMEOUT,
            headers={"User-Agent": USER_AGENT, "Accept": "application/json"},
            follow_redirects=True,
            transport=self.transport,
        )

    def _allow_upstream(self, now: float) -> bool:
        while self._recent and now - self._recent[0] >= 60.0:
            self._recent.popleft()
        return len(self._recent) < MAX_UPSTREAM_PER_MIN

    def _retry_after(self, now: float) -> float:
        """Seconds until the guard admits one more request (call under ``_lock``)."""
        return 60.0 - (now - self._recent[0]) if self._recent else 1.0

    def get(self, endpoint: str, params: dict[str, str], ttl_s: float | None = None) -> tuple[Any, dict]:
        """Return ``(data, info)``; info has ``cached``, ``stale``, ``age_s`` and ``fetched_at``.

        ``ttl_s`` (default: the client's TTL) is stored with a freshly fetched entry, so a
        closed PIREP window can be kept longer than the open one.
        """
        if endpoint not in ENDPOINTS:
            raise ValueError(f"unknown AWC endpoint {endpoint!r}")
        params = {**params, "format": "json"}
        key = (endpoint, tuple(sorted(params.items())))
        # one upstream request at a time per (endpoint, params): concurrent misses for a key
        # collapse to one, while different keys (e.g. PIREP windows) are fetched in parallel
        with self._fetch_locks.hold(key):
            now = self.clock()
            with self._lock:
                hit = self._cache.get(key)
                if hit is not None and now - hit[0] < hit[3]:
                    log.info("AWC cache hit %s %s (age %.0f s)", endpoint, _qs(params), now - hit[0])
                    return hit[2], _info(hit, now, cached=True, stale=False)
                allowed = self._allow_upstream(now)
                if allowed:
                    self._recent.append(now)
                else:
                    wait = self._retry_after(now)
            if not allowed:
                limited = AwcRateLimited("upstream request budget exhausted", retry_after=wait)
                return self._stale(key, now, endpoint, limited)
            try:
                data = self._fetch(endpoint, params)
            except AwcError as exc:
                return self._stale(key, now, endpoint, exc)
            entry = (now, _utc_now(), data, self.ttl_s if ttl_s is None else ttl_s)
            with self._lock:
                self._cache[key] = entry
                while len(self._cache) > MAX_CACHE_ENTRIES:  # drop the oldest entry
                    oldest = min(self._cache, key=lambda k: self._cache[k][0])
                    self._cache.pop(oldest)
            return data, _info(entry, now, cached=False, stale=False)

    def _stale(self, key: tuple, now: float, endpoint: str, exc: AwcError) -> tuple[Any, dict]:
        with self._lock:
            hit = self._cache.get(key)
        if hit is not None and now - hit[0] < STALE_MAX_S:
            log.warning("AWC %s: %s; serving cached copy (age %.0f s)", endpoint, exc, now - hit[0])
            return hit[2], _info(hit, now, cached=True, stale=True)
        raise exc

    def _fetch(self, endpoint: str, params: dict[str, str]) -> Any:
        url = f"{BASE_URL}/{endpoint}"
        with self._lock:
            self.upstream_requests += 1
        log.info("AWC upstream GET %s?%s", url, _qs(params))
        try:
            with self._client() as client:
                r = client.get(url, params=params)
        except httpx.HTTPError as exc:
            raise AwcError(f"AWC {endpoint} request failed: {exc}") from exc
        if r.status_code == 204:  # valid request, no data
            return []
        if r.status_code != 200:
            raise AwcError(f"AWC {endpoint} answered HTTP {r.status_code}: {r.text[:200]}")
        try:
            data = r.json()
        except ValueError as exc:
            raise AwcError(f"AWC {endpoint} returned invalid JSON") from exc
        if not isinstance(data, list):
            raise AwcError(f"AWC {endpoint} returned an unexpected payload: {str(data)[:200]}")
        return data


def _utc_now() -> str:
    return datetime.now(UTC).strftime("%Y-%m-%dT%H:%M:%SZ")


def _info(entry: tuple[float, str, Any, float], now: float, cached: bool, stale: bool) -> dict:
    return {"cached": cached, "stale": stale, "age_s": round(now - entry[0]), "fetched_at": entry[1]}


def _qs(params: dict[str, str]) -> str:
    return "&".join(f"{k}={v}" for k, v in sorted(params.items()))


client = AwcClient()


# ---------------------------------------------------------------- parameter helpers


def parse_bbox(text: str | None) -> tuple[float, float, float, float]:
    """``"minLat,minLon,maxLat,maxLon"`` -> tuple, rounded outward to whole degrees (better cache reuse)."""
    if not text:
        return CONUS_BBOX
    try:
        lat0, lon0, lat1, lon1 = (float(v) for v in text.split(","))
    except ValueError as exc:
        raise ValueError("bbox must be minLat,minLon,maxLat,maxLon") from exc
    if not all(math.isfinite(v) for v in (lat0, lon0, lat1, lon1)):
        raise ValueError("bbox values must be finite numbers")
    if not (-90 <= lat0 < lat1 <= 90) or not (-180 <= lon0 < lon1 <= 180):
        raise ValueError("bbox must satisfy -90 <= minLat < maxLat <= 90 and -180 <= minLon < maxLon <= 180")
    return (
        float(math.floor(lat0)),
        float(math.floor(lon0)),
        float(math.ceil(lat1)),
        float(math.ceil(lon1)),
    )


def bbox_param(bbox: tuple[float, float, float, float]) -> str:
    return ",".join(f"{v:g}" for v in bbox)


def parse_fl(value: str | int | None) -> int | None:
    """``"FL340"``, ``"340"`` or ``340`` -> 340 (hundreds of feet); ``None``/``""`` -> None."""
    if value is None or value == "":
        return None
    s = str(value).strip().upper().removeprefix("FL")
    if not s.isdigit() or not (0 <= int(s) <= 600):
        raise ValueError(f"invalid flight level {value!r}")
    return int(s)


# ---------------------------------------------------------------- normalisation


def _iso(epoch: Any) -> str | None:
    if epoch is None or epoch == "":
        return None
    if isinstance(epoch, str):
        return epoch
    return datetime.fromtimestamp(int(epoch), UTC).strftime("%Y-%m-%dT%H:%M:%SZ")


def _num(v: Any) -> float | None:
    try:
        f = float(v)
    except (TypeError, ValueError):
        return None
    return f if math.isfinite(f) else None


def _fl_from_feet(v: Any) -> int | None:
    f = _num(v)
    return None if f is None else int(round(f / 100.0))


def _fl_from_hundreds(v: Any) -> int | None:
    """G-AIRMET ``"160"`` -> 160; ``"SFC"`` -> 0; ``"FZL"`` / None -> None."""
    if v is None:
        return None
    s = str(v).strip().upper()
    if s == "SFC":
        return 0
    return int(s) if s.isdigit() else None


def _blank(v: Any) -> Any:
    return None if v == "" else v


def turb_category(intensity: str | None) -> str | None:
    if not intensity:
        return None
    return _TURB_CAT.get(intensity.upper(), "light" if "LGT" in intensity.upper() else None)


def ice_category(intensity: str | None) -> str | None:
    if not intensity:
        return None
    return _ICE_CAT.get(intensity.upper(), "light" if "LGT" in intensity.upper() else None)


def _pirep_hazard(turb: str | None, ice: str | None) -> tuple[str, str]:
    """Primary hazard for the map symbol: the more severe of turbulence and icing (tie -> turbulence)."""
    if _RANK[turb] <= 0 and _RANK[ice] <= 0:
        return "none" if (turb == "none" or ice == "none") else "other", "none"
    if _RANK[ice] > _RANK[turb]:
        return "ice", ice or "none"
    return "turb", turb or "none"


def pirep_feature(rep: dict) -> dict | None:
    lat, lon = _num(rep.get("lat")), _num(rep.get("lon"))
    if lat is None or lon is None:
        return None
    tb_int, ic_int = _blank(rep.get("tbInt1")), _blank(rep.get("icgInt1"))
    turb, ice = turb_category(tb_int), ice_category(ic_int)
    hazard, severity = _pirep_hazard(turb, ice)
    fl = rep.get("fltLvl")
    props = {
        "kind": "pirep",
        "report_type": rep.get("pirepType") or "PIREP",
        "obs_time": _iso(rep.get("obsTime")),
        "fl": int(fl) if isinstance(fl, int | float) else None,
        "fl_type": _blank(rep.get("fltLvlType")),
        "aircraft": _blank(rep.get("acType")),
        "turb_intensity": tb_int,
        "turb_type": _blank(rep.get("tbType1")),
        "turb_freq": _blank(rep.get("tbFreq1")),
        "turb_base": rep.get("tbBas1"),
        "turb_top": rep.get("tbTop1"),
        "turb_category": turb,
        "ice_intensity": ic_int,
        "ice_type": _blank(rep.get("icgType1")),
        "ice_base": rep.get("icgBas1"),
        "ice_top": rep.get("icgTop1"),
        "ice_category": ice,
        "hazard": hazard,
        "severity": severity,
        "temp_c": rep.get("temp"),
        "wind_dir": rep.get("wdir"),
        "wind_kt": rep.get("wspd"),
        "raw": rep.get("rawOb", ""),
    }
    return {"type": "Feature", "geometry": {"type": "Point", "coordinates": [lon, lat]}, "properties": props}


def _ring(points: list) -> list[list[float]]:
    out: list[list[float]] = []
    for p in points:
        lat, lon = _num(p.get("lat")), _num(p.get("lon"))
        if lat is not None and lon is not None:
            out.append([lon, lat])
    return out


def _geometry(coords: Any, line: bool = False) -> dict | None:
    """AWC coords (ring, or list of rings) -> GeoJSON Polygon / MultiPolygon / LineString / Point."""
    if not isinstance(coords, list) or not coords:
        return None
    if isinstance(coords[0], list):  # "AREAS": several rings
        polys = [g for g in (_geometry(c) for c in coords) if g and g["type"] == "Polygon"]
        if not polys:
            return None
        if len(polys) == 1:
            return polys[0]
        return {"type": "MultiPolygon", "coordinates": [p["coordinates"] for p in polys]}
    ring = _ring(coords)
    if not ring:
        return None
    if len(ring) == 1:
        return {"type": "Point", "coordinates": ring[0]}
    closed = ring[0] == ring[-1]
    if line or len(ring) < 3 or (not closed and len(ring) < 4):
        return {"type": "LineString", "coordinates": ring}
    if not closed:
        ring.append(ring[0])
    return {"type": "Polygon", "coordinates": [ring]}


def airsigmet_feature(a: dict) -> dict | None:
    geom = _geometry(a.get("coords"))
    if geom is None:
        return None
    lows = [v for v in (a.get("altitudeLow1"), a.get("altitudeLow2")) if v is not None]
    highs = [v for v in (a.get("altitudeHi1"), a.get("altitudeHi2")) if v is not None]
    props = {
        "kind": "sigmet",
        "product": a.get("airSigmetType") or "SIGMET",
        "id": " ".join(str(v) for v in (a.get("icaoId"), a.get("seriesId")) if v),
        "hazard": a.get("hazard"),
        "severity": a.get("severity"),
        "qualifier": None,
        "base_fl": _fl_from_feet(min(lows)) if lows else None,
        "top_fl": _fl_from_feet(max(highs)) if highs else None,
        "valid_from": _iso(a.get("validTimeFrom")),
        "valid_to": _iso(a.get("validTimeTo")),
        "raw": a.get("rawAirSigmet", ""),
    }
    return {"type": "Feature", "geometry": geom, "properties": props}


def isigmet_feature(s: dict) -> dict | None:
    geom = _geometry(s.get("coords"))
    if geom is None:
        return None
    props = {
        "kind": "isigmet",
        "product": "SIGMET",
        "id": " ".join(str(v) for v in (s.get("firId"), s.get("seriesId")) if v),
        "fir": s.get("firName"),
        "hazard": s.get("hazard"),
        "severity": None,
        "qualifier": s.get("qualifier"),
        "base_fl": _fl_from_feet(s.get("base")),
        "top_fl": _fl_from_feet(s.get("top")),
        "valid_from": _iso(s.get("validTimeFrom")),
        "valid_to": _iso(s.get("validTimeTo")),
        "raw": s.get("rawSigmet", ""),
    }
    return {"type": "Feature", "geometry": geom, "properties": props}


def gairmet_feature(g: dict) -> dict | None:
    geom = _geometry(g.get("coords"), line=str(g.get("geom", "")).upper() == "LINE")
    if geom is None:
        return None
    props = {
        "kind": "gairmet",
        "product": g.get("product"),
        "id": g.get("tag"),
        "hazard": g.get("hazard"),
        "severity": g.get("severity"),
        "qualifier": g.get("due_to"),
        "base": g.get("base"),
        "top": g.get("top"),
        "base_fl": _fl_from_hundreds(g.get("base")),
        "top_fl": _fl_from_hundreds(g.get("top")),
        "level": g.get("level"),  # freezing-level contours (FZLVL)
        "forecast_hour": g.get("forecastHour"),
        "valid_time": g.get("validTime"),
        "valid_from": _iso(g.get("issueTime")),
        "valid_to": _iso(g.get("expireTime")),
        "raw": None,
    }
    return {"type": "Feature", "geometry": geom, "properties": props}


_NORMALISERS: dict[str, Callable[[dict], dict | None]] = {
    "pirep": pirep_feature,
    "airsigmet": airsigmet_feature,
    "isigmet": isigmet_feature,
    "gairmet": gairmet_feature,
}


def to_feature_collection(endpoint: str, records: list[dict], info: dict | None = None) -> dict:
    """Normalise an AWC JSON list into a GeoJSON FeatureCollection with a ``metadata`` member."""
    norm = _NORMALISERS[endpoint]
    features = [f for f in (norm(r) for r in records if isinstance(r, dict)) if f is not None]
    meta = {
        "source": "NOAA/NWS Aviation Weather Center",
        "endpoint": f"{BASE_URL}/{endpoint}",
        "upstream_count": len(records),
        "count": len(features),
        "truncated": len(records) >= MAX_RESULTS,
        **(info or {}),
    }
    return {"type": "FeatureCollection", "features": features, "metadata": meta}


def overlaps_fl(props: dict, fl: int, tol: int = FL_TOLERANCE) -> bool:
    """True when a PIREP is within ±tol (hundreds of ft) of ``fl``, by its flight level or its
    reported turbulence/icing layer (base-top)."""
    lo, hi = fl - tol, fl + tol
    if props.get("fl") is not None and lo <= props["fl"] <= hi:
        return True
    for base_key, top_key in (("turb_base", "turb_top"), ("ice_base", "ice_top")):
        b, t = props.get(base_key), props.get(top_key)
        if b is None and t is None:
            continue
        b = t if b is None else b
        t = b if t is None else t
        if min(b, t) <= hi and max(b, t) >= lo:
            return True
    return False


def filter_fl(fc: dict, fl: int | None, tol: int = FL_TOLERANCE) -> dict:
    if fl is None:
        return fc
    feats = [f for f in fc["features"] if overlaps_fl(f["properties"], fl, tol)]
    meta = {**fc.get("metadata", {}), "count": len(feats), "fl_filter": {"fl": fl, "tolerance_ft": tol * 100}}
    return {**fc, "features": feats, "metadata": meta}


# ---------------------------------------------------------------- public API


def utcnow() -> datetime:
    """Wall clock for PIREP windows (monkeypatched in tests)."""
    return datetime.now(UTC)


def _fmt(t: datetime) -> str:
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


def all_pirep_windows(now: datetime) -> list[tuple[datetime, datetime]]:
    """The fixed set of ``PIREP_KEYS`` upstream windows ``(start, end)`` at time ``now``, newest first.

    Windows are aligned to :00/:30 UTC so their cache keys stay stable: the open half hour
    ``[F, F+30 min]`` (F = ``now`` floored to :00/:30; its end may lie in the future, which AWC
    accepts), ``2 * MAX_AGE_H - 2`` closed half hours before it, and one closed **hour** at the old
    end. Together they cover ``[now - MAX_AGE_H h, now]`` with ``2 * MAX_AGE_H`` requests (12).
    AWC returns the newest reports first, so if that hour hits the 400 cap the reports lost are
    its oldest ones.
    """
    now = now.astimezone(UTC).replace(second=0, microsecond=0)
    floor = now.replace(minute=now.minute - now.minute % WINDOW_MIN)
    half = timedelta(minutes=WINDOW_MIN)
    ends = [floor + half - k * half for k in range(2 * MAX_AGE_H - 1)]
    windows = [(e - half, e) for e in ends]
    oldest_end = windows[-1][0]
    windows.append((oldest_end - 2 * half, oldest_end))
    return windows


def pirep_windows(now: datetime, age: int) -> list[tuple[datetime, datetime]]:
    """The windows covering ``[now - age h, now]``: the shortest newest-first prefix of
    :func:`all_pirep_windows` (M8c), so every age shares the same ``PIREP_KEYS`` cache keys.

    That is ``2 * age + 1`` half hours for ``age < MAX_AGE_H`` (5 for the default 2 h; ``now - age``
    falls inside the oldest one) and all ``2 * MAX_AGE_H`` windows for ``MAX_AGE_H``.
    """
    if not (1 <= age <= MAX_AGE_H):
        raise ValueError(f"age must be 1-{MAX_AGE_H} hours")
    oldest = now.astimezone(UTC).replace(second=0, microsecond=0) - timedelta(hours=age)
    out: list[tuple[datetime, datetime]] = []
    for w in all_pirep_windows(now):
        out.append(w)
        if w[0] <= oldest:
            break
    return out


def _window_params(bbox: tuple[float, float, float, float], start: datetime, end: datetime) -> dict:
    hours = (end - start).total_seconds() / 3600.0
    return {"bbox": bbox_param(bbox), "date": end.strftime("%Y%m%d_%H%M"), "age": f"{hours:g}"}


def _obs_epoch(rec: dict) -> float | None:
    t = rec.get("obsTime")
    if isinstance(t, int | float):
        return float(t)
    if isinstance(t, str) and t:
        try:
            return datetime.fromisoformat(t.replace("Z", "+00:00")).timestamp()
        except ValueError:
            return None
    return None


def _in_bbox(rec: dict, bbox: tuple[float, float, float, float]) -> bool:
    lat, lon = _num(rec.get("lat")), _num(rec.get("lon"))
    if lat is None or lon is None:
        return False
    if lon > 180.0:  # AWC uses [-180, 180]; normalise defensively (bboxes are within it too)
        lon -= 360.0
    return bbox[0] <= lat <= bbox[2] and bbox[1] <= lon <= bbox[3]


def clip_bbox(
    bbox: tuple[float, float, float, float], region: tuple[float, float, float, float] = PIREP_REGION
) -> tuple[tuple[float, float, float, float] | None, bool]:
    """``(bbox ∩ region or None when they do not overlap, clipped)``; ``clipped`` is true when
    ``bbox`` extends outside ``region``."""
    lat0, lon0 = max(bbox[0], region[0]), max(bbox[1], region[1])
    lat1, lon1 = min(bbox[2], region[2]), min(bbox[3], region[3])
    clipped = (lat0, lon0, lat1, lon1) != tuple(bbox)
    if lat0 > lat1 or lon0 > lon1:
        return None, True
    return (lat0, lon0, lat1, lon1), clipped


def pireps(
    bbox: tuple[float, float, float, float] = CONUS_BBOX,
    age: int = DEFAULT_AGE_H,
    now: datetime | None = None,
) -> dict:
    """PIREPs of the last ``age`` hours inside ``bbox``, fetched as cached windows (see
    :func:`pirep_windows`).

    Upstream requests always use ``PIREP_REGION`` (M8c), whatever ``bbox`` is, so the cache key
    is the window only; records are then filtered locally to ``bbox`` (point in box).
    ``metadata.bbox`` is the requested box, ``metadata.upstream_bbox`` the region, and
    ``metadata.clipped`` is true when the request extends outside the region. A bbox that does
    not overlap the region returns an empty collection without any upstream request.

    Records are merged and de-duplicated by ``(obsTime, lat, lon, rawOb)`` (window ends are
    inclusive on both sides, so boundary reports appear twice) and clipped to
    ``[now - age, now]``. A window whose end is more than ``CLOSED_AFTER_S`` old is cached for
    ``CLOSED_TTL_S``, the others for ``TTL_S``. If some windows fail (and have no cached copy),
    the rest is returned with ``metadata.incomplete = true``; if all fail, the first error is raised.
    The windows are fetched concurrently (``PIREP_FETCH_WORKERS``), each through the cached,
    single-flight, rate-guarded :class:`AwcClient`.
    """
    now = (now or utcnow()).astimezone(UTC)
    windows = pirep_windows(now, age)
    start_t = now - timedelta(hours=age)
    awc_client = client  # the module-level client (replaced in tests)
    region = PIREP_REGION
    inside, clipped = clip_bbox(bbox, region)
    if inside is None:  # nothing of the request lies in the region: no upstream request at all
        nothing = {"cached": True, "stale": False, "age_s": 0, "fetched_at": None}
        fc = to_feature_collection("pirep", [], nothing)
        fc["metadata"].update(
            bbox=list(bbox),
            upstream_bbox=list(region),
            clipped=True,
            age_h=age,
            window=[_fmt(start_t), _fmt(now)],
            incomplete=False,
            windows=[],
        )
        return fc

    def fetch(window: tuple[datetime, datetime]) -> tuple[Any, dict] | AwcError:
        w_start, w_end = window
        closed = (now - w_end).total_seconds() > CLOSED_AFTER_S
        try:
            return awc_client.get(
                "pirep", _window_params(region, w_start, w_end), ttl_s=CLOSED_TTL_S if closed else TTL_S
            )
        except AwcError as exc:
            return exc

    with ThreadPoolExecutor(max_workers=min(PIREP_FETCH_WORKERS, len(windows))) as pool:
        results = list(pool.map(fetch, windows))  # same order as ``windows`` (newest first)

    merged: dict[tuple, dict] = {}
    upstream_count = 0
    win_meta: list[dict] = []
    infos: list[dict] = []
    errors: list[AwcError] = []
    for (w_start, w_end), result in zip(windows, results, strict=True):
        closed = (now - w_end).total_seconds() > CLOSED_AFTER_S
        if isinstance(result, AwcError):
            exc = result
            log.warning("AWC pirep window %s..%s failed: %s", _fmt(w_start), _fmt(w_end), exc)
            errors.append(exc)
            win_meta.append({"window": [_fmt(w_start), _fmt(w_end)], "error": str(exc)})
            continue
        data, info = result
        infos.append(info)
        upstream_count += len(data)
        win_meta.append(
            {
                "window": [_fmt(w_start), _fmt(w_end)],
                "upstream_count": len(data),
                "truncated": len(data) >= MAX_RESULTS,
                "closed": closed,
                "cached": info["cached"],
            }
        )
        for rec in data:
            if not isinstance(rec, dict):
                continue
            t = _obs_epoch(rec)
            if t is not None and not (start_t.timestamp() <= t <= now.timestamp()):
                continue
            if not _in_bbox(rec, inside):
                continue
            key = (rec.get("obsTime"), rec.get("lat"), rec.get("lon"), rec.get("rawOb"))
            merged.setdefault(key, rec)
    if not infos:
        raise errors[0]
    records = sorted(merged.values(), key=lambda r: _obs_epoch(r) or 0.0, reverse=True)
    info = {
        "cached": all(i["cached"] for i in infos),
        "stale": any(i["stale"] for i in infos),
        "age_s": max(i["age_s"] for i in infos),
        "fetched_at": min(i["fetched_at"] for i in infos),
    }
    fc = to_feature_collection("pirep", records, info)
    fc["metadata"].update(
        bbox=list(bbox),
        upstream_bbox=list(region),
        clipped=clipped,
        age_h=age,
        window=[_fmt(start_t), _fmt(now)],
        upstream_count=upstream_count,
        truncated=any(w.get("truncated") for w in win_meta),
        incomplete=bool(errors),
        windows=win_meta,
    )
    return fc


def advisories(kind: str) -> dict:
    endpoint = ADVISORY_TYPES.get(kind)
    if endpoint is None:
        raise ValueError(f"type must be one of {sorted(ADVISORY_TYPES)}")
    data, info = client.get(endpoint, {})
    fc = to_feature_collection(endpoint, data, info)
    fc["metadata"]["type"] = kind
    return fc
