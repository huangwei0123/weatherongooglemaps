# Re-activation plan (round 4, 2026-12-11)

## Summary
- Round 3 is complete: M5b, M5c, M8a, M8b and M6 are DONE on `reactivate/M6` @ `d2dcd9b` (pushed, CI green run 48897927833; 315 passed + 3 skipped, Node 16/16). The round-3 evaluation says the project is worth continuing. Its pitch should lead with **open IFI icing + GTG turbulence tiles with TileJSON**, because turbol now tiles GTG/GTG-N, but without a licence or an embedding API.
- The evaluation found one hosting FAIL: one client can drain the shared AWC guard, and the 503 carries no `Retry-After`. It also confirmed three gaps: the uvicorn proxy headers act as a second client-address rule, a stale GFS manifest pins "latest", and one client's cold allowance can use the whole NOMADS budget.
- Order for round 4: **M8c → M8d → M8e** (three small hosting fixes that make a bare-host public demo safe and OSM-policy compliant) **→ M7a → M7b** (open DAFS GTG + IFI vs PIREP verification, without GTG-N) **→ M8f** (ingest loop, which also keeps the verification history) **→ M8g** (container) **→ M4b** (GTG-N, parity) **→ M4 → M7x**.
- This differs from the evaluator's "M8c → M7 → M4b → M8" in three ways. M8c is split into three parts (budget fairness, client address/"latest", front-end headers + basemap). The configurable basemap moves forward, because the public demo cannot launch on OSM without it. Ingest moves ahead of M4b, because DAFS keeps only about 2 days and the verification history is lost unless something runs every day.
- Seven decisions are open below. Each has a default that applies if you say nothing. All earlier answers stay in force.

## Inventory

Re-checked 2026-12-11 against `reactivate/M6` @ `d2dcd9b`, plus the uncommitted M6 docs in the working tree.

| Component | Tech | Deps | Runs today? | Action |
|---|---|---|---|---|
| `wogm/` (app, awc, cache, config, dafs, gfs, grids, layers, limits, render, sources; about 3,900 lines) | Python 3.12, uv, FastAPI / Starlette, uvicorn 0.56, xarray/cfgrib, eccodes 2.50 (+ `eccodeslib` off Windows), pyproj, numpy, matplotlib, Pillow, httpx | AWS `noaa-gfs-bdp-pds`, NOMADS (GFS fallback, DAFS), AWC Data API | **Yes.** A fresh clone, ruff, 315 + 3 skipped tests and CI on Ubuntu + Windows all pass (evaluator rows 1–5) | Fix (M8c/M8d), extend (M7a/b, M8f, M4b, M4) |
| `web/` (index.html, main.js, overlays.js, util.js, style.css, img/) | ES modules; Leaflet 1.9.4 (unpkg + SRI) + OSM by default; Google `importLibrary` optional | OSM tiles (dev only), Google Maps JS (optional key) | **Yes (Leaflet).** Google mode UNVERIFIED (no key) | Configurable basemap + headers (M8e) |
| `web/examples/` (maplibre, openlayers, leaflet, common.js) | MapLibre 6.22.0 (module + blob: worker, fetch-integrity), ol 10.11.0, Leaflet 1.9.4 | unpkg CDN | **Yes**, cross-origin in headless Chrome. `?layer=t2m` without `&fhr=` → 404 and a wrong "CORS off?" hint (row 10) | Fix (M8d) |
| `tests/` (11 pytest files, `tests/web/*.test.mjs` with 3 files) | pytest (offline, conftest blocks network), Node test runner | none | Yes | Extend per milestone |
| `.github/workflows/ci.yml` | uv + ruff + pytest + Node 24, Ubuntu + Windows | GitHub Actions | Green at `d2dcd9b` | Keep. Add `docker build` only in M8g, if the user wants it |
| `docs/` (ARCHITECTURE, DATA_SOURCES, DEVELOPMENT, LEGACY, EMBEDDING), `README.md`, `CHANGELOG.md` | Markdown | – | Current through M6 (uncommitted) | Documenter: positioning + related projects (M8c phase 3) |
| `legacy/` | Python 2, NCL, Fortran, C, G-WAN, jQuery 1.x | dead hosts, NCL, gfortran | No | Keep archived. `gtg.f90` only matters for M7x |
| `googlemap.key` (local, git-ignored) | text | key deleted 2026-12-09 | n/a | The user may delete the file (non-blocking) |
| Local toolchain | uv 0.13.13, Node 26, Chrome (headless/CDP), Docker 29, Git Bash + PowerShell | – | n/a | Docker is needed only for M8g |

## Dependency health

† = re-checked by the planner on 2026-12-11. Other rows come from the round-3 evaluator's checks (2026-12-11/12) or earlier rounds, as marked.

