# User segments and sentiment for save-for-later, read-it-later and bookmarking apps (as of December 2026)

**Read this first: coverage and bias of the evidence.**
- Reddit could not be reached at all from the research tools (both search and fetch were refused), so there are **no Reddit quotes** in these notes. The same goes for Google Play, App Store, Trustpilot and justuseapp review pages (blocked or empty).
- The first-hand voices below come mainly from **Hacker News** threads (2024-10 to 2026-12), **GitHub issues** for Karakeep and Linkwarden, one **Product Hunt** discussion, and comments on one **TidBITS** article. This sample skews heavily toward developers, self-hosters and desktop-first long-form readers. It under-represents mainstream Instagram/TikTok savers, students, and users in India.
- All quotes are verbatim from the linked comment. Where a quote is cut, it ends with "…". Every single comment is an anecdote; where a theme recurs across several independent commenters, the notes say so.

## What distinct user segments appear, what does each save, and what does each want back out?

### Takeaway
Six segments can be seen in first-hand comments, but only three are well evidenced here (long-form readers, self-hosting archivists, and "hoarders" who save and never return); the social-video saver segment (recipes, travel, fitness reels) is evidenced mostly by people building tools for themselves. Across all segments the stated want is the same: retrieval and actual consumption, not more capture.

### Cited Findings

