# Save for later

**Share anything from your phone. Get it back as a 60-second card you will actually read.**

A self-hosted app that turns the links, reels, carousels, videos, PDFs, threads and screenshots you
save into short AI digest cards, then brings them back five a day and answers questions from them with
citations. Your server, your data.

> **Status:** a personal prototype. Android only, one user, no accounts, run on a machine you own.
> It was built for its author's own use and has not been packaged for anyone else yet.

| Today | A card | Library | Ask |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/today.png" width="200" alt="Today screen: a deck with one card on top showing a generated cover, the title and the gist, with Archive, Later, Done and Read below"> | <img src="docs/screenshots/card.png" width="200" alt="A card made from an Instagram reel: cover, title, gist, then numbered key points each tagged with its source"> | <img src="docs/screenshots/library.png" width="200" alt="Library screen listing saved X, Instagram and article cards with covers, and one line for a post that needs screenshots"> | <img src="docs/screenshots/search.png" width="200" alt="Search screen answering a question from a saved reel, with numbered citations and the cited card below"> |
| Five cards a day, as a deck you swipe | Every point shows where it came from | Everything you saved, by recency or topic | Answers from your own cards, with citations |

| The end of the day | Today, dark | A card, dark |
|:---:|:---:|:---:|
| <img src="docs/screenshots/today-done.png" width="200" alt="The end of today's batch: a completed tally, a drawn cup, a short recap and the day's cards"> | <img src="docs/screenshots/today-dark.png" width="200" alt="Today screen in the dark theme"> | <img src="docs/screenshots/card-dark.png" width="200" alt="A card in the dark theme"> |
| The batch ends, and says so | | |

Screenshots are from the release build on an Android emulator, showing real saved items.

## Why

Saving was never the problem. Coming back is.

Bookmarks, "Saved" folders and read-later lists fill up and are never opened again. Save for later
changes what is saved and how it returns:

- **What you get back is the value, not the link.** Each save becomes a card with the gist, the
  actual points and the steps, so most of the time you never need to open the original.
- **Every point shows where it came from.** A quote, and the slide, page or moment in the video it
  was taken from.
- **It comes back by itself, in a size you can finish.** Five cards a day, old and new taking turns.
  When the five are done, the day is done. There is no count of everything unread.

## What a card looks like

An illustration of the fields a card carries (the content here is made up):

```
Cold brew at 1:8                                    instagram reel · 0:48
────────────────────────────────────────────────────────────────────────
GIST
A barista's ratio and timing for cold brew concentrate that keeps for
two weeks. Worth it for the exact numbers.

KEY POINTS
• Use a 1:8 ratio of coarse grounds to water by weight.         ▶ 0:07
  "one part coffee to eight parts water"
• Steep 16 hours in the fridge, not on the counter.             ▶ 0:19
  "sixteen hours in the fridge"

STEPS
1. Grind 100 g of coffee coarse.                                ▶ 0:05
2. Add 800 g of cold water and stir once.                       ▶ 0:11
3. Steep 16 hours, then strain through paper.                   ▶ 0:24

#coffee  #recipes                   Answers: "How do I make cold brew?"
```

A card has a title, a gist of at most three sentences, three to seven key points, steps when the
source is a how-to, three to five tags, and one question it answers. Each point carries a quote copied
from the source and a pointer to the slide, page, post or timestamp it came from. Cards made from
thin or garbled text are marked "May be incomplete".

## Features

**Save**

- Android share target for links, text, pictures, videos and PDFs, one or several at a time.
- Articles (with a headless-browser fallback for pages that need JavaScript), YouTube (captions, or speech-to-text when there are none),
  Instagram posts, carousels and reels, X posts and threads, PDFs, screenshots, screen recordings and
  plain notes.
- Carousel slides and video frames are read with a vision model; speech is transcribed on the server
  with Whisper.
- For Instagram, the author's own comments on the post are added to the caption (authors often
  continue a long caption there). This needs the cookies file.
- Saves made without a connection wait on the phone and are sent later.
- A link you already saved is recognised and comes back in tomorrow's five.
- When a source cannot be downloaded, the card asks for screenshots or a recording and is finished
  from those.

**Come back**

- **Today:** up to five cards a day, chosen once and fixed for the day: cards due back first, then
  new and old in turns. They come as a deck: swipe right for Done, left for Later, tap to read. The
  same actions are buttons underneath.