| Dependency | Status | Replacement / use | Source URL |
|---|---|---|---|
| NOMADS DAFS GTG v4 / IFI v2 | Alive, idx byte ranges, about 2 days of retention (eval r3) | In use. M7a source | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ |
| NOMADS GTG-N | Alive. **Official since 2026-06-29 (SCN 26-46). It assimilates PIREPs**, in-situ EDR, NTDA, lightning and METARs. 51 levels from 100 ft to 50,000 ft, about 31 MB, jpeg2000 + bitmap, no idx (eval r3; planner probe r3) | M4b layer. **Not scored against PIREPs** (circular) | https://www.weather.gov/media/notification/pdf_2026/scn26-46_gtgn_implementation.pdf , https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/ |
| NOMADS access policy | 120 hits/min per IP (2021 notice; whether that is still current is unverified) | Process budget of 60/min. M8c adds a discovery reserve. M7a/M8f get their own shares | https://www.weather.gov/media/notification/pdf2/scn21-32nomad_changes.pdf |
| AWC Data API (`pirep`, `airsigmet`, `isigmet`, `gairmet`) | Alive. 100 req/min, 400 results max, no CORS. `pirep?date=` reaches ≥ 9 days back (planner r3) | In use. M8c fixes the upstream windows. M7a collects historic PIREPs | https://aviationweather.gov/data/api/ |
| uvicorn 0.56 `ProxyHeadersMiddleware` | On by default (`--proxy-headers`, `forwarded_allow_ips` default `127.0.0.1,::1`). It rewrites the client from XFF for loopback peers (tested, eval row 16) | M8d: a launcher that passes `proxy_headers=False`, so `WOGM_TRUST_PROXY` is the only rule | https://www.uvicorn.org/settings/ |
| † Google Maps JS CSP guidance | Recommends a **nonce-based strict CSP** (`'strict-dynamic'`, `worker-src blob:`, googleapis/gstatic in img/connect). The allowlist approach needs `'unsafe-inline'` and is discouraged | M8e: enforce a full CSP only in Leaflet mode. Google mode gets `frame-ancestors` plus Report-Only (index.html is static, so it has no nonce) | https://developers.google.com/maps/documentation/javascript/content-security-policy |
| MapLibre GL JS 6.22.0 | Alive. The module worker runs from a `blob:` URL in our example | Its CSP needs `worker-src blob:` (and `script-src blob:`) | https://maplibre.org/maplibre-gl-js/docs/ |
| OpenLayers 10.11.0, Leaflet 1.9.4 | Alive (eval r3) | Examples / front-end | https://openlayers.org/ , https://www.npmjs.com/package/leaflet |
| TileJSON 3.0.0 | Alive. Our output is valid by manual check, with no schema test (row 25) | M8d adds a schema test | https://github.com/mapbox/tilejson-spec/tree/master/3.0.0 |
| OSM standard tiles | Alive. The policy forbids heavy use | M8e: configurable basemap | https://operations.osmfoundation.org/policies/tiles/ |
| AWS `noaa-gfs-bdp-pds`, NOMADS GFS | Alive (in use) | – | https://registry.opendata.aws/noaa-gfs-bdp-pds/ |
| Jetcalm (`JuicyPasta/jetcalm-data`, MIT) | Alive. Global turbulence + automated PIREP verification | M7a benchmark; related-projects section | https://github.com/JuicyPasta/jetcalm-data |
| `gm2211/turbol` (no licence) | Alive. GTG-N + GTG v4 PNG tiles in an app; PIREP calibration work under way (eval r3) | Related-projects section. Do not copy code (no licence) | https://github.com/gm2211/turbol |
| AWC GFA (incl. GTGN nowcast display) | Alive. Display only, no tiles | Related-projects section | https://aviationweather.gov/gfa/ |
| Legacy stack (NCL, G-WAN, C shm, jQuery 1.11, Knockout, Bootstrap 3, ADDS, universalweather/wdtinc) | Gone or unreachable (rounds 1–2) | Replaced | `docs/LEGACY.md` |

## Target architecture

Unchanged and proven through M6: Python 3.12 renders XYZ PNG tiles on demand from byte-range GRIB records. FastAPI serves tiles, TileJSON, JSON and GeoJSON. A plain ES-module front-end uses Leaflet + OSM by default, Google Maps optionally, and has embedding examples. **One process**, in-process budgets. Round-4 additions:

```
wogm/
  __main__.py  NEW (M8d): `python -m wogm serve` -> uvicorn.run(proxy_headers=False, ...); one client-address rule
  awc.py       M8c: PIREPs always fetched upstream for a fixed region + fixed windows, filtered locally
  limits.py    M8c: UpstreamBudget reserve (discovery headroom); AWC guard exposes retry_after
  app.py       M8c: Retry-After on every 503; no public caching of incomplete/stale AWC responses
               M8d: discovery-first "latest"; X-Forwarded-Proto via WOGM_TRUST_PROXY only
               M8e: CSP / frame-ancestors on HTML; /config.js carries BASEMAP_*
               M7b: /api/verify, /api/verify/{date} (opt-in)
  verify.py    NEW (M7a): PIREP collection, DAFS GTG/IFI matching, contingency scores, CLI
  ingest.py    NEW (M8f): prefetch loop (in-process thread or CLI), prune, daily verify
  gtgn.py      NEW (M4b): GTG-N header-walk index + record fetch
web/verify.html + verify.js  NEW (M7b; external script so the CSP stays strict)
Dockerfile, compose.yaml (+ Caddy example), .env.example   NEW (M8g)
```

Rationale:
- **Shared upstream cost must not depend on client input.** If every client maps onto the same small set of upstream keys (12 PIREP windows + 3 advisory types ≤ the 20/min guard), one client can no longer starve others. Caching then makes per-client limits a fairness tool rather than the last line of defence.
- **One rule for the client address.** wogm already parses `X-Forwarded-For` per `WOGM_TRUST_PROXY`. Turning uvicorn's parsing off in a launcher removes the second rule instead of documenting it. The app then also reads `X-Forwarded-Proto` under the same trust setting, so TileJSON still gets `https` behind a proxy.
- **Verification before parity layers.** Open DAFS GTG + IFI scores are the one thing nobody publishes. GTG-N is catch-up, and it cannot be scored honestly against PIREPs.
- **No new runtime dependencies** in M8c–M8f. M8g adds only build files.

Alternatives (options, not decisions): MapLibre as the default viewer; a nonce-templated `index.html` for a strict CSP in Google mode; TiTiler/COG or a multi-worker deployment with a shared (Redis) limiter if traffic grows; AWC bulk `aircraftreports.cache.csv.gz` instead of windowed PIREP calls.

## Decisions needed from the user (answered 2026-12-11: all defaults approved, see "Answers already given")

Defaults apply if you say nothing.