**Segment A: long-form readers (articles, essays, newsletters) who want a calm reading queue**
- They save essays and articles and want a clean, offline, distraction-free reader. "My use case is to queue up articles to read on my iPad without distractions." (nicbou, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065933)
- E-reader delivery is a stated "killer feature" for several independent commenters in the Pocket shutdown thread: "My killer feature that led me to start using Pocket was Kobo integration: I could hit a button on my computer and continue reading an article on my ereader, duly cleaned up." (andrepd, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44074635); "I have been a Pocket user for a long time and I use it daily with my Kobo e-reader now." (omgmajk, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44072880); "I'll be happy to self host if I can sync with kobo." (2025-05-23, same thread) — [HN thread](https://news.ycombinator.com/item?id=44063662)
- Listening is a distinct sub-use: "I was using Pocket to save articles to listen to in the car, with their ok TTS feature." (rfonseca, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069520). A Product Hunt commenter moved to audio entirely, calling it "listen-later not read-later" (nim, relative date "10mo ago" when fetched December 2026) — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives)
- Some want a personal shelf and explicitly not discovery: "I don't want discovery. I want a personal box/shelf which keeps a list of what I want to read and what I have read. Permanent copies was a great add-on while it lasted too. Because I want the version I have seen." (bayindirh, 2025-05-26) — [HN](https://news.ycombinator.com/item?id=44095939)

**Segment B: developers and self-hosters who archive and search**
- They save links, docs, repos and solutions, and want full-text search, permanent copies and data ownership. "I use Karakeep myself, but I use it to bookmark and archive links, not as a 'read it later' tool." (InsideOutSanta, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064987)
- They want saved items to resurface at the moment of need: "The only thing on my wishlist is a way to 'discover' stuff I've bookmarked before when googling… I sometimes forget that I bookmarked a solution 3 weeks ago, and now I'm searching for that solution again." (SeriousStorm, 2024-12-24) — [HN](https://news.ycombinator.com/item?id=42505641)
- They want question-style recall over their own library: "everything I bookmark get saved locally, can be read in a nice format… and be semantically queried, and it's all local: 'What was that article I saw read 1-3 months ago some new type of LLM training?'" (jonahx, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44067250)
- Link rot drives archiving: "a link isn't enough if you want to keep them. Make your own archival copy. I can't tell you how many articles I saved to read later were gone by the time I actually got around to wanting to read them. The same goes for YouTube videos." (al_borland, 2025-07-12) — [HN](https://news.ycombinator.com/item?id=44543042)

**Segment C: PKM / "second brain" users (Obsidian, Readwise)**
- They save in order to highlight and export into notes. "It also has a neat sync feature where all my notes/highlights get saved to my Obsidian." (brianjlogan, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065482)
- Some replace read-later apps with local Markdown clipping: "I built Obsidian Web Clipper (open source, MIT) to replace my read-it-later app and save everything to local markdown files." (kepano, Obsidian CEO, 2025-05-22; a maker, not a neutral user) — [HN](https://news.ycombinator.com/item?id=44065986)
- "I now bookmark ideas, not just links. If a page has a crucial insight, I'll paraphrase it in my note-taking app (Obsidian) and link back to the source. The bookmark serves as a citation, not the destination." (yezdoc, 2025-08-19) — [HN](https://news.ycombinator.com/item?id=44950885)

**Segment D: "hoarders" who save and never return (the largest and most vocal theme)**
- At least ten independent commenters across three HN threads describe the same pattern. Representative: "Myself, I save a lot of things with good intentions and then never go back to actually read anything later… I send them data to store, then never do anything with it." (al_borland, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44066095)
- "Pocket and other similar services always ended up becoming a virtual junk drawer for me, as I was just hoarding content to consume when I have free time, but time never realyl freed itself up and content just kept pilling in." (drooopy, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065184)
- "I sometimes describe Instapaper as '/dev/null for web content'. I reflexively share to Instapaper not to read it later, but to absolve guilt for not reading it at all." (pixelmonkey, 2025-08-16) — [HN](https://news.ycombinator.com/item?id=44925963); reply: "I thought of it as 'Read It Never'." (xnx, 2025-08-16) — [HN](https://news.ycombinator.com/item?id=44926445)
- "I tried using Instapaper and Raindrop to save links, but found that I never went back and read them. Now I use Chrome's built-in reading list and don't read those either!" (mcdrake, 2025-08-17) — [HN](https://news.ycombinator.com/item?id=44928308)
- "it was basically digital hoarding, for me, I think. While I did use it, I likely won't miss it." (UncleOxidant, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065813)
- The backlog itself causes guilt: "IME the bigger/dustier the backlog gets the more vague psychological guilt accumulates, a weight which isn't truly recognized until it's gone." (Liquix, 2025-07-08) — [HN](https://news.ycombinator.com/item?id=44497224)
- Some conclude the category is not for them: "if I see something I want to read, I either read it immediately or never." (wenbin, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064392); "read it now or read it never" (bsnnkv, 2024-10-30) — [HN](https://news.ycombinator.com/item?id=41991376)
- A minority is content with a pile they never read: "I like my collection of forgotten bookmarks… Collecting passing notions is nice." (card_zero, 2025-08-17) — [HN](https://news.ycombinator.com/item?id=44928905)

**Segment E: social-video savers (travel, food, recipes) who want the facts extracted**
- "Recently I've pretty much replaced searching Yelp or TripAdvisor with a combination of Instagram Reels/TikToks and Google maps for travel and food recommendations. I usually just save a lot of places that I have to dig through and watch again… I decided to automate part of it by building a pipeline to 'watch' the video for me by getting the audio and video frame data…" (ryanlime, 2025-04-29) — [HN](https://news.ycombinator.com/item?id=43828439)
- A December 2026 open-source project states the same want in product form: "A recipe gets an ingredient checklist, and a city guide gets a map link for each place it recommends." (webshark79, maker of SiftLater, 2026-12-05) — [HN](https://news.ycombinator.com/item?id=50771390)

**Segment F: collectors of visual inspiration (designers)**
- Single anecdote only: "I use Eagle for this. I started using it primarily for images inspiration collecting but it has grown into my 'everything' collecting, including bookmarks… one time purchase price" (idkalexj, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43860045)

**Makers describe the same gap between capture and value**
- "Capturing is just step 0. Self-organizing so retrieval is super easy is step 1. Condensing and summarizing information are also possible with local models or MCP." (randomor, maker of DoubleMemory, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44067632); "We don't really generate any value until they later search it or consume it." (same author, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44070148)

### Inferences
- The planned app's promise (short digest cards, a daily digest, question-style search) maps most directly onto Segment D's stated failure (never returning) and Segment B's stated wish (semantic recall). Segment A wants the opposite of a summary: a full, clean, offline reading experience.
- Segment D is a risk as well as an opportunity. Several of its members resolved the problem by quitting the category rather than by switching tools, so a new app has to show a shrinking list, not a better pile.
- Segment E is where the app's Instagram pipeline is differentiated, but the evidence that this segment exists at scale is the weakest in these notes.

### Gaps
- No first-hand quotes found for students, marketers/creators collecting swipe files, fitness-reel savers, or heavy newsletter readers. These segments are plausible but not evidenced here.
- No published segmentation or user-research write-up from Readwise, Raindrop, Matter, Instapaper, Karakeep or Linkwarden was found.
- No segment sizes. Nothing here supports any claim about how big each segment is.

## What are the most repeated complaints about Pocket, Instapaper, Readwise Reader, Raindrop.io, Matter, Karakeep/Hoarder, Linkwarden, mymind, Fabric, Recall and Notion-style clippers?

### Takeaway
Well-evidenced complaints: Pocket (neglect, broken offline and search, a poor export), Readwise Reader (price, two-app split, occasional extraction failures), Karakeep and Linkwarden (no offline mobile reading, weak reader experience, logged-in pages not archived, resource use). No first-hand complaints were retrieved for mymind, Fabric, Recall or Notion clippers.

### Cited Findings

**Pocket (shut down 8 July 2025; export closed 8 October 2025)** — [Mozilla support](https://support.mozilla.org/kb/future-of-pocket)
- Stagnation: "I used to love that app. but they stopped developing it. It should of had AI smarts by now." (André J, relative date "1yr ago" when fetched December 2026) — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives)
- Offline and TTS broke: "the offline caching got terrible… Also, Pocket couldn't create reader views for many websites (like hacker news discussions), which means the TTS was useless. Oh and the TTS required an internet connection." (itake, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069334); "it stopped syncing for offline viewing which was my main usage of it." (riffraff, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069898)
- Search: "I think it was that people stopped using Pocket because the search was so bad." (ycombinete, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44070976)
- Export pain: "Still waiting for my data exported from Pocket… I waited almost a week after requesting export twice." (Konrad Caban, "1yr ago") — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives)

**Instapaper**
- Mostly praised as the plain replacement: "Still using it all the time. It costs money but is worth it." (imartin2k, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069957)
- Complaints are about past price changes and platform reach: "I came from Instapaper after their price hike to Omnivore and went back to Instapaper." (cstuder, 2024-10-29) — [HN](https://news.ycombinator.com/item?id=41989607)
- Unease about the cloud model: "It feels weird to use a web service for something that feels like it should be local" (bovermyer, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44068518)

**Readwise Reader**
- Price is the most repeated complaint (three independent commenters in two threads): "The current pricing of Readwise seems like it will not be attractive to the 99% of Pocket users who are just looking for a reader app, and don't want to plunk down $120 every year for that (and various other features they aren't looking for)." (apparent, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44068545)
- "I'm exploring self hosted options to replace Readwise Reader due to the price being a little hard to justify and not using most of the features except the website saving." (ewoodrich, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069073)
- "they sure do charge a premium for the same." (borg16, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43862606)
- Two-app split: "My least favorite part is it needs 2 apps/extensions for full functionality (readwise and reader)." (NewsGotHacked, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065123). The founder agreed: "That is definitely one of the biggest painpoints" (tristanho, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065231)
- Extraction failures: "I have been noticing issues extracting the full text on certain sites. It sometimes just seems to give up and the extract contains an empty block" (ewoodrich, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44066684)
- Performance at very large libraries: "as I've moved into the 99.9th percentile of archive size I'm seeing some annoying perf issues" (gxqoz, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064948)
- No Kobo support, requested by at least two commenters (oa335, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44066353); founder's reply that Kobo is hard because it is proprietary — [HN](https://news.ycombinator.com/item?id=44067533)

**Raindrop.io**
- Mostly positive in this sample: "I pay for Raindrop, very useful to have someone else run it, minimal cost." (toomuchtodo, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43859461); "I've been using Raindrop and have used the Permanent Copy (offline) feature enough that I wouldn't consider doing without it." (rmwaite, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065022)
- The one worry found is paywall creep: "I'm considering moving over from Raindrop.io, but am a bit worried about basic features ending up behind a subscription." (rsaz, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069945)
- Used for what text extractors fail on: "I send links to Raindrop.io when they are anything else, basically anything the Instapaper text extractor would fail on. Things like repos, interactive charts/graphs, photographs, videos, etc." (pixelmonkey, 2025-08-16) — [HN](https://news.ycombinator.com/item?id=44925963)

**Matter**
- "The email newsletter collection is interesting but it's sort of a paywalled feature… Several other paywalled features I wasn't interested in. At the time I really wanted an iOS widget and I don't think Matter had one, so I bounced." (deinonychus, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065009)
- "I tried Matter but it lacked Android support at the time so didn't go deep into it." (gxqoz, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064948)
- Positive counter-anecdote from a paying user: "it does the core job of saving articles for reading really well." (msmithstubbs, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44070499)

**Karakeep (formerly Hoarder)**
- Most-upvoted GitHub requests (thumbs-up counts as of December 2026): share list with other user (57), force AI to use existing tags (54), Safari support (52), offline cache on mobile (52), external database support (38), bypass cookie/GDPR banners (36), local scraper using browser auth (35), "Remind me of this" (18), chat about your bookmarks (15), LLM summary of the bookmark (13) — [GitHub issues sorted by reactions](https://github.com/karakeep-app/karakeep/issues?q=is%3Aissue+sort%3Areactions-%2B1-desc)
- Offline mobile is called a dealbreaker: "I find it crucial to never be 'locked away' from my bookmarks. Knowing that I can't access them without a server connection is a dealbreaker." (venci1ty, 2025-02-28) — [GitHub #1077](https://github.com/karakeep-app/karakeep/issues/1077); "Only issue I have is that mobile app doesn't allow offline storage and viewing." (nirav72, 2024-12-24) — [HN](https://news.ycombinator.com/item?id=42504872)
- AI tag sprawl: the second most-upvoted request is to stop the model inventing new tags — [GitHub #111](https://github.com/karakeep-app/karakeep/issues/111). A flat tag list "would get out of hand quickly." (anovick, 2024-12-24) — [HN](https://news.ycombinator.com/item?id=42505202)
- Some distrust anything labelled AI: "I'm also conditioned to very quickly dismiss something that initially sounded interesting as soon as I spot those two capital letters… The presence of AI features gives me a gut feeling both of feature bloat, and that 'precision' wasn't a major focus" (Anamon, 2024-12-27) — [HN](https://news.ycombinator.com/item?id=42521753). Counter-view in the same thread: "it sounds like 'good' AI to me… it's apparently optional. What's more, it can be configured to work locally" (oneeyedpigeon, 2024-12-26) — [HN](https://news.ycombinator.com/item?id=42514084)
- Backup: "my big issue is backup - specifically, I want a dead simple way to continuously back up my links to something like S3." (maestrae, 2024-12-24) — [HN](https://news.ycombinator.com/item?id=42503814)

**Linkwarden**
- Most-upvoted GitHub requests: Android/iOS app (67), export links to HTML (53), size and resource usage (41), drag and drop (40), nested collections (40), AI integration (35), "Mark as Read" (32, still open), SQLite option (30), archive pages that require login (26), official MCP server (15, opened 2026-01-04) — [GitHub issues sorted by reactions](https://github.com/linkwarden/linkwarden/issues?q=is%3Aissue+sort%3Areactions-%2B1-desc)
- Offline: "Just wish it had offline support. That's really the main use case for me is when I'm traveling and have spotty internet." (raybb, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43860168)
- Subscription for the hosted tier: "So, I assume you want me to pay per month. No, thank you. I'd pay you $10 or $20, once, and use the app forever." (simonebrunozzi, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43874355)
- Ollama-only AI integration criticised; commenter wants an OpenAI-compatible endpoint (jychang, 2025-05-02) — [HN](https://news.ycombinator.com/item?id=43867643)
- No native Android app was a deciding factor against it: "Linkwarden looks nice, too, but when picking an option, I wanted one with a native Android app." (InsideOutSanta, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43861196)
- Wrong titles for Reddit links ("Reddit - Dive into anything") — [GitHub #878](https://github.com/linkwarden/linkwarden/issues/878)

**Self-hosted tools in general**
- "no self-hosted read-it-later tool can replace Instapaper or Pocket, as they focus on providing an exceptional reading experience in a native app that works offline. None of the self-hosted tools offer a comparable experience." (InsideOutSanta, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064987)
- One user runs four tools because none covers everything: "I found each does a bit of what I want so I now use all four." (meonkeys, 2025-05-23, on text file + Wallabag + ArchiveBox + Karakeep) — [HN](https://news.ycombinator.com/item?id=44068862)

**Omnivore (shut down November 2024)**
- "Damn they're giving under 3 weeks to export before you lose all of your data? That's insane!" (freeqaz, 2024-10-29) — [HN](https://news.ycombinator.com/item?id=41989523); "Omnivore's export leaves a lot to be desired" (darrmit, 2024-10-29) — [HN](https://news.ycombinator.com/item?id=41990481)

**Notion as a clipper**
- Only a passing mention of use, no complaint: "right now I'm using Notion with the Share feature." (Sphax, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44070988)

### Inferences
- The complaints cluster into four product requirements that hold across tools: offline access on mobile, reliable content extraction (including logged-in and paywalled pages), a trustworthy export, and pricing that matches a single core use.
- For a single-user, home-hosted app reached over Tailscale, the Karakeep #1077 complaint applies directly: the phone app is useless away from the server unless cards are cached on the device.
- "Mark as read", "Remind me of this" and "chat about your bookmarks" are open, upvoted requests in the two leading open-source tools, which suggests the resurfacing loop is still unserved there. This is an inference from issue state, not a verified feature audit of the current releases.

### Gaps
- **mymind, Fabric, Recall (getrecall.ai): no first-hand user complaints retrieved.** Product Hunt review pages were unavailable or pointed at a different product, and Trustpilot results were for unrelated apps.
- **Notion-style clippers: no complaints retrieved.**
- **Reddit (r/readwise, r/pocket, r/selfhosted, r/PKMS, r/ObsidianMD): not accessible**, so the most relevant communities are missing.
- Raindrop and Instapaper complaints are thin in this sample; that is absence of evidence, not evidence of satisfaction.
- GitHub reaction counts were read on 2026-12-25 and many of the top issues are closed, so some complaints may already be fixed. I did not verify which features have shipped.

## What do users say about saving Instagram posts and reels, TikToks and YouTube Shorts for later?

### Takeaway
First-hand evidence is sparse and comes mostly from people who built their own tools: saved social posts are not revisited, platform bookmarks are distrusted, and the workarounds are Telegram "Saved Messages", a chat with oneself, Google Docs and screenshots. On the technical side, open-source tools hit Instagram's login wall, so saved reels end up unsearchable or mis-tagged.

### Cited Findings
- "Do you ever actually check your saved posts on social media? Personally, I never do… Telegram saved messages and Google Docs were my go-tos, but they always felt messy. And in-app bookmarks? Let's be honest, I never go back to them." (technerd344, maker of Linksy, 2025-01-02) — [HN](https://news.ycombinator.com/item?id=42574028)
- "settling on sharing links to myself (Saved Messages) on Telegram. While that makes capture especially quick now I'm looking for a way to import those messages/bookmarks into org-mode." (aquariusDue, 2025-07-12) — [HN](https://news.ycombinator.com/item?id=44539966)
- "They piled up in bookmarks, open tabs and a chat with myself, and the pile got too long to be useful." (webshark79, maker of SiftLater, 2026-12-05) — [HN](https://news.ycombinator.com/item?id=50771390)
- "i just send everything into a big discord chat and then never read it." (redgreenblu3, 2025-08-23) — [HN](https://news.ycombinator.com/item?id=44993755)
- Screenshots: "I screenshot things I mean to come back to and then never look at them again. So I built this: take a screenshot and it becomes a reminder." (purirohan, maker of SnapRecaller, 2026-11-13) — [HN](https://news.ycombinator.com/item?id=50488320)
- Re-watching saved reels to extract facts is the stated pain for travel/food: "I usually just save a lot of places that I have to dig through and watch again to dig through and add to my saved Google maps lists. Because this takes me a fair bit of time when preparing for a trip…" (ryanlime, 2025-04-29) — [HN](https://news.ycombinator.com/item?id=43828439)
- Requests for a reader that handles social video: "Is there anything (preferabbly local-first…) that simply snips the article… and something that supports other media? (youtube videos, instagram reels, etc)" (jbverschoor, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064953); "Can someone suggest a good bookmarking app that can be used offline, as well as great typography and neat bookmarking of social media videos? Absolutely. At least embed and show it correctly." (Cherian, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065413)
- Walled gardens defeat bookmarking tools: "Walled gardens like facebook etc make it useless for bookmarking so I can see how pocket would be a bad fit there" (djhworld, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065807)
- What goes wrong technically in Karakeep (contributor's description, 2026-07-06): "the normal browser crawl hits Instagram's login wall and returns an empty shell… The caption and any spoken content are never stored — so the bookmark is **not searchable, not summarizable, and disappears if the post is later deleted or made private**." The proposed fix uses yt-dlp with cookies and is off by default. It has 1 thumbs-up. — [GitHub karakeep #2935](https://github.com/karakeep-app/karakeep/issues/2935)
- A November 2026 Karakeep bug report shows a saved reel about cutting chicken being tagged with construction and music tags because the stored page text belonged to unrelated posts — [GitHub karakeep #3259](https://github.com/karakeep-app/karakeep/issues/3259)
- Karakeep added an Instagram renderer and an Instagram/TikTok saved-items importer during 2026 (issues closed 2026-05-21 and 2026-08-11) — [GitHub #2836](https://github.com/karakeep-app/karakeep/issues/2836), [GitHub #3006](https://github.com/karakeep-app/karakeep/issues/3006)
- A commercial app, Ordo, says it "was born out of our own frustration of saving content and never finding them again" and sorts saved Instagram, YouTube, TikTok and web content by topic; its Product Hunt page showed no user reviews when fetched (maker statement, not user voice) — [Product Hunt](https://www.producthunt.com/products/ordo)
- Low-confidence secondary item: a Medium design case study reportedly surveyed 75 Instagram users and found the top reasons for not revisiting saves were that there is too much to scroll through and that people forget what they saved. I could not open the article (HTTP 403), so this rests on a search-result summary only. — [Medium](https://medium.com/design-bootcamp/rethinking-instagram-saved-driving-more-revisits-to-saved-content-d368c30009f2)

### Inferences
- The number of solo developers independently building "send it to a bot, get a summary card, get a morning nudge" tools in 2025–2026 (Linksy, SnapRecaller, SiftLater, ryanlime's pipeline, Ordo) is itself a signal that the pain is real for technical users. It does not show that mainstream users will pay for or keep using such a tool.
- Engagement on Instagram-specific issues in Karakeep is low (0–3 thumbs-up) compared with core requests (50+). Among self-hosters, Instagram capture looks like a minority need.
- The mis-tagging bug supports the design choice of extracting caption, on-screen text and transcript directly from the media rather than from the crawled web page.
- The user's own workaround list (screenshots, send-to-self) matches what these makers describe, so a share target plus screenshot fallback fits observed behaviour.

### Gaps
- **No first-hand quotes from ordinary Instagram, TikTok or YouTube Shorts users** (r/Instagram and app store reviews were not reachable). Almost every voice here is a developer.
- No quotes found about sending reels to oneself on WhatsApp specifically, about Notes apps, or about recipe/fitness reels specifically.
- Nothing found on TikTok favourites or YouTube Shorts / Watch Later behaviour beyond the link-rot comment.
- No reliable statistic on what share of saved posts is ever revisited. Search results mentioned an Android Police poll of 500 users about saving reels, but I could not locate or verify the source, so it is not cited.

## What do users say about AI summaries of saved content?

### Takeaway
Stated attitudes split three ways: summaries as triage and backlog-clearing are welcomed by some; summaries as a replacement for reading are rejected by people who read for pleasure or depth; and a third group reports errors and no longer trusts them. No evidence was found on which summary format users prefer.

### Cited Findings

**Accepted as triage / guilt relief**
- "I did still find one-off AI summaries to be very helpful in getting through the backlog to get me down to 0. I now stay at 0. If there is a long article I don't feel like reading, but want to know more than the headline, I will use the AI summary in my browser. That's usually good enough to absolve the guilt, without creating more guilt by adding something to the reading list." (al_borland, 2025-08-16) — [HN](https://news.ycombinator.com/item?id=44927404). The same user said earlier attempts to have LLMs process the whole Instapaper backlog in bulk did not work for them.
- "Very often we keep bookmarking the pages or videos, but we do not have time to fully read it. I am thinking of two use cases - I can ask LLM to summarize about some content - I can build up a knowledge base of my own linked pages and videos and then ask LLM about it" (sherry-ummen-zalando, 2025-01-11; 15 thumbs-up, still open) — [GitHub karakeep #863](https://github.com/karakeep-app/karakeep/issues/863)
- A summary request in Karakeep got 13 thumbs-up and was closed (implemented or resolved; not verified which) — [GitHub karakeep #523](https://github.com/karakeep-app/karakeep/issues/523)
- "I love the summaries, even if there is something blatantly erroneous." (Doug Miller, 2025-01-10, on Apple Intelligence notification summaries, used for triage) — [TidBITS comments](https://tidbits.com/2025/01/10/when-are-summaries-valuable/)
- People want LLMs to organise and query the pile, not only summarise: "vague queries against this backlog, like is there anything related to XYZ topic or aspect in the pile? What's the overall composition of this heap of links?" (bonoboTP, 2025-07-08) — [HN](https://news.ycombinator.com/item?id=44498709)

**Rejected as a substitute for reading**
- "I've never found these summaries useful… I want to experience the full arc, tone, pacing, and personality of the original… relying on AI-generated summaries is like reading SparkNotes and pretending you've read the novel… What we need isn't summarization. It's curation." (Zara Zhang, essay, 2025-06-07) — [Substack](https://zarazhang.substack.com/p/why-i-dont-read-ai-generated-summaries)
- "It feels like just reading a summary or recap instead of reading the actual full novel myself. Like it defeats the whole purpose of it." (SirMaster, 2026-05-19, said as an analogy about AI-written code, not about read-later apps) — [HN](https://news.ycombinator.com/item?id=48195838)
- "Personally, I'm concerned about what AI usage would do to my cognitive ability… I still go around reading websites and papers instead of AI summa…" (Insanity, 2026-04-30) — [HN](https://news.ycombinator.com/item?id=47963795)

**Distrust because of errors**
- "I found it suffered from the same hallucinations as the news summary gaffes." (Jeff Fischer, 2025-01-10; turned the feature off) — [TidBITS comments](https://tidbits.com/2025/01/10/when-are-summaries-valuable/)
- "they are often so abbreviated they are useless." (Marc Z, 2025-01-10) — [TidBITS comments](https://tidbits.com/2025/01/10/when-are-summaries-valuable/)
- Adam Engst's argument (2025-01-10): "The value of a summary is, within limits, proportional to the difference in length between the source and the summary." and "just because something can be summarized doesn't mean it should be." — [TidBITS](https://tidbits.com/2025/01/10/when-are-summaries-valuable/)

**Where summaries are seen as clearly useful**
- When the source is padded: "Human-written blogspam is why AI summaries and answers are remotely useful instead of just reading the original articles." (BeFlatXIII, 2025-07-21) — [HN](https://news.ycombinator.com/item?id=44636606)
- When the source is long and aggregated: "Amazon AI summaries of product reviews are extremely useful." (silbey, 2025-01-10) — [TidBITS comments](https://tidbits.com/2025/01/10/when-are-summaries-valuable/)

### Inferences
- Summaries appear best received when (a) the source is long, padded or a video that would have to be re-watched, (b) the summary is framed as a decision aid ("read, keep, or drop"), and (c) the original is one tap away. That matches Engst's length-difference rule: a 60-second reel's extracted recipe or place list has high value; a summary of a 300-word post has little.
- For Segment A (readers for pleasure), a digest card that stands in for the article is a negative. A card that helps them choose what to read fully is not.
- None of the trust complaints found concern summaries of the user's own saved items in a read-later app; they concern Apple notification summaries. Applying them to this app is an extrapolation.

### Gaps
- No first-hand user comments found on Readwise Reader's Ghostreader, Matter's or Recall's summaries specifically (a search-result summary mentioned a reviewer finding mistakes in Reader's summaries, but I could not verify the source, so it is not cited).
- **No evidence on preferred format** (bullets vs paragraph, length, key takeaways vs extracted facts). This is an open question.
- No data on whether users who read summaries go on to read the original less or more.

## What are users willing to pay, what makes them cancel, and what do self-hosters want?

### Takeaway
In this developer-heavy sample, about $120/year for a full reading suite is widely called too much for a single use, about $40/year was a tolerated Pocket Premium price, and one-time payments of $10–30 are repeatedly preferred over any subscription. Self-hosters state three motives: no subscription, data that outlives the vendor, and local or optional AI.

### Cited Findings

**Price points users mention**
- Readwise at "$120 every year" called unattractive for people who only want a reader (apparent, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44068545)
- Readwise's founder on price and regional discounts: "Reader is built for people who spend a lot of time reading and can justify it… We also have a 50% off discount for students as well folks in countries with depressed currencies (eg India, South American countries, etc)" (tristanho, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065292)
- Pocket Premium at $40/year was dropped once a free self-hosted option existed: "Hoarder has been great. Was finally able to dump my annual $40 Pocket subscription. Auto tagging using LLM works well." (nirav72, 2024-12-24) — [HN](https://news.ycombinator.com/item?id=42504872)
- One-time payment preference (four independent commenters): "I'd pay you $10 or $20, once, and use the app forever." (simonebrunozzi, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43874355); "would be cool if you offered a one-time fee (like $30). many people including me are tired of subscription" (asadm, 2025-05-24) — [HN](https://news.ycombinator.com/item?id=44077934); "I tried it last night and was ready to drop $20 to buy it, but a subscription is a hard sell for me… Subscriptions feel like baggage, instead of getting a thing I get a chore." (linsomniac, 2025-05-24) — [HN](https://news.ycombinator.com/item?id=44082046); "I'd definitely prefer a lifetime purchase, or even an option to pay to unlock new features for the next year and then keep those features forever, like GoodLinks does." (kstrauser, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44077447)
- "I've so much subscription fatigue now, I just don't try things out if needing a subscription is an inevitability. I'm happy to pay for good products, just not happy to be forced to pay a fixed rate for continued access even if my usage dwindles." (voxgen, 2025-05-25) — [HN](https://news.ycombinator.com/item?id=44087191)

**People who pay willingly, and why**
- To keep the product alive: "I'll gladly pay the price if it means preventing encrapification down the road." (brianjlogan, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065482); "I moved off Pocket a couple years ago and moved to Readwise which is great (paid was a desired feature)." (runjake, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065737)
- For permanent copies: Raindrop's Permanent Copy "is worth every penny" (rmwaite, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44065022); a user still pays for historio.us since 2011 "to keep access to all the pages I've archived… The price has been kept low enough that I can't bring myself to cancel it" (ryan29, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43863274)
- For convenience over self-hosting: "very useful to have someone else run it, minimal cost." (toomuchtodo, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43859461)

**Stated reasons for cancelling or leaving**
- Paying for a bundle while using one feature (ewoodrich, above) — [HN](https://news.ycombinator.com/item?id=44069073)
- Price hikes (cstuder on Instapaper, above) — [HN](https://news.ycombinator.com/item?id=41989607)
- Features moving behind a paywall (deinonychus on Matter; rsaz's worry about Raindrop, above) — [HN](https://news.ycombinator.com/item?id=44065009), [HN](https://news.ycombinator.com/item?id=44069945)
- Missing platform support at the time of trial: Matter without Android, Linkwarden without a native Android app (above) — [HN](https://news.ycombinator.com/item?id=44064948), [HN](https://news.ycombinator.com/item?id=43861196)
- Realising the saved pile is never used (Segment D quotes above) — [HN](https://news.ycombinator.com/item?id=44065813)
- Product stagnation (André J on Pocket, above) — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives)

**What self-hosters say they want**
- Ownership that survives the vendor: "SaaS rots faster than the bits on your spinning rust… If you don't own it, you don't own it." (rollcat, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44071915); "I'm building it primarily for my own use because I'm frustrated with all these services shutting down." (kimberli, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44068953)
- Privacy as a visible feature: Hoarder's app store listing says "Data Not Collected", noted approvingly (smcnally, 2024-12-25) — [HN](https://news.ycombinator.com/item?id=42506188)
- Local, optional, provider-agnostic AI: praise for AI that is optional and can run locally (oneeyedpigeon) — [HN](https://news.ycombinator.com/item?id=42514084); criticism of locking to one local runtime instead of an OpenAI-compatible endpoint (jychang) — [HN](https://news.ycombinator.com/item?id=43867643)
- Low resource use and simple storage: Linkwarden "size and resource usage" (41 thumbs-up) and SQLite option (30) — [GitHub](https://github.com/linkwarden/linkwarden/issues?q=is%3Aissue+sort%3Areactions-%2B1-desc); a user reports 500–950 MB RAM for 500 links (2025-05, Linkwarden thread) — [HN thread](https://news.ycombinator.com/item?id=43856801)
- Plain files as the fallback: "with a simple system made of static files and tools available out of the box on most distributions, I could make my own alternative… No DB, no framework, no fancy UI." (SansGuidon, 2025-05-02) — [HN](https://news.ycombinator.com/item?id=43868624)
- Simple backups and export (maestrae, above; Linkwarden HTML export at 53 thumbs-up) — [HN](https://news.ycombinator.com/item?id=42503814)
- Self-hosting is not universal even on HN: "Self-hosting it seems quite complicated, though. I really hope somebody will step up and offer a hosted version of it." (lxgr on Omnivore, 2024-10-29) — [HN](https://news.ycombinator.com/item?id=41987985)

**India-specific**
- The only India-specific item found is Readwise's stated 50% discount for India and other "countries with depressed currencies" — [HN](https://news.ycombinator.com/item?id=44065292)

### Inferences
- The tolerated range in this sample runs from free (self-hosted) through one-time $10–30 to roughly $40–60/year for a single-purpose reader; $120/year is accepted only by heavy readers who also use highlights and exports. This comes from about a dozen HN comments and is not a pricing study.
- Because the app in question is for personal use, the pricing evidence matters mainly as a description of what would make comparable users stay or leave: bundles, paywall creep and shutdown risk drive exits more than the absolute price does.
- A vendor offering a 50% regional discount for India suggests list prices in USD are seen as a barrier there, but no Indian user voice was found to confirm this.

### Gaps
- No survey or published willingness-to-pay data found. No churn statistics from any vendor.
- No pricing sentiment from non-technical users or from app store reviews.
- **India: no first-hand user comments found** on pricing, payment methods (for example UPI), or Android-specific behaviour.
- Current list prices of each product were not verified against vendor pricing pages in this research; the figures above are the ones users cite.

## What requests come up after the Pocket shutdown from people looking for a replacement?

### Takeaway
In the 761-comment Hacker News thread (22 May 2025) and the Product Hunt discussion, the recurring asks were: a painless import of the existing archive, offline reading in a native app, e-reader (Kobo) sync, text-to-speech, permanent copies, cross-platform support including Android, and a reader-only price tier. A visible share of commenters said they would not replace Pocket at all.

### Cited Findings
- Scale and timing: "Mozilla to shut down Pocket and Fakespot" reached 1,222 points and 761 comments on 2025-05-22 — [HN thread](https://news.ycombinator.com/item?id=44063662). Pocket went offline 8 July 2025; export ended 8 October 2025 — [Mozilla support](https://support.mozilla.org/kb/future-of-pocket)
- Alternatives named in the thread (a commenter's extraction, 2025-05-23): Instapaper, Readwise Reader, Raindrop.io, Matter, and self-hosted Wallabag, Linkding, Linkwarden, Karakeep, Omnivore, Shiori, plus Obsidian Web Clipper — [HN](https://news.ycombinator.com/item?id=44068524)
- Import with tags and history intact: a long-time user reports "just shy of 30k articles" saved and that every alternative tried "had their own issues" (arikrak, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069465). Migration reports to Karakeep were positive: "No issues with the import" (hanklazard, 2025-05-23) — [HN](https://news.ycombinator.com/item?id=44069685)
- Some will not migrate at all: "all my articles are stuck in pocket. and im not gonna transition them out. too much work." and "Alternatives are always rug pulling left and right." (André J, "1yr ago") — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives)
- Offline plus cross-platform sync: Juha-Matti Santala's post on leaving Pocket asks for a reader on both Android and iOS that syncs saved articles for offline use (as summarised in search results; the post itself was not fetched) — [hamatti.org](https://hamatti.org/posts/mozilla-is-shutting-down-pocket-what-next/)
- Kobo / e-reader sync (four or more independent commenters; quotes in the segments section) — [HN](https://news.ycombinator.com/item?id=44074635). Workarounds cited: Readeck's OPDS catalog read through KOReader (sloped, 2025-05-01) — [HN](https://news.ycombinator.com/item?id=43858924); Instapaper later announced a Kobo integration (HN story dated 2025-07-23) — [HN](https://news.ycombinator.com/item?id=44658127)
- Text-to-speech for driving (rfonseca) — [HN](https://news.ycombinator.com/item?id=44069520)
- A reader-only price tier (apparent; ewoodrich) — [HN](https://news.ycombinator.com/item?id=44068545)
- Open source as protection against another shutdown: "I wish Mozilla would open-source Pocket so it could be made into a self-hostable option." (InsideOutSanta, 2025-05-22) — [HN](https://news.ycombinator.com/item?id=44064987)
- Android: one user found Instapaper to be "(maybe was) only iPhone" after switching to Android (mikesabat, 2025-06-03; this is the commenter's impression and is not verified) — [HN](https://news.ycombinator.com/item?id=44176023); Readwise's founder points Android e-ink owners (Boox, Meebook, Daylight) to Reader — [HN](https://news.ycombinator.com/item?id=44067533)
- New uses for the exported archive: a post about profiling oneself with an LLM from saved Pocket links reached 534 points (2025-07-07) — [HN thread](https://news.ycombinator.com/item?id=44489803)
- A dissenting view that the category is obsolete: "With search and search history so powerful and handy, when did we go back to a bookmark or pocket saved item? Now with AI it's even more irrelevant" (namegulf, 2025-05-24) — [HN](https://news.ycombinator.com/item?id=44077822)
- Where people went (anecdotal mentions only, not counts): Instapaper, Readwise Reader, Raindrop.io ("I'm switching to Raindrop.io", Konrad Caban), Karakeep, Wallabag, Obsidian Web Clipper — [Product Hunt](https://www.producthunt.com/p/pocket/pocket-users-what-s-your-plan-b-let-s-talk-alternatives), [HN thread](https://news.ycombinator.com/item?id=44063662)

### Inferences
- Pocket refugees asked for continuity (import, offline, e-reader, TTS), not for AI. The only AI-flavoured asks in these threads were semantic recall over the archive and help processing the backlog.
- Two shutdowns in eight months (Omnivore in November 2024, Pocket in July 2025) made longevity and export a selection criterion. A self-hosted, open-format personal app answers that concern by design.
- The shutdown also prompted a noticeable number of people to admit they never read their saves. For them the replacement they describe is a habit change, or a tool that forces the list to shrink.

### Gaps
- r/pocket and r/readwise migration threads were not accessible, so the largest body of replacement requests is missing.
- No vendor-published migration numbers were found (for example how many Pocket users moved to Instapaper, Readwise or Karakeep).
- Sentiment from the second half of 2026 is thin: most Pocket-related material dates from May–September 2025. The 2026 items found are GitHub issues and Show HN launches rather than user discussions.