- Done, Later (comes back on a set date) and Archive.
- The batch has an end. After the last card there is a short recap and, if you want it, one more
  card. There are no streaks and no unread counts.
- One daily notification.
- A clean-up prompt, at most once a week, offering to archive cards still unread after 60 days.

**Find**

- One search box: keyword and meaning-based search merged (hybrid search in Postgres with pgvector),
  showing the passage that matched.
- Ask a question and get an answer built only from your cards, with a quote per citation. It says so
  when your library does not cover it.
- One topic per card, tags, optional collections, a library with filters.

**Own it**

- Everything lives in one folder on your machine. Nightly backups, a restore script, Markdown export
  of one card or the whole library.
- Any OpenAI-compatible model provider. The default uses your Claude subscription through the local
  `claude` command, with no API key.
- No port opened to the internet: the phone reaches the server over Tailscale.
- The usage log stays on the server.

## How it works

```mermaid
flowchart LR
  subgraph Phone["Android phone"]
    App["Flutter app<br/>share target · Today · library · search"]
  end

  subgraph Server["Home server (Docker Compose)"]
    API["API<br/>FastAPI"]
    DB[("Postgres + pgvector<br/>items · cards · chunks · job queue")]
    Worker["Worker"]
    Backup["Nightly backup"]
  end

  subgraph Host["Same machine, outside Docker"]
    Shim["AI bridge (llm-shim)<br/>OpenAI-compatible"]
    Claude["claude CLI"]
  end

  App -- "HTTP over Tailscale or LAN<br/>bearer token" --> API
  API --> DB
  DB -- "jobs" --> Worker
  Worker -- "fetch + extract" --> Sources["Web · YouTube · Instagram · X · PDFs · uploads"]
  Worker -- "card, vision" --> Shim --> Claude
  Worker -- "card + embeddings" --> DB
  DB --> Backup
```

What the worker does with one save:

1. **Fetch.** Articles with trafilatura, then headless Chromium (Playwright) if the page needs
   scripts. YouTube captions with yt-dlp. Instagram and X with gallery-dl (yt-dlp as a second try for
   reels). PDFs with PyMuPDF.
2. **Extract.** Pictures and video frames (one per scene change, cut with ffmpeg) are read by the
   vision model; audio is transcribed with faster-whisper. Every part keeps a label such as
   `SLIDE 4`, `PAGE 14` or a `[mm:ss]` timestamp.
3. **Card.** The model writes the card as JSON from the labelled parts. Quotes are checked against the
   source text; a point whose source cannot be found gets no pointer rather than a guessed one. Long
   items are condensed section by section first.
4. **Index.** The card and its text are split into chunks and embedded with fastembed
   (a multilingual MiniLM model, 384 dimensions) for search.

| Folder | What it is |
|---|---|
| `backend/` | FastAPI API and a background worker (Python). Fetches, extracts, writes cards, indexes |
| `llm-shim/` | A small OpenAI-compatible server that answers through the local `claude` CLI |
| `mobile/` | Flutter app for Android: share target, Today, library, search, settings |
| `scripts/` | Tailscale, AI bridge start, site login, backup and restore |
| `docker-compose.yml` | Postgres with pgvector, the API, the worker and the nightly backup |
| `docs/design/` | The app design spec and the server shapes it relies on |
| `reports/`, `research_notes/` | The consumer research the design is based on |

## Quick start

You need: a machine that stays on (the scripts and login services are written for macOS), Docker,
Python 3.9 or later, the [`claude` CLI](https://claude.com/claude-code) logged in (or another model
provider, see below), Flutter to build the app, and an Android phone.

```sh
# 1. Two secrets
printf 'API_TOKEN=%s\nSHIM_API_KEY=%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > .env

# 2. The AI bridge, on the host
scripts/start-shim.sh &

# 3. Database, API, worker, backup
docker compose up -d --build
curl localhost:8000/health

# 4. The app
cd mobile && flutter run
```

Then enter the server address and the `API_TOKEN` in the app. The steps in full are below.

## Setup

1. Create `.env` in this folder:

   ```
   API_TOKEN=<long random string; the phone app uses this>
   SHIM_API_KEY=<another long random string>
   ```