1. **`/api/pireps` region (M8c).** Upstream PIREPs are fetched only for one fixed region. The client's `bbox` becomes a local filter, clipped to that region; a bbox outside it returns an empty collection with `metadata.clipped: true`. **Default: region = CONUS (20,-130,55,-60)**, which matches the DAFS layers and the 400-per-window cap. Alternative: add a second "world" region as a separate key set. That doubles the worst-case upstream cost and risks the 400 cap in busy half-hours.
2. **Client-address rule (M8d).** **Default: ship `python -m wogm serve`**, which always starts uvicorn with `proxy_headers=False`, and make it the documented way to run. Bare `uvicorn wogm.app:app` stays documented with `--no-proxy-headers`. The app also logs a one-time WARNING when a request looks rewritten (`WOGM_TRUST_PROXY=0`, an XFF header is present, and the peer equals an XFF entry). Alternative: a warning only, with no launcher.
3. **CSP strictness (M8e).** **Default:** on every HTML response, enforce `frame-ancestors` (from `WOGM_FRAME_ANCESTORS`, default `'self'`), `object-src 'none'` and `base-uri 'self'`, plus `X-Frame-Options: SAMEORIGIN`. Enforce a full allowlist CSP for `/` in Leaflet mode (scripts and styles only from `'self'` + `https://unpkg.com`; images from `'self'`, `data:`, `blob:` and the basemap host). Send `Content-Security-Policy-Report-Only` for Google mode (Google recommends nonces, and `index.html` is static) and for `/examples/*` (inline module scripts, MapLibre `blob:` worker). `WOGM_CSP=off|report|enforce` overrides it. Alternative: enforce everywhere and move the example scripts into external files plus `blob:`. That is stricter, but the examples get harder to copy and paste.
4. **Publish M7 scores publicly? (M7b).** **Default: computed and stored locally. `/api/verify` and `/verify.html` return 404 unless `WOGM_VERIFY_PUBLIC=1`.** Turn it on after you have reviewed about a week of numbers and the method text. Alternative: public from day one, with the caveats.
5. **Basemap for a public demo (M8e).** It becomes configurable (`BASEMAP_URL`, `BASEMAP_ATTRIBUTION`, `BASEMAP_MAX_ZOOM`). **Default: OSM stays the local/dev default, and the docs name compliant options** (a self-hosted tile server or PMTiles, or a commercial provider with your own key). The server logs a WARNING at startup when it binds to a non-loopback host while the basemap is still OSM. You choose the provider for your demo; no key is ever committed.
6. **Hosting target (M8g).** **Default: a generic container image + `compose.yaml` with a Caddy reverse-proxy example**, for a small VPS (2 vCPU, 2 GB RAM, ≥ 10 GB persistent disk for the 5 GB of caches), with `WOGM_TRUST_PROXY=1`, `WOGM_PUBLIC_URL` and `WOGM_DOCS=0`. Free PaaS tiers with ephemeral disks or several instances are a poor fit (one process, disk cache). Tell us if you have a platform in mind; it changes only M8g.
7. **Order and splits.** **Default: as planned** (M8c → M8d → M8e → M7a → M7b → M8f → M8g → M4b → M4 → M7x). Also: lower the default per-client cold allowance from 30 to **10 loads/min** and reserve **10 of the 60 NOMADS hits/min** for discovery (M8c). This is a change to the round-3 "planner defaults" for limits (decision 5 of round 3).

Non-blocking: delete the local `googlemap.key`. Optionally put a referrer-restricted Maps key in `web/config.local.js` so Google mode (and its CSP report) can be verified. Without one it stays UNVERIFIED.

### Answers already given (kept in force)
- 2026-12-09: the old key is deleted, no history rewrite; all code is the user's own; Leaflet + OSM by default, Google optional; GFS global, f000–f048 3-hourly, max zoom 7; legacy code goes in `legacy/`.
- 2026-12-10: MIT licence; M4a before M4; round-2 plan approved; stacked branches `reactivate/M<n>`; no Maps key.
- 2026-12-10 (round 3): push to GitHub for CI (done); **public hosting: yes** (platform not yet named); **keep the global GFS diagnostic as optional M7x** (after M4, labelled as a comparison product); **CORS off by default** (`WOGM_CORS_ORIGINS`); M8a/M8b limits = planner defaults; order and splits as planned.
- 2026-12-11: tile limits `WOGM_TILE_BURST=600`, `WOGM_TILE_RATE_PER_MIN=1200`.
- 2026-12-11 (round 4): **round-4 plan approved with all seven defaults above**: (1) fixed CONUS upstream PIREP windows, bbox filtered and clipped locally; (2) `python -m wogm serve` with `proxy_headers=False` + one-time rewrite warning; (3) CSP: base protections enforced on all HTML, full CSP on `/` in Leaflet mode, Report-Only for Google mode and `/examples/*`, `WOGM_CSP` override; (4) M7 scores local, public only with `WOGM_VERIFY_PUBLIC=1`; (5) configurable basemap, OSM local default + startup warning off loopback; (6) generic container + compose + Caddy example for a small VPS; (7) order M8c → M8d → M8e → M7a → M7b → M8f → M8g → M4b → M4 → M7x, cold allowance 30 → 10/min, 10 of 60 NOMADS/min reserved for discovery.

## Milestones

Conventions (unchanged): Python 3.12 via `uv`; downloads only under the git-ignored `data/` (scratch work in the OS temp dir or a copy of `data/`); no commits, merges or pushes unless the user asks; one stacked branch per milestone (`reactivate/M8c` on `reactivate/M6`, and so on). The WORKLOG records each acceptance result as PASS / FAIL / UNVERIFIED. Tests stay offline.
**Windows shell notes:** the criteria are written for Git Bash. In PowerShell, use `curl.exe` and `-o NUL`. From M8d on, start the server with `uv run python -m wogm serve --port 8000` (use 8001 if 8000 is busy, and say so). Browser checks use headless Chrome with a fresh `--user-data-dir` in the scratchpad, and CDP scripts stay outside the repo. Stop only the processes you started, by PID.
**Every milestone** also requires `uv run ruff check .`, `uv run ruff format --check .` and `uv run pytest -q` (incl. Node tests) to pass, with no drop in the test count.
**Sizes:** S ≈ ≤ 300 changed lines / half a day; M ≈ 300–800 lines / 1 day; L = split before starting.

