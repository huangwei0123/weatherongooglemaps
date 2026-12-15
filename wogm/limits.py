"""Concurrency and upstream-traffic limits for one server process (M8a).

- :class:`KeyedLocks`: single-flight per key. Concurrent loads of the same field collapse to
  one, loads of different fields run in parallel. Per-key locks are created and removed under a
  short global mutex that is never held during I/O.
- :class:`UpstreamBudget`: a sliding-window request budget per upstream host family
  (NOMADS, AWS). Every outgoing HTTP request of ``wogm.gfs`` / ``wogm.dafs`` is charged through
  the httpx event hook :func:`charge_request`; an exhausted budget raises :class:`UpstreamBusy`,
  which the app answers with **503** and ``Retry-After``. A ``reserve`` (M8c) keeps the last
  requests of the minute for latest-run discovery: field loads stop at ``per_min - reserve``,
  requests made inside :func:`discovery` may use the whole budget.
- :class:`DownloadSlots`: a bounded semaphore capping concurrent field loads.
- :class:`ClientLimiter` (M8b): per-client token buckets (tiles, cold tiles, AWC endpoints);
  over the limit raises :class:`ClientLimited`, which the app answers with **429** and
  ``Retry-After`` (distinct from the 503 for a busy upstream). :func:`client_ip` picks the
  client address, trusting ``X-Forwarded-For`` only when ``WOGM_TRUST_PROXY`` is set.

Limits come from :mod:`wogm.config`; :func:`reset` rebuilds the shared instances (tests).
Multi-process coordination is out of scope (one uvicorn worker).
"""

from __future__ import annotations

import contextvars
import ipaddress
import math
import threading
import time
from collections import OrderedDict, deque
from collections.abc import Callable, Hashable, Iterator
from contextlib import contextmanager

import httpx

from wogm import config


class UpstreamBusy(Exception):
    """An upstream budget or the download slots are exhausted; retry after ``retry_after`` s."""

    def __init__(self, message: str, retry_after: int) -> None:
        super().__init__(message)
        self.retry_after = max(1, int(retry_after))


class KeyedLocks:
    """One lock per key, alive only while some thread holds or waits for it."""

    def __init__(self) -> None:
        self._mutex = threading.Lock()
        self._locks: dict[Hashable, list] = {}  # key -> [lock, number of holders + waiters]

    @contextmanager
    def hold(self, key: Hashable) -> Iterator[None]:
        with self._mutex:
            entry = self._locks.get(key)
            if entry is None:
                entry = self._locks[key] = [threading.Lock(), 0]
            entry[1] += 1
        try:
            with entry[0]:
                yield
        finally:
            with self._mutex:
                entry[1] -= 1
                if entry[1] == 0:
                    del self._locks[key]

    def waiters(self, key: Hashable) -> int:
        """Threads holding or waiting for ``key`` (diagnostics/tests)."""
        with self._mutex:
            entry = self._locks.get(key)
            return 0 if entry is None else entry[1]

    def __len__(self) -> int:
        with self._mutex:
            return len(self._locks)


class UpstreamBudget:
    """At most ``per_min`` requests in any sliding ``window_s`` seconds (default 60).

    ``reserve`` (M8c) requests of the minute are kept for discovery: a plain :meth:`acquire`
    fails once ``per_min - reserve`` are used, ``acquire(reserved=True)`` may use all ``per_min``.
    """

    def __init__(
        self,
        name: str,
        per_min: int,
        clock: Callable[[], float] = time.monotonic,
        window_s: float = 60.0,
        reserve: int = 0,
    ) -> None:
        if per_min < 1:
            raise ValueError("per_min must be >= 1")
        if not 0 <= reserve < per_min:
            raise ValueError(f"reserve must be in 0..{per_min - 1}, got {reserve}")
        self.name = name
        self.per_min = per_min
        self.reserve = reserve
        self.clock = clock
        self.window_s = window_s
        self._recent: deque[float] = deque()
        self._lock = threading.Lock()

    def _prune(self, now: float) -> None:
        while self._recent and now - self._recent[0] >= self.window_s:
            self._recent.popleft()

    def acquire(self, n: int = 1, reserved: bool = False) -> None:
        """Charge ``n`` requests or raise :class:`UpstreamBusy` (nothing is charged then).

        ``reserved`` requests (discovery) may use the reserve; others stop at ``per_min - reserve``.
        """
        limit = self.per_min if reserved else self.per_min - self.reserve
        with self._lock:
            now = self.clock()
            self._prune(now)
            used = len(self._recent)
            if used + n > limit:
                # the (used + n - limit)-th oldest hit has to leave the window first
                k = min(used - 1, max(0, used + n - limit - 1))
                wait = self.window_s - (now - self._recent[k]) if self._recent else self.window_s
                what = f"{self.name} request budget ({self.per_min}/min"
                what += f", {self.reserve} reserved for discovery)" if self.reserve and not reserved else ")"
                raise UpstreamBusy(f"{what} exhausted", math.ceil(wait))
            self._recent.extend([now] * n)

    take = acquire  # alias used in the plan (M8c)

    def used(self) -> int:
        with self._lock:
            self._prune(self.clock())
            return len(self._recent)


