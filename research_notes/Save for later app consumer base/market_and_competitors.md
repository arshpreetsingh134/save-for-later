# Market Size and Competitive Landscape: Save-for-Later / Read-it-Later / Bookmarking / Personal Knowledge Capture Apps (as of 25 December 2026)

Reading notes for the report writer:

- Every figure is dated. "Retrieved 2026-12-25" means I pulled it live in this session.
- Source quality is flagged inline as **[primary]**, **[press]**, **[aggregator]**, **[vendor blog]** or **[report mill]**. Most user and revenue numbers in this category are not officially published; the few that exist are mostly old or self-reported.
- Two name collisions cause errors in third-party data: "Recall" (getrecall.ai, the knowledge app) vs "Recall.ai" (a meeting-recording API company), and "Matter" (the reading app) vs other companies called Matter. Figures below are only for the reading/knowledge apps unless stated.

## Key Question 1: How many users do the existing products have (user counts, downloads, GitHub stars, revenue, funding)?

### Takeaway
The only large, officially stated numbers are historical: Pocket had about 10 million monthly active users and 3 billion saved items in 2017, and Omnivore had 500,000 users when it was absorbed in 2024. For the products still alive, official user counts are mostly absent; the best hard evidence is GitHub stars for the open-source tools (Karakeep 31.5K, Linkwarden 20.8K, Wallabag 13.1K) and small disclosed funding rounds ($1.5M to roughly $9M), which together describe a category of many small players and no dominant consumer product.

### Cited Findings

