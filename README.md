# iNat plates for TRMNL

Your iNaturalist observation on the right, a historical illustration of the same taxon on the left, rendered as a 2-bit PNG for the TRMNL OG.

## Run it locally

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# 1. Offline test: no network, uses the fixture and test plate
python build.py --fixture fixtures/sample_observation.json --art fixtures/test_plate.jpg

# 2. Real data: random observation of yours, live art lookup
python build.py --user dmcwo

# 3. Recent observations near a point (km radius, last 30 days)
python build.py --lat 32.88 --lng -117.24 --radius 10

# Reproducible pick while tuning
python build.py --user dmcwo --seed 42

# Normal use: pick up where you left off - everything new since last time
python build.py --user dmcwo --new

# One-off backfill: a specific number of recent observations, deterministic, newest-first
python build.py --user dmcwo --count 10
```

Other flags:
- `--curate`: interactive, one observation at a time — the primary way to review and build. See "Curatorial review" below.
- `--observation <id>`: target one specific observation directly, fetched by id from iNat, instead of picking one for you
- `--new`: process every recent observation not already in `library/`, with whatever's already cached/found — no review, see "Batch mode" below
- `--order {asc,desc}`: for `--new`/`--curate`/`--count`, oldest-first or newest-first (default). Newest-first is the usual day-to-day order; oldest-first is for a one-time pass through your whole collection in chronological order.
- `--all`: with `--new`/`--curate`, fetch every matching observation (paginated past iNat's 200-per-page cap) instead of stopping at 200 - for that same one-time full-collection pass
- `--photo`: use the observation's own photo instead of searching for historical art
- `--no-photo-fallback`: when no historical art is found, show text-only instead of falling back to the observation's photo (the default is to fall back)
- `--rotate {0,90,180,270}`: rotate the plate clockwise before processing — see "Curating" below
- `--layout {left,right}`: which side the plate appears on (default left). In `--curate`, override it per observation instead - see "Curatorial review"
- `--force`: reprocess an observation that's already in `library/` (normally skipped — see below)
- `--review`: write `out/contact_sheet.png`, a grid of every library entry, and exit — see "Batch mode"
- `--skip <observation-id>` / `--unskip <observation-id>`: mark or unmark an entry to stay in `library/` but be left out of device rotation, and exit
- `--reset {library,all}`: start over. `library` clears `library/` (archived files + `index.json`) so `--new`/`--curate` treat everything as unreviewed again, but keeps `cache.json`'s curated species picks, so species you've already vetted show up as the cached default again instead of needing a fresh decision. `all` also clears `cache.json`, for a genuinely blank slate. Either way, `.api_cache.json` (just a lookup performance cache, not curated content) is left alone - nothing is lost by keeping it. Asks you to confirm before deleting anything, then exits.
- `--cycle`: advance each of `library/current-1.png`..`current-N.png` to its next eligible entry and exit — see "Rotating the displayed plate"
- `--revisit-skipped`: with `--curate`, review exactly what you previously skipped (`library/skipped.json`) instead of the usual queue

Each run adds a file to `library/`, the published archive:
- `library/<observed-date>-<common-name>-<observation-id>.png`: that observation's 800x480, 2-bit file (must stay under 90,000 bytes). One file per observation — the filename is the observation's own date and id, not the date you happened to run the script, so it's a stable record of that sighting and re-running over the same observations is a no-op (skipped, not duplicated; pass `--force` to redo one on purpose).
- `library/latest.png`: a copy of the most recently processed file, always under this same name — point TRMNL's Alias plugin at this one, fixed URL
- `library/index.json`: a manifest with one entry per observation (observation, taxon, and full art/attribution metadata), newest-observed-first

`out/preview@2x.png` is a local-only enlarged copy of the most recently processed file, for judging on a normal monitor. `out/` and `review/` (candidate sheets, see "Curatorial review" below) are both gitignored scratch space, never published. After a batch run, a summary lists what was added vs. skipped, with each one's art source.

Run it repeatedly. Each run picks new observations, archives a file per observation in `library/`, and adds any newly found art to `cache.json`. The same species observed on different dates gets a separate entry each time (it's a record of observations, not a one-per-species gallery) — if you later want species-level aggregation (count of sightings, locations, etc.) instead of or alongside this, that's a bigger feature worth designing separately.

## Curatorial review

This is the primary way to use the tool. You can't predict which art option will look best on an 800x480 2-bit screen without seeing it rendered that way, so the default mode is one observation at a time, not batch-then-review:

```bash
python build.py --curate --user dmcwo
```

Each round:
1. It picks the next observation not already in `library/` (same underlying queue as `--new`, consumed one at a time) and gathers *every* available art option: your iNat photo, a Commons illustration at the species/genus/family level if one exists, a PhyloPic silhouette if one exists, up to three distinct BHL matches if `.bhl_api_key` is set up (see "API usage" below), and your previously cached pick for that species if there is one.
2. It writes `review/candidates.png` — one row of every option, art-only (no metadata panel; that's identical no matter which image wins, so drawing it per-candidate would be wasted work), each run through the *real* processing pipeline and labeled with a menu number. The first round auto-opens it; after that, **Quick Look it again with spacebar in Finder** rather than reopening in Preview — Preview doesn't reliably notice the file changed underneath it, Quick Look always re-reads from disk. The terminal listing underneath each numbered label also prints the source's own URL (the Commons/BHL page, or the image URL itself for a photo), so you can pull up the original before committing to it.
3. You pick a number in the terminal. Enter accepts the default (your cached pick if there is one, otherwise whatever's listed first). `s` skips the observation for next time (recorded in `library/skipped.json` - see below); `q` quits the session. Add space-separated tokens for anything else you want to set for just this one, in any order: `l` or `r` for which side the plate goes, and/or `90`/`180`/`270` to rotate it (a sideways scan is usually obvious right in the candidate sheet). For example `2 r 90`, or just `r` alone to take the default pick with the plate on the right, or just `90` alone to rotate the default pick. No separate step; it all rides on the same answer. Leave any of it off and it falls back to `--layout`/no rotation. The last number in the menu is always "Custom image" — pick it (optionally followed by the source on the same line, e.g. `7 /Users/you/Downloads/hummingbird.jpg`) to supply your own image for just this observation, either a URL or a local file path; leave the path off and it prompts for it on the next line. If there were no automatic candidates at all, it skips straight to this prompt instead of showing an empty menu.
4. It builds the full composed screen from your pick and archives it, exactly like the batch flow. Picking a Commons/PhyloPic/BHL option also promotes it (art and any rotation) to that species' cache default (next time, every observation of that species pre-selects it, rotation fix included — still overridable per observation). A photo, local file, or custom image is this sighting's own, so neither the pick nor its rotation is promoted.
5. `[n]ext`, `[r]eview this one` (opens the finished screen, with its text, as a last look — press it again as many times as you want), `[o]rient` (didn't notice it was sideways until now? rebuilds the same pick with a rotation you give it, in place, no need to redo the whole candidate menu), or `[q]uit`.

Quitting mid-session is fine — it just picks up with whatever's left next time. `--observation <id>` targets one specific observation directly (by id, fetched fresh from iNat) instead of the next one in queue — useful for redoing a single entry after a fix, outside a full session.

`s` doesn't just leave an observation unprocessed - it's recorded in `library/skipped.json`, so it doesn't just quietly blend back into "not yet reviewed" the next time you run `--new`/`--curate`. `--curate --revisit-skipped` pulls up exactly that set on its own, in order, instead of the usual queue. An entry is cleared from it automatically the moment it actually gets archived, by any route - no separate cleanup needed.

### Known gaps

- No way yet to flip through an observation's other photos if `photos[0]` looks bad — it's always the first one. Worth revisiting if this comes up.

## Batch mode

For bulk backfills where you're fine with whatever's cached or auto-found, without reviewing each one:

1. `python build.py --user dmcwo --new` — processes everything not already in `library/`, no prompts.
2. `python build.py --review` — writes `out/contact_sheet.png`, a grid of every entry in `library/`, each labeled with its filename, common name, observation id, and art source, for scanning after the fact.
3. Fix what's wrong the same way as below (`cache.json`, `--rotate`, `--skip`/`--unskip`), then `--force` to re-archive a specific one.

This is the original ingest-then-review flow; keeping it around for fast bulk catch-up, since not every session calls for a careful look at each item.

## API usage

iNat's own API is already used efficiently - observations are fetched in batches of up to 200 (paginated automatically when `--all` needs more), never one call per observation, and nowhere close to its documented 60/minute, 10,000/day limits.

The real repeat-call cost was Wikidata/Commons/PhyloPic during `--curate`'s "gather every candidate" step: two observations sharing a genus or family would repeat the identical lookup for that shared ancestor, every time, in every session, until something gets promoted into `cache.json`. `.api_cache.json` (gitignored - it's a performance cache, not curated content like `cache.json`) memoizes all three lookups (now BHL too), including misses, across every call and every session. Combined with reusing one `requests.Session()` for connection keep-alive, this is what makes frequent short `--curate` sessions (rather than one long one) cheap to run.

### BHL API key

[BHL's API](https://www.biodiversitylibrary.org/docs/api3.html) needs a free key (note: the docs page itself blocks automated access with a Cloudflare challenge - that's unrelated to the actual API, which works fine once you have a key). Put it in `.bhl_api_key` at the repo root, one line, nothing else - it's gitignored, never committed. An environment variable `BHL_API_KEY` overrides it if set, which is how a GitHub Actions workflow would use it (as a repository secret, injected at runtime - never as a file in the repo) if one ever needs it; nothing currently does, since BHL lookups only happen during `--curate`, which runs locally. No key configured -> that step is just quietly skipped, not an error.

## Curating

`cache.json` maps an iNat taxon ID to an image. The script checks the cache before any live lookup, so editing an entry by hand (or adding one) overrides the automatic match. Expect to do this: automatic matches will sometimes be wrong or ugly.

```json
"12345": {
  "source": "commons",
  "url": "https://upload.wikimedia.org/...jpg",
  "page": "https://commons.wikimedia.org/wiki/File:...",
  "credit": "Hyla regilla, Pl. XII",
  "artist": "...",
  "date": "1859",
  "license": "Public domain",
  "rotate": 90
}
```

`rotate` is optional. Some large folio plate scans (Audubon/BHL in particular) are stored sideways in the file itself, with no EXIF flag to detect it — this varies plate-by-plate, not by series, so check each one. Use `--rotate {90,180,270}` to preview a fix before saving it to the cache entry.

## Tuning the image

`to_four_gray()` has two processing modes:
- `mode="line_art"` (default): assumes most of the image is blank page, pushes anything brighter than `paper_cut` (default 0.40) to pure white, and median-filters to kill paper grain. Raise `paper_cut` (0.6-0.8) for densely shaded plates or paintings; lower it for sparse line drawings.
- `mode="photo"` (used automatically for iNat photos): skips the paper-threshold assumption — a photo's background is real scene content, not blank page, so the same threshold either blows out detail or looks muddy. Uses a plain symmetric contrast stretch instead, and skips the median filter (there's no scan grain to kill, just real texture it would blur).

`dither=False` gives flat posterized tones in either mode: cleaner for bold plates, worse for gradients.

## Fonts

Put `regular.ttf`, `bold.ttf`, and `italic.ttf` in `fonts/`. The bundled files are [Libre Baskerville](https://github.com/impallari/Libre-Baskerville) (OFL-licensed); swap in any OFL-licensed serif you like.

## Lookup order

1. `cache.json`
2. Wikimedia Commons: files that depict the taxon's Wikidata item (joined via iNat taxon ID, P3151), typed as illustration, with a BHL page ID
3. If that finds nothing: the same Commons depicts-search without the type/BHL requirement, excluding anything explicitly typed as a photograph or reimported from iNaturalist. Many genuine historical plates simply aren't Wikidata-tagged as "illustration" at all (confirmed by testing - species with real botanical atlas plates often have zero files typed with any artwork statement). This catches those, but can't be made fully precise from Commons' structured data alone, since plenty of files have no type statement at all, typed or not - matches from this tier are labeled "unconfirmed type" in `--curate`'s candidate menu, exactly the kind of thing curatorial review exists to catch.
4. Repeat steps 2-3 for the genus and family
5. PhyloPic silhouette (via GBIF name match)
6. [BHL](https://www.biodiversitylibrary.org/)'s own API, direct - only if `.bhl_api_key` is set up (see "API usage" below); quietly skipped otherwise. Reaches everything in BHL, not just what's been cross-referenced into Wikidata/Commons, scoped to pre-1930 titles. Noisier than everything above it: BHL links "this name is mentioned on this page" and "this page has an illustration" independently, not "this illustration depicts this name" - confirmed by testing, where a modern report's chart and an illustration of a different species mentioned in the same running text both slipped through before the pre-1930 scoping. Also note: BHL serves full page scans, not cropped artwork, so expect a fair amount of surrounding text in frame. There's often more than one distinct title with an eligible illustration page; `--curate` shows up to three as separate candidates (one page per title, picked at random each run) rather than silently collapsing to one, since quality varies unpredictably per title - batch mode (no one reviewing) still picks only one, at random. Labeled "unconfirmed match" in `--curate` - lean on curatorial review for this one more than any other source.
7. The observation's own photo (skip with `--no-photo-fallback`)
8. No art: text-only layout

Even with the photo-specific processing mode (see "Tuning the image"), not every photo comes out well — a genuinely cluttered or low-contrast shot can still look rough at 2-bit. That's exactly what `--curate` is for: compare it against the other options before committing to one.

## Rotating the displayed plate

Curation (`--curate`, `--new`, etc.) needs a person at a terminal looking at candidates — it isn't something to automate. The one piece that *is* worth automating is simpler: cycling which already-curated entry is currently showing on the device.

`python build.py --cycle` advances `library/current-1.png` through `current-N.png` (`NUM_ROTATION_SLOTS` in `build.py`, currently 3) to each slot's next eligible entry — chronological round-robin (filenames already sort by date), skipping anything marked `skip_rotation`. Slots are seeded staggered across the library (evenly spaced, `NUM_ROTATION_SLOTS` apart) so they never all point at the same entry; each then just advances by one on every call, independently. It's pure local file copying: no iNat/Wikidata/Commons calls, so it's safe to run unattended on a schedule. State lives in `library/rotation_state.json` (the last-shown filename per slot); newly curated entries slot into their date position automatically, no extra bookkeeping needed.

Why multiple slots at all: a single rotating file is limited to showing one thing at a time, at whatever pace the cron runs. Pointing *N* separate TRMNL plugins at `current-1.png`.. `current-N.png` instead lets TRMNL's own playlist cycling — fast, free, entirely client-side — provide the moment-to-moment variety, while this slow cron just needs to keep each slot's content fresh underneath it.

`.github/workflows/rotate.yml` runs this every 10 minutes and commits the changed `current-*.png` + `rotation_state.json` back to the repo. It still needs `pip install -r requirements.txt` first - `--cycle` itself does no image processing, but `build.py` imports numpy/Pillow/requests at the top of the file unconditionally, so running *any* command needs them installed. Two one-time repo settings it depends on:
- **Pages**: Settings → Pages → Source: "Deploy from a branch" → `main` / `/ (root)`.
- **Actions permissions**: Settings → Actions → General → Workflow permissions → "Read and write permissions" (needed so the scheduled job can push its commit; it doesn't need PR permissions, since it never opens one).

Set up one TRMNL plugin per slot, each pointed at `https://<you>.github.io/<repo>/library/current-<N>.png` (`current-1.png`, `current-2.png`, `current-3.png` for the default 3 slots) and add all of them to the same playlist — each filename never changes, only its contents do, on whatever cadence the cron runs (independent of the device's own refresh interval; it'll just refetch the same bytes between rotations, which is fine). Raising `NUM_ROTATION_SLOTS` and adding a matching plugin is the way to add more variety later; GitHub's scheduled triggers get unreliable much below ~5 minutes, so more slots (not a tighter cron) is the way to keep scaling this up.

To dry-run the workflow itself on your machine, [`act`](https://github.com/nektos/act) runs GitHub Actions locally in Docker. It's optional; `python build.py --cycle` directly covers almost everything.