# Set inside :func:`discovery`; read by :func:`charge_request` (thread- and task-local).
_RESERVED: contextvars.ContextVar[bool] = contextvars.ContextVar("wogm_reserved_budget", default=False)


@contextmanager
def discovery() -> Iterator[None]:
    """Upstream requests made in this block (latest-run discovery) may use the budgets' reserve."""
    token = _RESERVED.set(True)
    try:
        yield
    finally:
        _RESERVED.reset(token)


class DownloadSlots:
    """Caps concurrent field loads; waits up to ``timeout`` s for a slot, then UpstreamBusy."""

    def __init__(self, n: int) -> None:
        if n < 1:
            raise ValueError("need at least one download slot")
        self.n = n
        self._sem = threading.BoundedSemaphore(n)
        self._active = 0
        self._lock = threading.Lock()
        self.peak = 0  # highest number of concurrent holders seen (diagnostics/tests)

    @contextmanager
    def slot(self, timeout: float | None = None) -> Iterator[None]:
        wait = config.settings.download_wait_s if timeout is None else timeout
        if not self._sem.acquire(timeout=wait):
            raise UpstreamBusy(f"all {self.n} download slots are busy", retry_after=5)
        with self._lock:
            self._active += 1
            self.peak = max(self.peak, self._active)
        try:
            yield
        finally:
            with self._lock:
                self._active -= 1
            self._sem.release()

    @property
    def active(self) -> int:
        with self._lock:
            return self._active


# ---------------------------------------------------------------- per-client limits (M8b)


class ClientLimited(Exception):
    """A client exceeded one of its rate limits; the app answers **429** with ``Retry-After``."""

    def __init__(self, bucket: str, retry_after: int) -> None:
        super().__init__(f"too many {bucket} requests from this client")
        self.bucket = bucket
        self.retry_after = max(1, int(retry_after))


class ClientLimiter:
    """Token buckets keyed by client address: ``burst`` tokens, refilled at ``per_min`` per minute.

    At most ``max_clients`` buckets are kept (least recently used dropped first; a dropped client
    starts again with a full bucket). All state changes happen under one short lock; the clock is
    injectable so tests are deterministic.
    """

    def __init__(
        self,
        name: str,
        per_min: int,
        burst: int | None = None,
        max_clients: int = 10_000,
        clock: Callable[[], float] = time.monotonic,
    ) -> None:
        if per_min < 1 or (burst is not None and burst < 1) or max_clients < 1:
            raise ValueError("per_min, burst and max_clients must be >= 1")
        self.name = name
        self.rate = per_min / 60.0  # tokens per second
        self.burst = float(per_min if burst is None else burst)
        self.max_clients = max_clients
        self.clock = clock
        self._buckets: OrderedDict[str, tuple[float, float]] = OrderedDict()  # client -> (tokens, time)
        self._lock = threading.Lock()

    def _tokens(self, client: str, now: float) -> float:
        tokens, then = self._buckets.get(client, (self.burst, now))
        return min(self.burst, tokens + max(0.0, now - then) * self.rate)

    def take(self, client: str, n: int = 1) -> None:
        """Charge ``n`` tokens to ``client`` or raise :class:`ClientLimited` (nothing charged then)."""
        with self._lock:
            now = self.clock()
            tokens = self._tokens(client, now)
            if tokens < n:
                self._buckets[client] = (tokens, now)
                self._buckets.move_to_end(client)
                raise ClientLimited(self.name, math.ceil((n - tokens) / self.rate))
            self._buckets[client] = (tokens - n, now)
            self._buckets.move_to_end(client)
            while len(self._buckets) > self.max_clients:
                self._buckets.popitem(last=False)

    def available(self, client: str) -> float:
        """Tokens ``client`` has right now (diagnostics/tests)."""
        with self._lock:
            return self._tokens(client, self.clock())

    def __len__(self) -> int:
        with self._lock:
            return len(self._buckets)