### Done
| Milestone | Status | Commit |
|---|---|---|
| M1 / M1a — GFS t2m tiles; Leaflet + OSM free mode | DONE (Google visual UNVERIFIED) | `ce4c8e1` |
| M2 — Archive legacy, hygiene, MIT, neutral wording | DONE | `2aa685e` |
| M2b — ruff, CI, httpx2, 404 for missing runs | DONE | `f3d8934` |
| M3 — fhr slider, legend, layer metadata | DONE | `43d3af9` |
| M4a — DAFS GTG v4 + IFI v2 tiles (CONUS) | DONE | `0cbf84e` |
| M5 — AWC PIREP / SIGMET / G-AIRMET overlays | DONE | `df83194` |
| M5b — Overlay and slider UX fixes | DONE | `be3a936` |
| M5c — PIREP half-hour windows, GTG east-edge mask | DONE ("> 400" UNVERIFIED in quiet hours) | `157e9a1` |
| M8a — Single-flight downloads, bounded upstream traffic | DONE | `0764e34` |
| M8b — Disk-cache cap, per-client limits, gzip, basic headers | DONE (tile limits by user decision) | `2813222` |
| M6 — Embeddable tile API (TileJSON 3.0.0, opt-in CORS, examples) | DONE (CI run 48897927833; M6 docs uncommitted) | `d2dcd9b` |

Details are in `harness/WORKLOG.md`. Retired numbers: M6-old (merged into M5) and **M8** (split into M8e basemap, M8f ingest, M8g container).

**Order rationale.** (1) M8c–M8e are small and close the evaluator's FAIL and the confirmed gaps; after them a bare-host public demo is fair to all clients and OSM-compliant. (2) M7a/M7b deliver the differentiator (open DAFS GTG + IFI scores) and do not depend on the hosting decision. (3) M8f follows immediately: DAFS keeps about 2 days, so verification must run every day to build a history, and prefetching removes most cold loads. (4) M8g waits for decision 6. (5) M4b is parity only (AWC GFA and turbol already show GTG-N), and its 15-min index walks add steady NOMADS load, which is best added once M8c's budget shares and M8f's scheduler exist. (6) M4 and M7x add context that is widely available elsewhere.

### M8c — Fair sharing of upstream budgets (size S/M)
- Status: **DONE (generator, 2026-12-12)**: code + tests; all live criteria PASS (WORKLOG M8c). Documenter task below still open.
- Goal: no client input can make the server spend more than a fixed, small amount of shared AWC or NOMADS budget. Every 503 says when to retry, and incomplete answers are never cached publicly.
- Tasks:
  - [x] `wogm/awc.py`: add `PIREP_REGION = CONUS_BBOX` (decision 1). `pireps(bbox, age)` always fetches the windows for `PIREP_REGION` (the cache key is the window only). Records are filtered locally to the requested bbox (point-in-bbox, lon in [-180, 180]). `metadata.bbox` = requested, `metadata.upstream_bbox` = region, `metadata.clipped` = true when the request extends outside the region. Add a module-level check, plus a test, that `2 * MAX_AGE_H + len(ADVISORY_TYPES) <= MAX_UPSTREAM_PER_MIN` (12 + 3 ≤ 20), so a cold start of every key fits in the guard.
  - [x] `wogm/awc.py`: `AwcRateLimited` carries `retry_after` (seconds until the oldest guard timestamp leaves the sliding minute, min 1).
  - [x] `wogm/app.py`: `_awc_call` maps `AwcRateLimited` → 503 with `Retry-After` (the line ~403 path). The "cannot determine latest run" 503 (line ~274) sends `Retry-After: 60`. Add an exception handler that adds `Retry-After: 30` to any 503 still lacking one, so this cannot regress.
  - [x] `wogm/app.py`: in `/api/pireps` and `/api/advisories`, use `Cache-Control: no-store` when `metadata.incomplete` is true and `public, max-age=60` when `metadata.stale` is true. Otherwise keep the current `public, max-age=300`.
  - [x] `wogm/limits.py`, `wogm/config.py`: `UpstreamBudget(per_min, reserve=0)`. Field loads use `take()`, which fails once `per_min − reserve` is used; discovery uses `take(reserved=True)`, which may use all of it. Add `WOGM_NOMADS_DISCOVERY_RESERVE=10`; route DAFS/GFS-fallback discovery HEAD/GETs through `reserved=True` in `wogm/sources.py` / `wogm/dafs.py`. Change the `WOGM_COLD_TILE_PER_MIN` default from 30 to **10** (decision 7). Log a startup WARNING if `2 * cold_tile_per_min > nomads_per_min − reserve`.
  - [x] Tests (offline): `tests/test_awc.py` (10 different bboxes, including world and `age=6`, cause ≤ 12 upstream calls on a fake transport; local filtering; `clipped`; guard invariant). `tests/test_app.py` (AWC 503 has a `Retry-After` ≥ 1; latest-unknown 503 has `Retry-After`; the fallback handler; `incomplete` → `no-store`; `stale` → `max-age=60`). `tests/test_limits.py` (reserve: plain `take` fails at `per_min − reserve` while reserved takes still succeed; fake clock).
  - [ ] Documenter (phase 3 of this round): README positioning, leading with "open IFI icing + GTG turbulence tiles with TileJSON". Add a "Related projects" section (AWC GFA incl. GTGN, NOAA ArcGIS AWC service, Jetcalm, turbol, Windy Flight dangers) with neutral, sourced wording. Fix the README 503 row and the "uvicorn … not tested" note (it is now tested, eval row 16). Mention the ~12 s cold DAFS discovery.