**Pocket (closed July 2025)**
- At acquisition in February 2017, Mozilla stated Pocket had "10 million unique monthly active users on iOS, Android and the web" and "more than 3 billion pieces of content saved to date." [primary, 2017 figure] — [Mozilla blog](https://blog.mozilla.org/en/mozilla/news/mozilla-acquires-pocket/)
- Other outlets at the time gave inconsistent versions of the same figure: Fortune described about 10 million people using it daily, and Android Authority said 22 million users. The Mozilla wording (monthly actives) is the authoritative one. [press, 2017] — [Fortune](https://fortune.com/2017/02/27/mozilla-buys-pocket-reading-app/); contradicted by [Android Authority](https://www.androidauthority.com/mozilla-officially-acquires-pocket-753466)
- The service began in 2007 as "Read It Later", was renamed Pocket in April 2012, and was built into Firefox from June 2015. — [Wikipedia](https://en.wikipedia.org/wiki/Pocket_(service))
- In the May 2025 shutdown announcement Mozilla gave no user count, saying only that Pocket "has helped millions save articles." [press, May 2025] — [TechCrunch](https://techcrunch.com/2025/05/22/mozilla-is-shutting-down-read-it-later-app-pocket)

**Omnivore (closed November 2024)**
- ElevenLabs stated Omnivore had "500,000 users globally" when the team joined on 29 October 2024. [primary, Oct 2024] — [ElevenLabs blog](https://elevenlabs.io/blog/omnivore-joins-elevenlabs)
- The Omnivore repository has 16,462 stars and 1,261 forks, is not archived, and shows pushes as recent as 2026-12-23. [primary, retrieved 2026-12-25] — [GitHub](https://github.com/omnivore-app/omnivore)
- Omnivore launched in 2021; co-founders were Jackson Harper and Hongbo Wu. [press, Oct 2024] — [TechCrunch](https://techcrunch.com/2024/10/29/elevenlabs-has-hired-the-team-behind-omnivore-a-reader-app/)

**Open-source / self-hosted tools (GitHub API, retrieved 2026-12-25)**

| Project | Stars | Forks | Licence | Last push |
|---|---|---|---|---|
| Karakeep (formerly Hoarder) | 31,461 | 1,767 | AGPL-3.0 | 2026-12-24 |
| ArchiveBox | 29,254 | 1,652 | MIT | 2026-12-24 |
| Linkwarden | 20,813 | 930 | AGPL-3.0 | 2026-12-24 |
| Omnivore (orphaned) | 16,462 | 1,261 | AGPL-3.0 | 2026-12-23 |
| Wallabag | 13,113 | 940 | MIT | 2026-12-23 |
| Shiori | 11,901 | 661 | MIT | 2026-12-21 |
| linkding | 11,558 | 749 | MIT | 2026-12-23 |
| Readeck (Codeberg) | 1,233 | n/a | n/a | n/a |

- Sources: [Karakeep](https://github.com/karakeep-app/karakeep), [ArchiveBox](https://github.com/ArchiveBox/ArchiveBox), [Linkwarden](https://github.com/linkwarden/linkwarden), [Wallabag](https://github.com/wallabag/wallabag), [Shiori](https://github.com/go-shiori/shiori), [linkding](https://github.com/sissbruecker/linkding), [Readeck](https://codeberg.org/readeck/readeck)
- Third-party comparison pages still quote much lower, stale counts (Karakeep 20K to 26K, Linkwarden 16K to 18.6K), and some list Linkwarden as MIT; the GitHub API reports AGPL-3.0. [aggregator] — [OpenAlternative](https://openalternative.co/compare/karakeep/vs/linkwarden)

**Readwise / Readwise Reader**
- No official user or revenue figure was found. A third-party blog claims about $14M ARR, 82% year-on-year growth and "over 4 million registered users"; the post is dated October 2025, labels the numbers "2026", and cites no source. Treat as unverified. [aggregator, low quality] — [Fueler](https://fueler.io/blog/readwise-usage-revenue-valuation-growth-statistics)
- Readwise Reader's Android app is estimated at "131K+" total installs with 492 ratings. [aggregator estimate, 2026] — [AppGoblin](https://appgoblin.info/apps/com.readermobile)

**Matter**
- Funding is reported inconsistently: Tracxn gives $9.15M over 3 rounds from 15 investors; other aggregators say $9.43M or $17.5M. Matter's own 2021 launch thread accompanied a round reported as a $7M Series A led by GV. [aggregator, conflicting] — [Tracxn](https://tracxn.com/d/companies/matter/__UNDp3VtQDvPZ2CVqv64dHtH8IzAM0QAE8AOzqu8Ds5k); [Matter on X](https://x.com/matter/status/1445757894532624384?lang=en)
- App-tracker estimate for Matter: 68K installs, 1.4K ratings, 3.4K monthly active users, under $10K monthly revenue. This is a modelled estimate that likely undercounts iOS. [aggregator estimate, 2026] — [AppGoblin](https://appgoblin.info/apps/1501592184)
- A modelled revenue estimate of $1.6M a year (range $918K to $6.4M, 62% confidence) exists; it is not reported financials. [aggregator, low quality] — [StartupHub](https://www.startuphub.ai/startups/matter-2)

**Raindrop.io**
- No official user or revenue figure exists. Web traffic is estimated at about 3.2M to 3.4M visits a month (Sept to Nov 2025). [aggregator estimate, Dec 2025] — [Semrush](https://www.semrush.com/website/raindrop.io/overview/)
- An app-tracker listing shows 24.6K installs, 492 ratings, about 2K monthly actives and under $10K monthly revenue for one app listing; this clearly does not represent the whole product (web and extensions are the main surfaces). [aggregator estimate] — [AppGoblin](https://appgoblin.info/apps/1021913807)
- The founder, Rustem Mussabekov, has said it started as a side project in late 2013. — [Product Hunt](https://www.producthunt.com/p/raindrop-io/raindrop-io-3-0)

**Recall (getrecall.ai)**
- Raised $1.5M pre-seed, announced 3 December 2024, led by Jason Calacanis with Blockchain Founders Capital and Rocket Capital; founded 2022 in Amsterdam; #1 Product of the Month on Product Hunt in June 2024. The release gives no user count. [primary press release, Dec 2024] — [PR Newswire](https://prnewswire.co.uk/news-releases/from-a-hacker-news-post-to-1-5m-funding-recall-is-on-a-mission-to-bring-order-to-content-chaos-302318913.html)
- Tracxn lists $1.62M total over 2 rounds. [aggregator, 2026] — [Tracxn](https://tracxn.com/d/companies/recall/__NDq06DJYO-nq_A7Ravvb27lX5cKOAt8ehNO8rYKoogQ)
- One 2026 review site says "over 500,000 users across 180 countries"; single secondary source, unverified. [aggregator, low quality] — [Nubiapage](https://nubiapage.com/recall-ai/)
- Caplight lists $14.2M raised for "getrecall", which conflicts with the other sources and is probably a mix-up with Recall.ai, the meeting API company ($51M total, $250M valuation, Sept 2025). — [Caplight](https://www.caplight.com/company/getrecall); [Sacra on Recall.ai](https://sacra.com/c/recall-ai/)

**Glasp**
- PitchBook lists $8.9M raised, including an $8.5M seed deal in March 2023. No user count found. [aggregator, 2026] — [PitchBook](https://pitchbook.com/profiles/company/467272-99)

**mymind**
- Bootstrapped: founder Tobias van Schneider states his businesses, including mymind, are "100% bootstrapped and independent." No user count has been published. — [Indie Hackers](https://www.indiehackers.com/vanschneider)

**Instapaper**
- No user count found. Premium is $5.99/month or $59.99/year. — [Zapier](https://www.zapier.com/blog/pocket-alternatives)

### Inferences
- The category's largest ever product peaked in the low tens of millions of monthly users (Pocket, 10M MAU in 2017, helped by being built into Firefox). Everything alive today looks one to two orders of magnitude smaller, on the evidence available.
- GitHub stars show that the self-hosted segment has grown strongly since the two shutdowns: Karakeep's count moved from the 20K to 26K quoted in stale 2025/early-2026 comparison pages to 31.5K in December 2026. Stars measure developer interest, not active users.
- Funding in this space is small (single-digit millions at most) and several durable products are bootstrapped (mymind, Raindrop.io by appearance). Investors have not treated this as a venture-scale consumer category.
- App-tracker estimates (AppGoblin, Similarweb, Semrush) are useful only for relative ordering. They visibly miss web, extension and iOS usage.

### Gaps
- No official, current user count was found for Instapaper, Readwise/Reader, Raindrop.io, Matter, mymind, Fabric, Glasp, Linkwarden cloud, Karakeep cloud, Wallabag (wallabag.it) or Notion Web Clipper. These companies do not appear to publish them.
- Fabric (fabric.so): no user or funding figure surfaced at all in my searches.
- Notion Web Clipper: no clipper-specific usage figure found; I did not check Chrome Web Store install counts for any extension (a useful follow-up, since extension install counts are public).
- Pocket's user count at shutdown (2025) was never disclosed in the sources I read.
- Docker pull counts for Karakeep/Linkwarden, which would be a better proxy than stars, were not collected.

## Key Question 2: What happened with Pocket's shutdown (2025) and Omnivore's shutdown (2024)? Where did users go, and what does it say about demand and viability?

### Takeaway
Both closures were decisions by the owner rather than evidence that users left: Mozilla dropped Pocket to concentrate on Firefox, and Omnivore's team was hired by ElevenLabs with about two weeks' notice to users. Press reports say the Pocket closure lifted adoption of Matter, Instapaper and Raindrop.io, but nobody published numbers, so the size of the migration is unknown.

### Cited Findings

**Pocket**
- Mozilla announced on 22 May 2025 that Pocket would close; the app and extensions stopped working on 8 July 2025 and the service moved to export-only. Mozilla also closed Fakespot at the same time, saying it "didn't fit a model we could sustain." [press, May 2025] — [TechCrunch](https://techcrunch.com/2025/05/22/mozilla-is-shutting-down-read-it-later-app-pocket)
- Mozilla's stated reason: "the way people use the web has evolved," so it is redirecting resources; it gave no financial reason. It pointed to Firefox's New Tab page, a newsletter, and upcoming browser features including "more AI-powered tools." — [TechCrunch](https://techcrunch.com/2025/05/22/mozilla-is-shutting-down-read-it-later-app-pocket)
- Export deadline: TechCrunch reported 8 October 2025. Search-result text from Mozilla's own support page gives export "until November 12, 2025, after which user data will be permanently deleted." The dates conflict (possibly an extension); I could not load the Mozilla page to confirm. — [TechCrunch](https://techcrunch.com/2025/05/22/mozilla-is-shutting-down-read-it-later-app-pocket); contradicted by [Mozilla Support](https://support.mozilla.org/en-US/kb/future-of-pocket)
- Where users went: Instapaper offered direct Pocket account import plus a three-month Premium trial; Readwise offered whole-archive import into Reader; Kobo e-readers switched their built-in integration from Pocket to Instapaper in August 2025. [vendor blog, Jan 2026] — [Lovable guide](https://lovable.dev/guides/instapaper-pocket-alternative)
- TechCrunch's running alternatives list (page dated 14 August 2026, an updated version of its May 2025 piece) says the shutdown "boosted adoption of a number of other apps," naming Matter, Instapaper and Raindrop.io, with no figures. It lists 16 alternatives: Matter, Instapaper, Raindrop.io, Plinky, Paperspan, Readwise Reader, DoubleMemory, Recall, Wallabag, Readeck, Obsidian Web Clipper, Karakeep, Dewey, Folio, Burn 451 and Omphalis. [press, Aug 2026] — [TechCrunch](https://techcrunch.com/2026/08/14/read-it-later-app-pocket-is-shutting-down-here-are-the-best-alternatives/)

**Omnivore**
- ElevenLabs announced on 29 October 2024 that the Omnivore team had joined to work on its ElevenReader app (launched June 2024; reads books, articles and PDFs aloud in 32 languages). The code stays open source. — [ElevenLabs blog](https://elevenlabs.io/blog/omnivore-joins-elevenlabs)
- Users could export until 16 November 2024, after which data was deleted (other reports say 15 November). [press, Oct 2024] — [TechCrunch](https://techcrunch.com/2024/10/29/elevenlabs-has-hired-the-team-behind-omnivore-a-reader-app/); [MacPowerUsers thread](https://talk.macpowerusers.com/t/rip-omnivore-omnivore-to-shut-down-on-15-november/38868)
- Users complained about the short notice and that ElevenReader was not a like-for-like replacement (no browser extensions). Wallabag published a dedicated Omnivore migration guide within two days. — [heise](https://heise.de/-9998733); [Wallabag](https://wallabag.org/news/20241031-migrate-from-omnivore/)

### Inferences
- Neither closure shows that demand disappeared. Pocket was shut by a parent refocusing on its browser; Omnivore was a free product with no revenue whose team took an exit. What they do show is that a free, general-purpose read-later service is hard to sustain as a standalone business.
- The clearest measurable beneficiary is self-hosted software: users burned twice moved to tools they control (Karakeep, Linkwarden, Wallabag, Readeck), which matches the star growth in Question 1. This is favourable for a personal, self-hosted build like the one planned.
- TechCrunch's list growing to 16 alternatives by August 2026, many of them new and AI-led (Recall, Burn 451, Omphalis, Dewey), shows the space fragmented after Pocket and that no single successor took over.
- Mozilla's "web habits have changed" reasoning is consistent with the builder's own pain point: what people save has moved from long articles toward social posts and video, which classic read-later apps handle poorly.

### Gaps
- No published numbers on how many Pocket or Omnivore users migrated to any specific product. Instapaper, Readwise, Raindrop and Matter did not publish import counts that I could find.
- Pocket's final export/deletion date (8 Oct vs 12 Nov 2025) is unresolved because Mozilla's page would not load.
- Whether Pocket Premium refunds were issued and on what terms was not in the sources I read.
- I recall from background knowledge (not verified this session) that Omnivore was free and its hosting cost was a factor; no source read here confirms it.

## Key Question 3: Which AI-first products summarise saved content, and what do they charge?

### Takeaway
AI summarising of saved content is now a standard feature, sold at roughly $3 to $13 a month, with Recall the closest functional match to the planned app (summaries, auto-categorising, resurfacing, spaced repetition). Prices quoted by third parties conflict frequently, so the figures below are ranges.

### Cited Findings

| Product | AI capability | Price (source date) | Source quality |
|---|---|---|---|
| Recall (getrecall.ai) | Summarises articles, PDFs and YouTube up to 10 hours; auto-tags; knowledge graph; spaced-repetition quizzes | Free tier with 10 AI summaries; $7/month (TechCrunch, Aug 2026). Another blog says $10/month; G2 lists $0 to $38 | press / aggregator, conflicting |
| Readwise Reader | "Ghostreader" AI assistant: summaries, chat over highlights | 30-day trial then $9.99/month (TechCrunch, Aug 2026); App Store shows Reader monthly at $8.99; blogs cite $12.99/month for full Readwise | press / primary listing, conflicting |
| Matter | AI "co-reader" (added March 2025) answers questions about what you read | Free; $79.99/year premium (Aug 2026) | press |
| Raindrop.io | AI organising suggestions on paid tier | $33/year (TechCrunch, Aug 2026); blogs say $3/month or $28/year | press / vendor blog, conflicting |
| Karakeep | AI auto-tagging; self-host free | Cloud: free for 50 bookmarks, $4/month or $40/year for 50,000; a later source says free tier is capped at 10 | vendor blog, conflicting |
| mymind | AI auto-organising, no manual folders | About $5/month (no AI), $7.99/month, $12.99/month or $129/year for the full AI tier | vendor blog, conflicting |
| Fabric | AI workspace for notes, links and files | $8/month billed yearly per one blog; $5/month per another citing Fabric's June 2026 comparison | vendor blog, conflicting |
| Omphalis | AI summaries, key points, chapter-style structure | Free tier; Pro from $9/month (Aug 2026) | press |
| Dewey | AI bulk tagging of social bookmarks | From $7.50/month (Aug 2026) | press |
| Burn 451 | MCP server so AI tools can analyse reading habits | Not stated | press |
| Instapaper | No AI summarising noted | $5.99/month or $59.99/year | vendor blog |
| Wallabag | None | €11/year hosted | press |

- Sources for the table: [TechCrunch, Aug 2026](https://techcrunch.com/2026/08/14/read-it-later-app-pocket-is-shutting-down-here-are-the-best-alternatives/); [Readwise Reader App Store listing](https://apps.apple.com/app/readwise-reader/id1567599761); [G2 on Recall](https://www.g2.com/products/recall-recall/pricing); [ContextBolt pricing comparison](https://contextbolt.com/blog/bookmark-manager-pricing/); [ContextBolt AI bookmark managers](https://contextbolt.com/blog/best-ai-bookmark-managers/); [Luckynote on Fabric](https://luckynote.io/blog/fabric-alternatives); [Zapier](https://www.zapier.com/blog/pocket-alternatives)
- Recall's stated differentiator is learning rather than speed: active recall and spaced repetition on top of summaries. [primary press release, Dec 2024] — [PR Newswire](https://prnewswire.co.uk/news-releases/from-a-hacker-news-post-to-1-5m-funding-recall-is-on-a-mission-to-bring-order-to-content-chaos-302318913.html)
- One blog describes Google's NotebookLM (which it says is now called "Gemini Notebook") as free for research on a fixed set of sources. I could not confirm the rename or a paid-tier price. [vendor blog, 2026, unverified] — [ContextBolt](https://contextbolt.com/blog/best-ai-bookmark-managers/)

### Inferences
- The going consumer price for "save plus AI summary" is about $5 to $10 a month, with free tiers metered by number of AI summaries (Recall: 10) or number of items (Karakeep cloud: 10 to 50).
- Nearly every product summarises articles, PDFs and YouTube. None of the established ones in this table is described as handling Instagram carousels or reels, which is the planned app's distinguishing input (see Question 4).
- A "60-second digest card plus daily digest" format is closest to Recall (resurfacing plus quizzes) and Readwise (daily review of highlights). The idea of resurfacing is established; applying it to short-form social saves is the less-served part.

### Gaps
- I did not read any vendor's own pricing page directly, so every price above is second-hand and several conflict. They should be re-checked before being quoted as fact.
- NotebookLM's paid tier price and any rename were not confirmed.
- No data on how many users of these products actually use the AI features, or on conversion to paid.

## Key Question 4: Are there products that specifically handle Instagram saves / reels / short video as saved knowledge? How, and how popular?

### Takeaway
Yes, but they are a cluster of very small, recently launched apps (2025 to 2026) from indie developers, with no published user numbers. Most rely on the phone's share sheet, which is the same capture method the planned app uses.

### Cited Findings
All descriptions below are the apps' own store or launch-page claims and are unverified. [primary listings, self-reported, 2025 to 2026]

- **Save AI: Posts & Links** (iPhone): share from Instagram and other apps; AI analyses, categorises and summarises; sends reminders for unread saves. — [App Store](https://apps.apple.com/us/app/-/id6760894096)
- **InstaSave** (Product Hunt): categorises, summarises and indexes saved Instagram Reels from the native Share button. — [Product Hunt](https://www.producthunt.com/p/instasave)
- **Trott**: turns saved Instagram Reels, YouTube Shorts and TikTok videos into a searchable, categorised knowledge base; credit-based pricing. — [App Store](https://apps.apple.com/bb/app/trott/id6751728352)
- **Vestron**: you share a post or reel to its Instagram account (a DM-bot approach); it auto-categorises and offers plain-language search. — [Product Hunt](https://www.producthunt.com/p/undefined/i-built-an-ai-second-brain-for-your-instagram-saves)
- **InstaBrain**: share a reel, get a summary with key points, a checklist, places on a map, and reminders. — [Peerlist](https://peerlist.io/yatinthedev/project/instabrain)
- **memry**: imports your Instagram saved history and uses AI to resurface it. — [App Store](https://apps.apple.com/us/app/id6761550397)
- **Instasnatch: Save & Act**: another share-and-act app for Instagram saves. — [App Store](https://apps.apple.com/app/instasnatch-save-act/id6759723170)
- **NoteMyReels**: early-stage project asking for feedback on making saved reels useful. — [Product Hunt](https://www.producthunt.com/p/undefined/seeking-feedback-notemyreels-how-to-make-your-saved-instagram-reels-more-useful)
- **Ordo**: organises saved Instagram, YouTube, TikTok and web content by topic. — [Product Hunt](https://www.producthunt.com/products/ordo)
- **Dewey**: bookmark manager for social saves with AI bulk tagging, from $7.50/month; included in TechCrunch's Pocket alternatives. — [TechCrunch](https://techcrunch.com/2026/08/14/read-it-later-app-pocket-is-shutting-down-here-are-the-best-alternatives/)
- A separate, older and larger group of apps (InSaver, "Save Insta Reels Posts URLs", Instant Save) are plain downloaders with basic collections and no AI summary. — [App Store example](https://apps.apple.com/us/app/id1672856422)

### Inferences
- Three capture methods are in use: the share sheet (most apps), sharing by DM to a bot account (Vestron), and importing the account's saved history (memry). The share sheet is the most common and least fragile for the user.
- Several builders appear to be Indian indie developers judging by names on the launch pages (for example the Vestron and NoteMyReels posts), suggesting the pain point is felt strongly in India's reel-heavy market. This is my reading of the listings, not a stated fact.
- None of these has visible scale or press coverage. The need is recognised by many builders at once, but no product has won; the usual obstacle is that fetching Instagram content reliably is hard, which the planned app's home-hosted approach and screenshot fallback are designed around.
- The numeric App Store IDs in the 67xxxxxxxx range indicate most of these were first published in 2026.

### Gaps
- No download, rating or user counts were collected for any of these apps; I did not open the individual listings.
- How each one obtains reel content (official API, scraping, on-device transcription) is not documented in the sources I read.
- I did not check whether Recall, Readwise or Karakeep have since added Instagram/reel support.

## Key Question 5: Published market-size estimates for bookmark managers, read-it-later, or personal knowledge management software

### Takeaway
No credible market-size estimate exists for read-it-later apps or bookmark managers specifically. The only figures are from generic report vendors for the wider "personal knowledge management" and "note-taking app" categories, and they disagree by more than ten times, so they should be used only as loose context.

### Cited Findings
All of the following are **[report mill]** quality: paid reports, methodology not visible, definitions inconsistent.

- Personal knowledge management software: about $1.8B in 2025, projected $5.2B by 2034 (14.2% CAGR), North America 38.5% share. Single source, not corroborated. — [MarketIntelo](https://marketintelo.com/report/personal-knowledge-management-software-market)
- Note-taking apps, low-end estimates: about $975M in 2025 rising to about $2.4B by 2032 (13.77% CAGR) — [Deep Insights Research via MarketResearch.com](https://www.marketresearch.com/Deep-Insights-Research-Co-DIR-v4285/Global-Note-App-Research-Competitive-41706123); and $797M in 2025 rising to $1,657M in 2031 (13.0% CAGR) — [LP Information via MarketResearch.com](https://marketresearch.com/LP-Information-Inc-v4134/Global-Note-App-Growth-Status-39430974)
- Note-taking apps, high-end estimates: $7.91B in 2024 rising to $26.66B by 2032 — [Verified Market Research via GII](https://www.giiresearch.com/report/veri1739615-global-note-taking-app-market-size-by-platform.html); and $11.02B in 2025 rising to $13.3B in 2026 — [The Business Research Company via MarketResearch.com](https://www.marketresearch.com/Business-Research-Company-v4006/Note-App-Global-43966750)
- A dedicated search for read-it-later or bookmark-manager market size returned only app listings and no analyst figure. — [search result example: AppGoblin](https://appgoblin.info/apps/com.readermobile)

### Inferences
- The 2025 note-taking estimates span under $1B to about $11B, which shows the publishers are measuring different things. None should be quoted as the size of this app's market.
- A bottom-up view is more honest: the largest read-later product ever had about 10M monthly users, and paid products charge roughly $30 to $120 a year. Even generous assumptions put the dedicated paid read-later segment in the tens of millions of dollars a year, not billions. This is my own rough reasoning, not a sourced figure.
- The real ceiling for the idea is set by native save behaviour on the big platforms (Question 6), which is far larger than the dedicated-app market.

### Gaps
- No estimate from a recognised analyst firm (Gartner, IDC, Forrester) covers this consumer niche.
- No India-specific market-size figure was found for any of these categories.

## Key Question 6: How heavily do people use native "save" features (Instagram Saves, YouTube Watch Later, X Bookmarks, TikTok Favorites, browser bookmarks, tab hoarding)?

### Takeaway
The platforms do not publish save-usage numbers, so there is no reliable figure for how many people save or how often they return. The best evidence is academic work on browsers showing that saved items are rarely used again: in one study only 16% of bookmarked pages were re-found through bookmarks.

### Cited Findings

**Browser bookmarks and tabs (academic, good quality)**
- Bergman, Whittaker and Schooler, "Out of Sight and Out of Mind: Bookmarks are Created but not Used" (Journal of Librarianship and Information Science, online August 2020, print June 2021): 50 participants; of 250 bookmarked targets only 41 (16%) were retrieved through bookmarks, and only 9 (4%) through the bookmarks menu, the other 32 coming from the always-visible bookmarks bar. Bookmarked sites were not found more successfully than unbookmarked ones. [primary academic; I read the abstract-level record, not the paywalled paper] — [Bar-Ilan University research portal](https://cris.biu.ac.il/en/publications/out-of-sight-and-out-of-mind-bookmarks-are-created-but-not-used-b/)
- This is the origin of the widely repeated "84% of bookmarks are never revisited" line on vendor blogs. That wording overstates the study, which measured the method used to re-find pages in a task, not lifetime revisits. [vendor blog] — [TapFold](https://tapfold.com/blog/digital-hoarding-psychology/)
- Carnegie Mellon's CHI 2021 study "When the Tab Comes Due" examined why people keep tabs open; a secondary summary reports about 30% of participants described having a tab-hoarding problem and only 19% put tab clutter down to laziness. [primary paper linked; percentages taken from a secondary summary] — [ACM](https://dl.acm.org/doi/fullHtml/10.1145/3411764.3445585); [Atobase summary](https://www.atobase.app/blog/why-we-dont-close-tabs)
- An older study (Abrams et al., 1990s, cited in a patent) found the opposite pattern, that users revisited about 96% of their bookmarks within a year; this predates modern browsing and search. — [USPTO patent citing Abrams](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/6631496)

**Instagram**
- Instagram added the save feature in December 2016. — [Fortune](https://fortune.com/2016/12/14/instagram-just-added-a-new-feature-to-save-user-posts/)
- Instagram shows creators only an aggregate save count, never who saved; no platform-wide save volume is published. — [Kontentino](https://www.kontentino.com/q-and-a/can-you-see-who-saved-your-instagram-post/)
- A circulating claim that "62% of saved posts are never revisited within 30 days" comes from a mock interview case study, not real data, and should not be cited. — [Dataford](https://dataford.io/questions/measure-instagram-save-button-success)
- Secondary reports of Adam Mosseri's January 2025 remarks name watch time, likes and sends as the top ranking signals; saves are not in that top three, though Instagram's ranking explainer lists saves among predicted actions for Explore. [vendor blogs relaying primary remarks] — [Aubrium](https://aubrium.com/blog/saves-beats-likes)
- Qualitative: a Stylist writer describes their saves as a mix of things they "will probably never look at again." Single anecdote. — [Stylist](https://stylist.co.uk/life/save-instagram-photo-video-meaning/609418)

**India**
- Third-party estimates of Instagram's India audience range from about 385M to about 480M users (2026), all from marketing aggregators rather than Meta; sources agree India is the largest Reels market. [aggregator, conflicting] — [DemandSage](https://www.demandsage.com/instagram-reel-statistics/); [GrabOn](https://grabon.com/blog/instagram-reels-statistics/)
- A Meta-commissioned Ipsos survey reported that 95% of surveyed Reels users in India watch the format daily (survey respondents, not a platform-wide measure). [aggregator relaying a vendor-commissioned survey] — [Article1](https://www.article1.co.uk/Articles-of-2024-Europe-UK-US/reel-economy-how-instagram-reels-are-driving-business-growth-india)

### Inferences
- The saving habit is near-universal on platforms with hundreds of millions of users, and the one rigorous study available says saved items mostly go unused unless kept in view. That supports the planned app's premise that the problem is resurfacing, not saving.
- The Bergman finding that visibility drives reuse (bookmarks bar 32 of 41 retrievals) argues directly for a pushed daily digest over a library the user must remember to open.
- India is plausibly the largest single pool of reel savers in the world, but there is no data on save behaviour there, only audience size.
- Because platforms keep save data private and offer no export API for it, any third-party app must capture at the moment of sharing, which is why nearly all the Instagram-focused apps in Question 4 use the share sheet.

### Gaps
- No published figure for: number or share of Instagram users who save, average saves per user, or revisit rate; YouTube Watch Later usage; X Bookmarks usage; TikTok Favorites/Collections usage. My searches for X and TikTok returned nothing usable.
- No survey from a recognised pollster (Pew, YouGov, GWI) on save-and-never-return behaviour was found.
- The CHI 2021 percentages come from a secondary summary and should be checked against the paper before quoting.
- No India-specific data on read-later or bookmarking app usage was found.
