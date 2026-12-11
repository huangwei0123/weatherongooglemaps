"""Concurrency and upstream-traffic limits for one server process (M8a).

- :class:`KeyedLocks`: single-flight per key. Concurrent loads of the same field collapse to
  one, loads of different fields run in parallel. Per-key locks are created and removed under a
  short global mutex that is never held during I/O.
- :class:`UpstreamBudget`: a sliding-window request budget per upstream host family
  (NOMADS, AWS). Every outgoing HTTP request of ``wogm.gfs`` / ``wogm.dafs`` is charged through
  the httpx event hook :func:`charge_request`; an exhausted budget raises :class:`UpstreamBusy`,
  which the app answers with **503** and ``Retry-After``.
- :class:`DownloadSlots`: a bounded semaphore capping concurrent field loads.

Limits come from :mod:`wogm.config`; :func:`reset` rebuilds the shared instances (tests).
Multi-process coordination is out of scope (one uvicorn worker).
"""

from __future__ import annotations

import math
import threading
import time
from collections import deque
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
    """At most ``per_min`` requests in any sliding ``window_s`` seconds (default 60)."""

    def __init__(
        self,
        name: str,
        per_min: int,
        clock: Callable[[], float] = time.monotonic,
        window_s: float = 60.0,
    ) -> None:
        if per_min < 1:
            raise ValueError("per_min must be >= 1")
        self.name = name
        self.per_min = per_min
        self.clock = clock
        self.window_s = window_s
        self._recent: deque[float] = deque()
        self._lock = threading.Lock()

    def _prune(self, now: float) -> None:
        while self._recent and now - self._recent[0] >= self.window_s:
            self._recent.popleft()

    def acquire(self, n: int = 1) -> None:
        """Charge ``n`` requests or raise :class:`UpstreamBusy` (nothing is charged then)."""
        with self._lock:
            now = self.clock()
            self._prune(now)
            if len(self._recent) + n > self.per_min:
                wait = self.window_s - (now - self._recent[0]) if self._recent else self.window_s
                raise UpstreamBusy(
                    f"{self.name} request budget ({self.per_min}/min) exhausted", math.ceil(wait)
                )
            self._recent.extend([now] * n)

    def used(self) -> int:
        with self._lock:
            self._prune(self.clock())
            return len(self._recent)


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


# ---------------------------------------------------------------- shared instances

NOMADS: UpstreamBudget
AWS: UpstreamBudget
DOWNLOADS: DownloadSlots


def reset(settings: config.Settings | None = None) -> None:
    """(Re)build the process-wide budgets and download slots from ``settings``."""
    global NOMADS, AWS, DOWNLOADS
    s = settings or config.settings
    NOMADS = UpstreamBudget("NOMADS", s.nomads_per_min)
    AWS = UpstreamBudget("AWS", s.aws_per_min)
    DOWNLOADS = DownloadSlots(s.max_concurrent_downloads)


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
        budget.acquire()


EVENT_HOOKS: dict[str, list[Callable]] = {"request": [charge_request]}