2. Start the AI bridge on the host (it needs your logged-in `claude` command, so it is not in Docker):

   ```
   set -a; . ./.env; set +a
   python3 llm-shim/server.py
   ```

   `scripts/start-shim.sh` does the same. To have it start by itself at login, see
   "Starting at login" below.

3. Start the rest:

   ```
   docker compose up -d --build
   curl localhost:8000/health
   ```

4. Install the app (`cd mobile && flutter run`, or build an APK), open Settings, and enter the
   server address (`http://<this machine's LAN or Tailscale IP>:8000`) and the `API_TOKEN`.

The first reel or caption-less video downloads the Whisper speech model (about 500 MB) and the first
save downloads the embedding model (about 250 MB) into `data/models/`.

## Reaching the server from anywhere (Tailscale)

Tailscale puts the phone and this machine on one private network, so the app works away from home
Wi-Fi without opening any port to the internet.

1. On this machine: `brew install tailscale`, then `scripts/tailscale.sh`. The first run prints a
   sign-in link; later runs need no login. It prints the server address for the app
   (`http://100.x.y.z:8000`).
2. On the phone: install the Tailscale app, sign in with the same account, and leave it connected.
3. In the app's Settings, set the server address to the one printed in step 1.

The script runs Tailscale without admin rights. `scripts/tailscale.sh status` lists the devices.

## Starting at login

Three things must be running for the app to work: the containers, the AI bridge and Tailscale.

- **Containers:** they restart with Docker. Make Docker itself open at login (OrbStack:
  `orbctl config set app.start_at_login true`).
- **AI bridge and Tailscale:** two login services in `~/Library/LaunchAgents`,
  `dev.saveforlater.shim.plist` (runs `scripts/start-shim.sh`) and
  `dev.saveforlater.tailscale.plist`. macOS restarts them if they exit. Logs:
  `~/Library/Logs/save-for-later-shim.log` and
  `~/Library/Application Support/save-for-later-tailscale/tailscaled.log`.

The two plist files are not in this repository; they are created on the machine and hold the absolute
path of `<project folder>`, so edit them if you move it.

They start when you log in, not at the login screen. To restart one:
`launchctl kickstart -k gui/$(id -u)/dev.saveforlater.shim`. To remove one:
`launchctl bootout gui/$(id -u)/dev.saveforlater.shim` and delete its plist.

## Instagram

> **At your own risk.** Downloading from Instagram or X uses the login cookies of a real account.
> Automated access can get an account limited or blocked, and may be against those sites' terms. Use a
> secondary account. The limits below lower the risk; they do not remove it.

Without a cookies file, public reels are tried anonymously and posts go straight to "needs capture"
(share screenshots or a screen recording to finish them). For full downloads:

1. Log in to a **secondary** Instagram account in a browser.
2. Export its cookies in Netscape format (for example with a "cookies.txt" browser extension).
3. Save the file as `secrets/instagram_cookies.txt`. No restart is needed.

Or run `scripts/site-login.sh instagram`: it opens a separate Chrome window, you log in there, and it
writes the file for you (needs Chrome and `uv`). Run it again when the login expires (the app's
Settings shows "signed in").

Safety limits are built in: one download per save after a random 2 to 10 second delay, at most 30 a
day, and a 24-hour pause after any login or rate-limit response. `GET /health` shows the state.

`secrets/` is in `.gitignore`. Cookie files are as good as a password: never commit or share them.

## X

X posts work the same way with `secrets/x_cookies.txt` (`scripts/site-login.sh x`). Public single
posts download without it; threads need it. A thread is saved as the post plus the rest of its
author's thread; replies by other people are dropped.

## Using a different AI provider

The backend speaks the OpenAI chat-completions format. To move off the Claude subscription, set these
in `.env` and restart: `LLM_BASE_URL` (for example `https://openrouter.ai/api/v1` or an Ollama
address), `SHIM_API_KEY` (that provider's key), `LLM_MODEL_CARD` and `LLM_MODEL_VISION` (model names;
the vision model must accept images).

If the AI bridge stops answering, the worker stops taking jobs, asks it once a minute, and carries on by
itself when it answers; saves made meanwhile wait in the queue and `/health` shows `ai_ok: false`.

After changing the card prompt (`PROMPT_VERSION` in `backend/app/cards.py`), rewrite existing cards once
from the stored text, one AI call per card: `docker compose exec worker python -m app.backfill`.

## Data