- Acceptance criteria:
  - Live (re-run eval row 15): `for b in -90,-180,90,180 20,-130,55,-60 30,-100,40,-90 25,-125,50,-65 35,-80,45,-70 10,-170,60,-50 0,0,10,10 40,-110,45,-100 21,-129,54,-61 33,-97,34,-96; do curl -s -o /dev/null -w "%{http_code} " "http://127.0.0.1:8000/api/pireps?bbox=$b&age=6"; done` prints ten `200`s. The server log shows ≤ 12 `AWC upstream GET …pirep` lines, and `curl -s -o /dev/null -w "%{http_code}\n" "http://127.0.0.1:8000/api/advisories?type=gairmet"` then prints `200`.
  - Live: with `WOGM_NOMADS_PER_MIN=20 WOGM_NOMADS_DISCOVERY_RESERVE=10` on a cold scratch copy of `data/`, `/api/runs/latest?source=dafs` succeeds, and a burst of cold DAFS levels yields 503s that all carry `Retry-After` (`curl -s -D - -o /dev/null … | grep -ci retry-after` counts one per 503).
  - Offline only (live forcing is not practical): the AWC-guard 503 carries `Retry-After` (test). State this in the WORKLOG.
- Out of scope: a world PIREP region; per-client cost accounting; Redis.