class ClientLimits:
    """The three per-client buckets: all tiles, cold tiles (field loads) and the AWC endpoints."""

    def __init__(self, s: config.Settings, clock: Callable[[], float] = time.monotonic) -> None:
        n = s.max_tracked_clients
        self.tiles = ClientLimiter("tile", s.tile_rate_per_min, s.tile_burst, n, clock)
        self.cold = ClientLimiter("cold-tile", s.cold_tile_per_min, None, n, clock)
        self.api = ClientLimiter("AWC API", s.api_rate_per_min, None, n, clock)


def client_ip(peer: str | None, forwarded_for: str | None, trust_proxy: int | None = None) -> str:
    """The address a client is rate-limited by.

    ``peer`` is the TCP peer (``request.client.host``). ``X-Forwarded-For`` is ignored unless
    ``trust_proxy`` (default ``WOGM_TRUST_PROXY``) is N >= 1: then the N-th entry from the right is
    used, i.e. the address the outermost of N trusted proxies saw. Entries further left are
    written by the client and could be spoofed. A header with fewer than N entries, or an entry
    that is not an IP address, falls back to the peer.
    """
    hops = config.settings.trust_proxy if trust_proxy is None else trust_proxy
    fallback = peer or "unknown"
    if hops < 1 or not forwarded_for:
        return fallback
    entries = [e.strip() for e in forwarded_for.split(",") if e.strip()]
    if len(entries) < hops:
        return fallback
    candidate = entries[-hops]
    try:
        return str(ipaddress.ip_address(candidate))
    except ValueError:
        return fallback


# ---------------------------------------------------------------- shared instances

NOMADS: UpstreamBudget
AWS: UpstreamBudget
DOWNLOADS: DownloadSlots
CLIENTS: ClientLimits


def reset(settings: config.Settings | None = None, clock: Callable[[], float] | None = None) -> None:
    """(Re)build the process-wide budgets, download slots and per-client buckets from ``settings``.

    ``clock`` (tests) drives the per-client buckets; the default is ``time.monotonic``.
    """
    global NOMADS, AWS, DOWNLOADS, CLIENTS
    s = settings or config.settings
    NOMADS = UpstreamBudget("NOMADS", s.nomads_per_min, reserve=s.effective_nomads_reserve)
    AWS = UpstreamBudget("AWS", s.aws_per_min)
    DOWNLOADS = DownloadSlots(s.max_concurrent_downloads)
    CLIENTS = ClientLimits(s, clock or time.monotonic)


reset()


def budget_for_host(host: str) -> UpstreamBudget | None:
    """The budget an upstream host counts against (None = not budgeted here)."""
    host = host.lower()
    if host == "ncep.noaa.gov" or host.endswith(".ncep.noaa.gov"):  # nomads, ftp: one NCEP policy
        return NOMADS
    if host == "amazonaws.com" or host.endswith(".amazonaws.com"):
        return AWS
    return None


def charge_request(request: httpx.Request) -> None:
    """httpx ``event_hooks["request"]`` hook: charge each outgoing request to its host's budget."""
    budget = budget_for_host(request.url.host)
    if budget is not None:
        budget.acquire(reserved=_RESERVED.get())


EVENT_HOOKS: dict[str, list[Callable]] = {"request": [charge_request]}