Everything lives in `data/`: `pg/` (database), `media/` (downloaded and shared files), `models/`
(model caches).

## Backups and restore

The `backup` service writes a compressed database dump and mirrors the media files into `backups/`
every night at 03:00, keeping 14 days of dumps. Set `BACKUP_DIR` in `.env` to a second disk or a synced
folder so a disk failure does not take the backups with it.

- One backup now: `docker compose run --rm backup once`
- Restore on a clean machine: copy the repository, `.env` and the backup folder across, then run
  `scripts/restore.sh /path/to/backups` from the repository root.

## Settings

All optional, in `.env`:

| Setting | Default | What it does |
|---|---|---|
| `SERVER_NAME` | `home-server` | The name `GET /health` reports and the app shows |
| `TZ_NAME` | `Asia/Kolkata` | The time zone for "today", snooze dates and the daily five. Every database connection uses it |
| `IG_DAILY_CAP`, `IG_PAUSE_HOURS` | 30, 24 | Instagram safety limits |
| `API_PORT`, `DATA_DIR`, `BACKUP_DIR`, `BACKUP_KEEP_DAYS` | 8000, `./data`, `./backups`, 14 | Where things live |

## API

Every call except `/health` needs `Authorization: Bearer <API_TOKEN>`. The shapes are specified in
`docs/design/server-changes.md`.

| Call | What it does |
|---|---|
| `POST /items` `{url}` or `{text}` | Save. A link saved before answers `duplicate: true` and comes back in tomorrow's five |
| `POST /items/upload` (files, optional `item_id`) | Screenshots, a recording or a PDF; with `item_id` it finishes a save that could not be downloaded |
| `GET /items` | `state` (all, unread, done, archived, snoozed, needs_you, needs_capture, any), `type`, `topic`, `tag`, `collection`, `saved_after`, `saved_before`, `cursor`, `limit`. The first page carries `total` |
| `GET /items/{id}`, `PATCH`, `DELETE`, `POST /items/{id}/reprocess` | One card. `PATCH` takes `read`, `archived`, `snooze_until` (a date), `snooze_days`, `tags` |
| `GET /digest/today` | Today's five, in display order, each with `why` (returning, new, old) |
| `GET /search?q=&topic=`, `POST /ask` | Search with the matching passage; an answer with a quote per citation and `covered` |
| `GET /topics`, `GET /tags`, `PATCH /tags/{name}` | Topics (one per card), tags, rename or merge a tag |
| `GET /media/{asset_id}?w=160\|320\|1080` | A file, or a small WebP of a picture (first frame for a video) |
| `POST /events` | The private usage log (table `events`); it never leaves the server |
| `GET /collections` ..., `GET`/`POST /cleanup`, `GET /items/{id}/export.md`, `GET /export.zip` | Collections, the weekly archive prompt, Markdown export |
| `GET /health` | `name`, `queue_depth`, `ai_ok`, Instagram state |

## Design

The app follows the design in [`docs/design/app-spec.md`](docs/design/app-spec.md); the server shapes
it relies on are in [`docs/design/server-changes.md`](docs/design/server-changes.md). The consumer
research behind it is in [`reports/`](reports/).

The look is warm paper neutrals with one indigo accent. Cards without a picture get a cover generated
from their id, so the same card always looks the same. The illustrations, icons and logo are drawn
in code for this app (`mobile/lib/ink.dart`, `mobile/lib/cover.dart`, `mobile/lib/brand.dart`), and
all motion comes from one file (`mobile/lib/motion.dart`) that turns itself off when the phone asks
for reduced motion.

## Limits, said plainly

- **Android only.** There is no iOS app and no web app.
- **One user.** One shared token, no accounts, no sharing between people.
- **Not hardened for the open internet.** The API speaks plain HTTP and is meant to be reached over
  your LAN or Tailscale only. The database password in `docker-compose.yml` is a fixed default and
  the database is not published outside Docker.
- **macOS-shaped.** The Tailscale, login-service and site-login scripts assume macOS.
- **Site downloaders break.** `yt-dlp` and `gallery-dl` are pinned on purpose and need a deliberate
  update when a site changes.
- **No automated test suite** beyond one live API client test in `mobile/test/`.

## License

[MIT](LICENSE). The bundled fonts and the third-party tools it runs (yt-dlp, gallery-dl, ffmpeg and
others) keep their own licenses.