### M8d — One client-address rule, honest "latest", example-page fixes (size S/M)
- Goal: only `WOGM_TRUST_PROXY` decides who a client is and which scheme TileJSON uses. "latest" GFS is never older than what upstream offers. The example pages work for every layer without `&fhr=` and report HTTP errors correctly.
- Tasks:
  - [ ] Create `wogm/__main__.py`: `python -m wogm serve [--host 127.0.0.1] [--port 8000] [--log-level info]` → `uvicorn.run("wogm.app:app", host=…, port=…, proxy_headers=False, server_header=False)`. Refuse `--host 0.0.0.0` unless `--public` is given (it prints the "Deploying publicly" checklist URL). Optionally add `[project.scripts] wogm = "wogm.__main__:main"` in `pyproject.toml` (then `uv lock`; keep `--locked` CI green).
  - [ ] `wogm/app.py`: base-URL building honours `X-Forwarded-Proto` (`http`/`https` only) **only** when `WOGM_TRUST_PROXY >= 1`. `WOGM_PUBLIC_URL` still wins. `client_id()` logs a one-time WARNING when `trust_proxy == 0`, an XFF header is present and `request.client.host` equals one of its entries (uvicorn rewriting is likely; decision 2).
  - [ ] `wogm/app.py` `latest_run_info`: discovery first (cached `LATEST_TTL_S`). Use the manifest only when discovery fails, or when its run is ≥ the discovered run (it then supplies `fhrs`, `"from": "manifest"`). Keep the local-cache fallback.
  - [ ] `web/examples/common.js`: `DEFAULTS.fhr = null`. Omit `fhr` from the TileJSON URL when not given (the server already defaults to the layer's first fhr). The latest-run template uses the `wogm:fhr` from TileJSON. Error text: when fetch rejects (`TypeError`), say "network or CORS error (is `WOGM_CORS_ORIGINS` set for this origin?)". When the response is not OK, say "HTTP <status>: <detail>" with no CORS hint. Update `docs/EMBEDDING.md`'s t2m caveat (documenter).
  - [ ] Tests: `tests/test_serve.py` (monkeypatched `uvicorn.run` gets `proxy_headers=False`; `--host 0.0.0.0` without `--public` → exit 2). `tests/test_app.py` (X-Forwarded-Proto ignored at trust 0, honoured at trust 1; warning logged once; manifest older than discovery → discovery; discovery failure → manifest). `tests/test_app.py` TileJSON 3.0.0 required-keys/type check against a small embedded subset of the official schema (row 25), without a new dependency. `tests/web/examples.test.mjs` (no `fhr` in the URL by default; error-text helper for HTTP 404 vs TypeError).
- Acceptance criteria:
  - Live (re-run eval row 16): `WOGM_TRUST_PROXY=0 uv run python -m wogm serve`. Drain the tile bucket from loopback, then send `-H "X-Forwarded-For: 203.0.113.8"`: the response is still `429`, and the access log shows `127.0.0.1`, not `203.0.113.8`.
  - Live (re-run eval row 21) on a scratch copy of `data/` with an old GFS manifest: `/api/runs/latest?source=gfs` returns the discovered run (`"from":"discovery"`), and a t2m tile for that run returns 200.
  - Live (re-run eval row 10): `http://127.0.0.1:8002/maplibre.html?api=http://127.0.0.1:8000&layer=t2m` loads tiles (CDP: 0 tile 404s). With the API stopped, the status line names a network/CORS error. With `&layer=nope`, it shows "HTTP 404: …".
- Out of scope: multiple workers; trusting `Forwarded` (RFC 7239).

### M8e — Public front-end: configurable basemap, frame-ancestors / CSP (size S/M)
- Goal: a public instance can use a policy-compliant basemap and cannot be framed by other sites. The app pages run under an enforced CSP in Leaflet mode.
- Tasks:
  - [ ] `web/config.example.js`, the `/config.js` stub in `wogm/app.py`, `web/main.js`: `BASEMAP_URL`, `BASEMAP_ATTRIBUTION`, `BASEMAP_MAX_ZOOM` (default: the current OSM URL + attribution). `web/examples/common.js`: `?basemap=` is accepted only as documentation; the examples keep OSM for local use.
  - [ ] `wogm/config.py`: `WOGM_CSP=report|enforce|off` (default per decision 3), `WOGM_FRAME_ANCESTORS="'self'"`, `WOGM_BASEMAP_HOSTS` (extra image hosts for the CSP; default `tile.openstreetmap.org`). `wogm/app.py`: a middleware for `text/html` responses. It always sends `frame-ancestors`, `object-src 'none'`, `base-uri 'self'` and `X-Frame-Options: SAMEORIGIN` (the latter only when frame-ancestors is `'self'` or `'none'`). For `/` in Leaflet mode it sends the full policy as enforced or Report-Only; Google mode and `/examples/*` always get Report-Only. Do not add CSP to tiles/JSON.
  - [ ] Startup WARNING when the host is not loopback and the basemap is still OSM (decision 5). How the app learns the host: an env var set by the launcher (`WOGM_BIND_HOST`).
  - [ ] Tests: `tests/test_app.py` (HTML gets `frame-ancestors 'self'`; a PNG gets no CSP; `WOGM_CSP=off` drops the full policy but keeps frame-ancestors; Report-Only header name for `/examples/maplibre.html`; the basemap host appears in `img-src`). `tests/web/util.test.mjs` (basemap config fallback).
- Acceptance criteria:
  - Live, headless Chrome with CDP, `WOGM_CSP=enforce`: `/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet` shows tiles, legend and overlays with **0 CSP violations** in the console (Leaflet mode). `/examples/maplibre.html` renders, and any Report-Only violations are listed in the WORKLOG.
  - `curl -s -D - -o /dev/null http://127.0.0.1:8000/ | grep -i -E "content-security-policy|x-frame-options"` shows both. A test page on port 8002 with `<iframe src="http://127.0.0.1:8000/">` is blocked (CDP console message).
  - With `BASEMAP_URL` set in `web/config.local.js` to another tile URL, the page requests no `tile.openstreetmap.org` tiles (CDP network log).
  - Google mode: UNVERIFIED unless the user provides a key.
- Out of scope: a nonce-templated index for strict CSP in Google mode; HSTS/TLS (proxy job, M8g docs).

### M7a — Open verification core: DAFS GTG + IFI vs PIREPs (size M)
- Goal: a CLI writes honest daily contingency scores of the official 3 km DAFS GTG and IFI against PIREPs, with the method and its limits stored next to the numbers. **GTG-N is excluded** (SCN 26-46: it assimilates PIREPs).
- Tasks:
  - [ ] Spike (WORKLOG, before any code): read Jetcalm's `docs/verification.md` and its scoring code. Record its matching window, thresholds and "agreement" definition, plus what is and is not comparable. Glance at turbol's calibration PRs #140–#142 for method ideas only (no code: it has no licence).
  - [ ] Create `wogm/verify.py`:
    - `collect_pireps(date)`: 48 half-hour CONUS windows via the `AwcClient` windowing from M8c, with its own guard of ≤ 20/min in the CLI process. Cache to `data/verify/pireps/<date>.json`; a re-run makes no AWC calls.
    - `parse` keeps reports with a turbulence or icing intensity, counting `NEG` as an observed "no".
    - `match`: valid hour = nearest hour; field = f001 of the run valid−1 h; level = nearest GTG level (1000 ft) or IFI level; value = max over 3×3 cells (configurable).
    - `select_records(max_records)`: the (valid hour, level, product) triples with the most PIREPs.
    - `score`: 2×2 tables at light (EDR ≥ 0.15 vs PIREP ≥ LGT) and moderate (≥ 0.20 vs ≥ MOD); IFI severity ≥ light / ≥ moderate vs icing PIREP (TRC counted as light, with a separate "TRC excluded" variant). Report POD, FAR, CSI, PSS and n, plus counts a–d.
    - Fetched GRIB goes to `data/verify/grib/<date>/` and is deleted after scoring. Only the match values are kept (`data/verify/<date>.matches.json`), so the cache caps and run window of the server are unaffected.
    - Default NOMADS share `--nomads-per-min 30`, so the server (60) and the CLI stay under 120 per IP.
  - [ ] CLI: `python -m wogm.verify --date YYYYMMDD [--products gtg,ifi] [--max-records 200] [--nomads-per-min 30]` writes `data/verify/<date>.json` `{date, products: {gtg: {light, moderate, n}, ifi: {...}}, method: {...params, text}, limits: {records_used, nomads_hits, pireps_total, pireps_used}, generated_at, disclaimer}`. `--products gtgn` exits 2 with the SCN 26-46 reason. Dates outside DAFS retention exit 3 with a clear message.
  - [ ] Tests (`tests/test_verify.py`, offline): contingency maths on hand-made tables (incl. zero divisions → `null`); 3×3 max at grid edges; hour/level matching; NEG and TRC handling; densest-pair selection; GTG-N rejection; JSON round-trip; PIREP cache reuse (no client calls on re-run).
- Acceptance criteria:
  - Live: `uv run python -m wogm.verify --date <yesterday UTC> --products gtg,ifi --max-records 50` exits 0 and writes the JSON with `n > 0` for GTG and POD/FAR/CSI/PSS for both thresholds. The WORKLOG records the numbers, the NOMADS hits (≤ 50 records + idx files) and the elapsed time. **There is no skill pass threshold.**
  - Live: a second identical run makes 0 AWC calls (log) and gives identical scores.
  - The WORKLOG has the Jetcalm comparison paragraph.
- Out of scope: GTG-N scoring or "analysis agreement"; calibration; archives beyond DAFS retention (M8f runs it daily); a web page (M7b).

### M7b — Publish verification results (opt-in) (size S)
- Goal: stored daily scores can be browsed as JSON and as a small static page, behind decision 4's opt-in.
- Tasks:
  - [ ] `wogm/config.py`: `WOGM_VERIFY_PUBLIC=0`. `wogm/app.py`: `GET /api/verify` (list of dates with stored results) and `/api/verify/{date}` (`^\d{8}$`, file must exist, no path joins on user input beyond the validated name). Both are 404 unless enabled; `Cache-Control: public, max-age=3600`; covered by CORS like `/api/`.
  - [ ] Create `web/verify.html` + `web/verify.js` (external script, CSP-clean): a table per date and product (n, a–d, POD, FAR, CSI, PSS at both thresholds), the method text from the JSON, the "not for operational use" note and the GTG-N exclusion note. Link it from the panel only when enabled.
  - [ ] Tests: `tests/test_app.py` (404 when disabled; list and detail when enabled with `tmp_path` fixtures; bad date → 404/422; no traversal). `tests/web/` (table rendering from a fixture JSON, null metrics shown as "–").
- Acceptance criteria:
  - Live with `WOGM_VERIFY_PUBLIC=1`: `curl -s http://127.0.0.1:8000/api/verify` lists the M7a date. A headless screenshot of `/verify.html` (saved to `data/m7.png`) shows the table with 0 CSP violations under `WOGM_CSP=enforce`.
  - Without the flag, both routes return 404.
- Out of scope: charts and time series (once there are enough days).

### M8f — Ingest loop: prefetch, prune, daily verification (size M)
- Goal: the latest GFS/DAFS fields are fetched before users ask, caches stay pruned, and verification runs every day so its history builds up despite DAFS's ~2-day retention.
- Tasks:
  - [ ] Create `wogm/ingest.py`. `run_once()` checks for new cycles per source, prefetches the configured fields through the existing `get_field` path (single-flight, budgets), optionally pre-renders z0–z3, and calls `cache.prune`. `--loop` repeats every `WOGM_INGEST_INTERVAL_S=300`. `WOGM_INGEST=1` starts the loop as a daemon thread in the server, which shares the in-process budgets (preferred for one process). Ingest uses at most `WOGM_INGEST_NOMADS_PER_MIN=20` of the field-load share, so tiles keep headroom.
  - [ ] `WOGM_PREFETCH` (default: `gtg_edr:FL300-FL390:1-6, ifi_sev:FL100-FL180:1-6, t2m::0-48`), parsed and validated against `wogm/layers.py`. Bad entries are a startup error.
  - [ ] Daily: at `WOGM_VERIFY_AT=06:00` UTC, run `verify` for yesterday (M7a) once per date (a marker file), with its own NOMADS share.
  - [ ] CLI `python -m wogm.ingest --once|--loop [--dry-run]` (dry-run prints the plan and the hit estimate).
  - [ ] Tests (`tests/test_ingest.py`, offline, fake clock + monkeypatched loaders): a new cycle triggers the prefetch of exactly the configured fields; nothing outside the run window; the budget share is respected; verify is called once per day; a parse error on a bad `WOGM_PREFETCH`.
- Acceptance criteria:
  - Live: `uv run python -m wogm.ingest --once` exits 0. Afterwards `ls data/dafs data/gfs` shows ≤ `WOGM_KEEP_RUNS_*` runs per source, and the WORKLOG records NOMADS/AWS hits for the pass (≤ the configured share × minutes elapsed).
  - Live: with `WOGM_INGEST=1`, after one pass, a prefetched tile (`gtg_edr` FL340 f001 `4/3/5`) is served with no upstream GET in the log, and its cold bucket is not charged.
  - The daily-verify trigger is shown with a fake clock in tests. A live run over a real 06 UTC boundary is UNVERIFIED unless observed.
- Out of scope: multi-host ingest; GTG-N prefetch (added in M4b).

### M8g — Container and deployment recipe (size M; platform per decision 6)
- Goal: one `docker compose up` runs wogm behind a reverse proxy with sane public defaults.
- Tasks:
  - [ ] Create `Dockerfile`: `python:3.12-slim` + uv, `uv sync --locked --no-dev`, the Linux ecCodes library via the locked `eccodeslib` wheel (check that it works on slim), non-root user, `VOLUME /data`, `CMD ["uv","run","python","-m","wogm","serve","--host","0.0.0.0","--public"]`, and a `HEALTHCHECK` on `/api/layers`.
  - [ ] Create `compose.yaml`: services `wogm` (env from `.env`, `WOGM_TRUST_PROXY=1`, `WOGM_DOCS=0`, `WOGM_INGEST=1`, not published to the host) and `caddy` (example `Caddyfile` with `reverse_proxy wogm:8000`, which overwrites/appends XFF). Create `.env.example` listing every `WOGM_*` setting with its default and a one-line comment.
  - [ ] Create `.dockerignore` (`data/`, `legacy/`, `.git`, `web/config.local.js`, `googlemap.key`).
  - [ ] Documenter: a "Deploying with Docker" section (TLS via Caddy, `WOGM_PUBLIC_URL`, basemap choice, disk sizing).
  - [ ] Optional CI job `docker build` (only if the user agrees; default: no).
- Acceptance criteria:
  - `docker build -t wogm .` succeeds; `docker run --rm wogm uv run pytest -q` passes (dev deps in a test stage if needed).
  - `docker compose up -d`, then `curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340` → `200` through Caddy. A spoofed `-H "X-Forwarded-For: 203.0.113.8"` does not change the bucket (Caddy's entry is the rightmost one).
  - `docker compose down`; only the containers this milestone started are stopped.
- Out of scope: Kubernetes, PaaS-specific manifests (unless decision 6 names one), auth.

### M4b — GTG-N 15-minute turbulence nowcast layer (CONUS, parity) (size M)
- Goal: a `gtgn_edr` layer shows the latest NOAA GTG-N nowcast (EDR, FL010–FL450) as XYZ tiles with its 15-minute valid time. It is labelled as an analysis that assimilates PIREPs.
- Verified facts (planner probe r3, SCN 26-46): `…/gtgn/prod/gtgn.YYYYMMDD/HH/gtgn.tHHMMz.3km.grib2`, MM ∈ {00,15,30,45}; no idx; Range and multipart Range work; 51 messages, 0-19-30 at `heightAboveSea` 30–15240 m (DAFS levels); grid identical to DAFS CONUS; `forecastTime 0`; about 31 MB; retention about 1 day.
- Tasks:
  - [ ] Create `wogm/gtgn.py`: `grib_url`, `latest_time(now)` (HEAD back in 15-min steps for ≤ 2 h, via the **discovery reserve**), `parse_time_id`, `walk_index` (sequential 300-byte Range GETs on one client; section 0 length and section 4 cat/num/level; validate `GRIB` + edition 2; stop at the `Content-Range` total; each hit counts against the NOMADS field share), cached as `data/gtgn/<time>/index.json`, and `fetch_field(t, fl)` (one Range GET, atomic write). Reuse `dafs.open_field`/`find_level`. CLI `python -m wogm.gtgn fetch --latest --fl 340`.
  - [ ] `wogm/sources.py`: a `gtgn` source (15-min cycles, 12-digit ids, `fhrs=(0,)`, window 8). `wogm/app.py`: accept `\d{12}` for gtgn only and route it in `load_field`. `wogm/cache.py`: include `data/gtgn` in GRIB pruning.
  - [ ] `wogm/layers.py`: `gtgn_edr` (same bins/colours as `gtg_edr`, alpha 0.7, attribution "NOAA/NWS AWC GTG-N nowcast (assimilates PIREPs)", `edge_mask` none).
  - [ ] `web/main.js`: for single-fhr layers, hide the slider and show "Nowcast valid HH:MM UTC"; refresh `latest` every 15 min while the layer is shown. TileJSON works unchanged (test).
  - [ ] `wogm/ingest.py`: add `gtgn_edr:FL300-FL390:0` to the default prefetch (index walk once per file).
  - [ ] Tests: `tests/fixtures/gtgn_headers.bin` (about 1 KB: 3 real message heads + 1 non-GRIB block), `tests/test_gtgn.py` (walk on a mocked transport → offsets/lengths/levels; non-GRIB raises; URL/time ids; latest stepping), `tests/test_app.py` (`gtgn_edr` in `/api/layers` with `fhrs [0]` and 45 levels; 12-digit run only for gtgn; TileJSON for gtgn), `tests/test_verify.py` (gtgn still rejected).
- Acceptance criteria:
  - Live: `uv run python -m wogm.gtgn fetch --latest --fl 340` prints a 12-digit time and writes `index.json` (51 entries) and a 0.3–1 MB record. The WORKLOG gives the bytes, the hits (≈ 52) and the elapsed time.
  - Live: `curl -s -o data/gtgn.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/gtgn_edr/latest/0/4/3/5.png?level=FL340"` → `200 image/png`, alpha max > 0 (or FL300–FL400 tried before UNVERIFIED).
  - Headless screenshot of `/?layer=gtgn_edr&level=FL340&overlays=pireps&flfilter=1` → `data/m4b.png`.
- Out of scope: GTG-N animation beyond 8 times; PIREP scoring of GTG-N.

### M4 — Flight-level wind speed and temperature from GFS (context, low priority) (size M)
- Goal: global GFS wind speed (kt) and temperature at FL100/180/240/300/340/390 as context under the hazard layers.
- Tasks:
  - [ ] `wogm/gfs.py`: fetch `UGRD`/`VGRD`/`TMP` at `"<p> mb"` (700/500/400/300/250/200) via idx.
  - [ ] `wogm/layers.py`: `wspd_fl` (from U/V, m/s → kt), `t_fl` (°C). FL → hPa from the ICAO standard atmosphere (cite it in a comment).
  - [ ] `wogm/app.py`: derived two-variable fields in `load_field` (U and V through single-flight + budgets; the cold bucket is charged once per derived field).
  - [ ] Tests: wind speed from U/V; FL → hPa; layer metadata; TileJSON for `wspd_fl`.
- Acceptance criteria: `curl -s -o data/w.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/wspd_fl/latest/0/2/1/1.png?level=FL340"` → `200 image/png`; `/api/layers` lists `wspd_fl` and `t_fl` with 6 levels.
- Out of scope: barbs, streamlines, HGT.

### M7x — Optional global GFS GTG-style diagnostic (comparison product) (size L: split when scheduled)
- Kept per the user's round-3 answer. It needs M4's isobaric ingest. It is labelled a comparison product and benchmarked against Jetcalm's open method. It is not planned in detail this round; the planner splits it into data (indices from GFS) and scoring/labelling when it is next in line.

## Risks
- **Upstream budgets shared by IP.** The server, the verify CLI and ingest all hit NOMADS from one IP (policy 120/min, 2021 notice). Mitigation: explicit shares (server 60 incl. a reserve of 10, verify 30, ingest ≤ 20 of the field share). The WORKLOG records hits per milestone.
- **Fixed PIREP region.** CONUS-only PIREPs drop oceanic and international reports, which the world bbox used to return. Mitigation: decision 1, `metadata.clipped`, and a second region later if wanted.
- **Turning off uvicorn proxy headers** loses `X-Forwarded-Proto` handling for bare-uvicorn users. Mitigation: the app reads it under `WOGM_TRUST_PROXY` (M8d), and `WOGM_PUBLIC_URL` stays the recommended setting behind TLS.
- **CSP breakage.** A full CSP can break the Leaflet CDN load, the MapLibre `blob:` worker or Google mode. Mitigation: Report-Only where we cannot test (Google, examples), enforcement only after 0 violations in CDP, and `WOGM_CSP=off`.
- **Verification honesty.** PIREPs are sparse, route-biased and event-biased; NEG reports are under-reported; the 3×3 max inflates POD. Mitigation: publish the method, n and counts a–d, no pass threshold, opt-in publishing (decision 4), and GTG-N excluded.
- **DAFS retention (~2 days).** A missed day of verification cannot be recovered. Mitigation: M8f's daily trigger, and the exit-3 message for out-of-retention dates.
- **Differentiator erosion.** turbol (GTG-N/GTG tiles) and Jetcalm (open verification) are moving fast. Mitigation: lead with IFI icing and the embedding contract; re-check the market in every evaluation.
- **OSM tile policy** until a public instance configures another basemap (M8e warning).
- **Google mode stays UNVERIFIED** without a key, now including its CSP report.
- **Not authoritative.** The "Not for operational use" note stays on every page, layer, TileJSON and verification output.

### Could not verify (this round)
- The planner checked only the Google Maps CSP guidance on the web today. Everything else comes from the round-3 evaluation (2026-12-11/12) or earlier rounds.
- Whether CONUS half-hour PIREP windows ever reach 400 in busy hours ("> 400" is still unobserved).
- Whether the NOMADS 120/min policy is current, and what blocking it triggers.
- Jetcalm's exact verification method (the M7a spike reads it). Whether turbol plans a licence.
- Whether the `eccodeslib` wheel works on `python:3.12-slim` without extra apt packages (M8g checks this).
- Whether MapLibre 6 needs `script-src blob:` in addition to `worker-src blob:` for our fetch-integrity loader (M8e measures it in Report-Only).
- The GTG-N retention policy and whether its record order is stable across files (one file was walked).
