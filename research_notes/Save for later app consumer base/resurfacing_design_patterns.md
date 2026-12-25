# Design patterns that get people to return to saved content and read it (as of 25 December 2026)

Reading notes for the report writer:

- Evidence labels used throughout: **[measured]** = peer-reviewed study or a published experiment with numbers; **[vendor]** = a company's own claim or documentation; **[opinion]** = practitioner or press commentary.
- "Via search summary" means I saw the finding in a search-result summary and did not open the primary paper. Treat those figures as needing a check before they are quoted in a final report.
- Research budget was spent mostly on search, with one primary page read in full (Readwise docs). Two fetches failed (Duolingo's KDD paper came back as unreadable PDF; the Glasp article returned HTTP 403).
- The strongest evidence is on notifications, streaks, spacing/testing and AI summary errors. The weakest is on read-later products themselves: almost no vendor publishes return-to-read rates.

## 1. How do existing products resurface saved content, and what results do they report?

### Takeaway
Only Readwise documents its resurfacing mechanics in detail (a small daily batch, weighted random selection, decaying resurfacing probability, per-source frequency tuning, optional spaced-repetition "Mastery"). I found no product in this category that publishes measured return-to-read or retention results, so the category's effectiveness claims are vendor marketing or user anecdote.

### Cited Findings

**Readwise (the best-documented model)**
- [vendor, docs read 2026-12-25] Daily Review selection is weighted by document size: with 500 total highlights, a 100-highlight book has a 20% chance of appearing and a 5-highlight document 1%. After a highlight is shown, its chance of resurfacing "drops significantly". — [Readwise docs: Reviewing Highlights](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- [vendor, docs read 2026-12-25] Frequency can be tuned per source type or per document ("Frequency Tuning"), from settings, the library, or the review card itself. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- [vendor, docs read 2026-12-25] Mastery (spaced repetition) uses recall-probability half-lives rather than fixed due dates. Initial half-lives: "soon" 7 days, "later" 14 days, "someday" 28 days. Cards whose recall probability falls to 50% or lower become candidates for the latter half of the Daily Review, lowest probability first. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- [vendor, docs read 2026-12-25] Two review modes: one highlight at a time (prioritises unprocessed highlights; actions are Discard or Keep) and a scroll mode showing all on one page. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- [vendor, docs read 2026-12-25] Delivery is email plus app; email can be set to "Never" while the review stays available in the app. Themed Reviews can be scheduled on set weekdays or monthly. "Themed Connections" turns on automatically at 100 highlights and by default sends five highlights each Saturday. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- [vendor, undated, via search summary] Readwise's help centre calls its algorithm "a bit of a black box" compared with Anki or SuperMemo; Mastery cards typically return in about one to four weeks depending on feedback and queue size. — [Readwise help: algorithm](https://help.readwise.io/article/26-how-does-the-readwise-spaced-repetition-algorithm-work); [Readwise blog: spaced repetition and active recall](https://blog.readwise.io/hack-your-brain-with-spaced-repetition-and-active-recall/)
- [user anecdote, via search summary] A user describes the daily email as "3-5 of your favourite quotes". The docs page I read does not state a default count. — [Readwise App Store listing/reviews](https://apps.apple.com/app/id1476885528)

**Pocket**
- [fact, 2025] Mozilla shut Pocket down on 8 July 2025; export ended 8 October 2025 and, per Mozilla, export was disabled and data queued for deletion as of 12 November 2025. — [Mozilla support](https://support.mozilla.org/en-US/kb/future-of-pocket); [TechCrunch, 22 May 2025](https://techcrunch.com/2025/05/22/mozilla-is-shutting-down-read-it-later-app-pocket)
- [secondary, via search summary; page itself returned 403 to me] Pocket never published a global save-to-read rate. The widely repeated "82% of saved items are never read" figure has no traceable source. The only Pocket data point is a 2013 Fast Company piece reporting that open rates for saved articles ranged from roughly 10% to over 80% depending on the author. — [Glasp: Save now, read never](https://glasp.co/articles/save-now-read-never)

**Matter**
- [opinion/review, undated in my results] A MacStories reviewer notes that in Matter's queue articles "stack up, hiding older stories under layers of new material", and that they manage this by periodically bulk-deleting. Matter's "Weekly Roundup" is staff-curated stories, not a resurfacing of the user's own saves. — [MacStories: Matter review](https://www.macstories.net/reviews/matter-a-fresh-take-on-read-later-apps/)

**Recall (getrecall.ai)**
- [vendor/reviews, via search summary] Recall summarises saved content into a self-organising knowledge base and generates quiz questions from saved material on a spaced-repetition schedule. Product Hunt showed 4.7 from 42 reviews; reviewers mostly praise summaries and quick capture. No retention or review-completion data is published. — [Product Hunt reviews](https://www.producthunt.com/products/recall-20/reviews); [G2](https://www.g2.com/products/recall-recall/reviews)

**Snipd and Blinkist**
- [vendor/reviews, via search summary] Snipd offers AI notes on the main takeaways of a user's highlights, and users mention weekly email summaries; I found no evidence of a daily recap. — [Product Hunt: Snipd](https://www.producthunt.com/products/snipd)
- [vendor, via search summary] Blinkist's Daily Pick is one free, handpicked summary per day. It is new content, not resurfacing of the user's own saves. — [Blinkist App Store listing](https://apps.apple.com/US/app/id568839295)

### Inferences
- The Readwise pattern is the one to copy structurally: a small fixed batch, probabilistic selection with a recency penalty, one-tap feedback that changes future frequency, and a "discard" path so the pool shrinks. It is documented, long-lived and has a paying user base, but that is survival evidence, not a measured effect.
- Matter's and Pocket's default (newest-first queue with no resurfacing) is the documented failure pattern: older saves get buried. An app whose job is "come back and read" should not make a reverse-chronological list the primary surface.
- Because no competitor publishes return rates, the app should instrument its own: share of cards opened within 7 and 30 days of saving, digest open rate, and taps through to source.

### Gaps
- No published, measured return-to-read or retention figures found for Readwise, Matter, Instapaper, Recall, mymind, Glasp, Snipd, Shortform or Blinkist.
- mymind's "serendipity" feature, Glasp's resurfacing, Kindle highlight emails, Shortform and Instapaper's current queue/digest features: my searches returned nothing usable. These are unresearched here, not confirmed absent.
- The 2013 Fast Company/Pocket data was not opened; it is known to me only through Glasp's secondary description.
- Recall's current feature set was not verified on getrecall.ai itself. Note that an unrelated app, "Recall: Flashcards & FSRS", shares the name.

## 2. What does research say about notification and digest effectiveness?

### Takeaway
The best controlled evidence favours a few predictable batches per day over a constant stream, and shows that removing notifications entirely backfires. I found no rigorous study that sets an optimal number of items per digest, compares daily with weekly digests, or compares email with push for this use case.

### Cited Findings
- [measured, 2019] Fitz, Kushlev, Jagannathan, Lewis, Paliwal and Ariely, "Batching smartphone notifications can improve well-being", *Computers in Human Behavior* 101: 84-94. Randomised field experiment, 237 participants in India, two weeks, four schedules. Batching three times a day (9am, 3pm, 9pm) left people feeling more attentive, productive, in a better mood and more in control of their phones than the control, and they unlocked their phones less. Hourly batching had few benefits. — [Paper PDF](https://static1.squarespace.com/static/57a40c19414fb54f51f8095f/t/614a55faa7b89e25f4e48ad1/1632261627146/2019+Fitz+Batching.pdf); [Duke Scholars record](https://scholars.duke.edu/display/pub1402953)
- [measured, 2019, authors' commentary] In the same study, receiving no notifications at all hurt well-being by increasing fear of missing out; three-a-day was described as the "middle way". — [Springer Nature community post by the authors](https://communities.springernature.com/posts/batching-notifications-can-improve-attention-well-being-and-productivity)
- [measured, 2014; small sample] Pielot, Church and de Oliveira, in-situ study of 15 phone users over one week: 63.5 notifications per day on average, mostly messengers and email, typically viewed within minutes whether or not the phone was silent. — [MobileHCI 2014 paper](https://ic.unicamp.br/~oliveira/doc/MHCI2014_An-in-situ-study-of-mobile-phone-notifications.pdf)
- [measured, 2020, via search summary] Yancey and Settles (Duolingo), "A Sleeping, Recovering Bandit Algorithm for Optimizing Recurring Notifications", KDD 2020. The algorithm applies a recency penalty so a template recently sent to a user is less likely to be sent again, to counter novelty wearing off. Reward is counted only if a lesson is completed within two hours of the notification. — [Paper](https://research.duolingo.com/papers/yancey.kdd20.pdf); [Eugene Yan's summary](https://eugeneyan.com/writing/push/)
- [vendor interview, undated in my results] A Duolingo growth lead told First Round Review that notification copy was "ripe for testing" and that the most personalised version won. — [First Round Review](https://review.firstround.com/the-tenets-of-a-b-testing-from-duolingos-master-growth-hacker)
- [vendor benchmark, 2025] Batch's benchmark of 10,000 apps and sites reports Android push opt-in falling from 85% to 67% in one year, which it attributes to Android 13 requiring explicit permission. — [Batch benchmark](https://batch.com/blog/case-studies/benchmark-notifications-push-crm-mobile)
- [vendor benchmark, 2025, secondary] Airship's median Android opt-in reportedly fell from 71.3% (2023) to 59.5% (2024) to 53.3% (2025). This comes from a third party's summary of Airship's report. — [Admiral Media summary](https://admiral.media/push-notification-strategy-mobile-apps/?format=markdown); original: [Airship 2025 benchmarks PDF](https://growth.airship.com/rs/313-QPJ-195/images/Airship-2025-Push-Notification-Benchmarks-EN.pdf?version=0)
- Conflict: Batch (67%) and Airship (53.3%) give different 2025 Android opt-in figures; the methods and app mixes differ. Both agree the trend is downward.

### Inferences
- A single-user app has no opt-in funnel problem, but the same person can still mute the channel. The Fitz result suggests the digest should arrive at a fixed, predictable time and that the app should send nothing else.
- The Fitz study was run in India, which matches this user's likely context (the design brief prices AI in rupees), so its generalisability concern is smaller here than usual.
- Duolingo's recency-penalty finding implies the digest notification text should vary and name the actual content (a card title), not repeat a fixed "Your daily digest is ready".
- Phones already deliver about 60 or more notifications a day (2014 figure, likely higher now), so one more generic notification competes poorly. Specific content in the notification body is the cheapest differentiator.

### Gaps
- No study found on the optimal number of items per digest. Readwise's small daily batch and its five-item weekly "Themed Connections" are product conventions, not tested optima.
- No controlled comparison found of daily versus weekly digests, or email versus push, for returning to saved content.
- No benchmarks found linking send frequency to opt-out or uninstall rates.
- The numeric results of the Duolingo bandit paper (lift in lessons or retention) could not be read: the PDF did not parse.
- Mehrotra et al.'s work on notification receptivity, content and timing, and Pielot's later timing studies, were not retrieved. Best time of day for a reading digest is therefore unsupported here.

## 3. What does research on reading and learning say about summary formats?

### Takeaway
Evidence supports short, scannable, front-loaded content with detail deferred to a second screen on mobile, and supports retrieval practice plus spacing for remembering. There is no direct evidence on whether bullets beat a narrative gist for digest cards, and the one measured study on AI summaries and click-through (in search, not in a personal library) found that summaries roughly halve clicks to the source.

### Cited Findings
- [measured, reported by NN/g; dates not confirmed in my retrieval] An earlier cloze-test study found comprehension of 39.18% on desktop versus 18.93% on a phone-sized screen, where 60% is the threshold for text being easy to understand. NN/g's own later study with multiple-choice quizzes found no practical difference between mobile and desktop, but noted mobile reading gets harder as content complexity rises. The two results conflict; the methods differ. — [NN/g: mobile content comprehension](https://www.nngroup.com/alertbox/mobile-content-comprehension.html); [UX Magazine summary](https://uxmag.com/articles/why-reading-on-mobile-is-uniquely-challenging)
- [evidence-based guidance] NN/g's recommendation for mobile is to focus on essential content, write directly and concisely, format for scanning, and defer secondary information to secondary screens (progressive disclosure), with Wikipedia's mobile layout as the example. — [NN/g: defer secondary content for mobile](https://www.nngroup.com/articles/defer-secondary-content-for-mobile/); [NN/g: mobile content](https://www.nngroup.com/articles/mobile-content/)
- [measured, review] Practice tests are more beneficial for learning than restudying, across a meta-analysis of practice testing; rereading is the usual (and demanding) control condition. — [Karpicke, 2025 review of retrieval-based learning](https://learninglab.psych.purdue.edu/downloads/2025/2025_Karpicke_Retrieval_Based_Learning_Review.pdf)
- [measured, via search summary] Replication work on Karpicke and Roediger (2008): once information can be recalled, repeated testing enhances learning whereas restudying does not, though a later replication attributes part of the restudy null result to the between-subjects design. — [Soderstrom, Kerr and Bjork](https://sites.lifesci.ucla.edu/psych-bjorklab/wp-content/uploads/sites/13/2016/11/soderstorm_kerr.pdf)
- [measured, via search summary; attribution to this exact paper not verified] A meta-analysis of spaced retrieval practice found no significant difference between expanding and uniform spacing schedules (g = 0.034), and reports that more spacing is not always better. — [Educational Psychology Review meta-analysis](https://link.springer.com/10.1007/s10648-020-09572-8)
- [review, 2022] Nature Reviews Psychology review on spacing and retrieval practice as the two best-supported learning strategies. Listed in search; not opened. — [Nature Reviews Psychology](https://www.nature.com/articles/s44159-022-00089-1)
- [measured, 22 July 2025] Pew Research Center, browsing data from 900 US adults for March 2025 (68,879 Google searches, 12,593 with an AI summary): users clicked a traditional result in 8% of visits with an AI summary versus 15% without; clicked a link inside the summary in 1% of visits; and were more likely to end the session after a page with a summary. Google disputes the methodology. — [Pew Research Center](https://www.pewresearch.org/short-reads/2025/07/22/google-users-are-less-likely-to-click-on-links-when-an-ai-summary-appears-in-the-results/)

### Inferences
- The card should work as the complete reading experience for most saves, because the Pew data suggests a summary usually replaces the original. For this app that is the intended outcome (the user's pain is never reading saves at all), but it raises the cost of a wrong summary (see section 6).
- Progressive disclosure maps directly onto a three-layer card: a one-line gist visible in the feed, key points or steps on tap, and the source one more tap away.
- The uniform-versus-expanding finding means a simple fixed-interval resurfacing schedule is defensible; a full SM-2 or FSRS scheduler is not needed for a first version.
- The testing effect is about remembering, not about returning. A question-style prompt on a resurfaced card ("What was the trick for X?") is supported for retention, but nothing here shows quizzes make people open the app more.
- The Pew result comes from web search, where intent is to get an answer and leave. Transfer to a personal library of self-chosen saves is plausible but unproven.

### Gaps
- No direct study found comparing bullet key points with a narrative gist for comprehension or re-engagement on mobile.
- No evidence found for an ideal card length or the "60-second" target; that figure is a product choice.
- No study found on whether a summary of a user's own saved item increases or decreases later reading of the original.
- Cepeda et al.'s optimal-gap figures (2006, 2008) were not retrieved, so no specific interval ratios are cited.

## 4. What organisation schemes work with low effort?

### Takeaway
Research on personal information management shows people prefer a single location (folders) over multiple tags and rarely use tags for retrieval even when they have applied them, which argues against asking the user to tag. Evidence for automatic tagging, topic clustering, queue caps, expiry and unread counts is thin or absent.

### Cited Findings
- [measured, 2013, via abstract] Bergman, Gradovitch, Bar-Ilan and Beyth-Marom, "Folder versus tag preference in personal information management", JASIST 64(10): 1995-2012. Two experiments (75 Gmail users; 23 Windows 7 users asked to tag files for two weeks, then five weeks of free choice). Both found a strong preference for folders over tags for storage and retrieval; when people did classify items multiple ways, they rarely used that for retrieval. — [RePEc record](https://ideas.repec.org/a/bla/jamist/v64y2013i10p1995-2012.html)
- [measured, 2012, via search summary] Voit et al. (CHI 2012) report a study finding no significant performance difference between tagging and folders for organising or re-finding. — [Voit et al., CHI 2012](https://graz.elsevierpure.com/files/2709096/CHI2012_Voit_et_al.pdf)
- [measured, 2014, via search summary] Jones, Wenning and Bruce found people persistently prefer navigating or browsing as the way to return to files, emails and web pages. — cited in [Bergman and Whittaker, The Science of Managing Our Digital Stuff](https://academic.oup.com/mit-press-scholarship-online/book/22884)
- [measured, emerging field] Digital hoarding research (first dedicated study Sweeten et al., 2018) defines it by constant acquisition, difficulty discarding and clutter. A 2025 *Journal of Documentation* paper identified three avoidance-related information behaviours as aggravating factors. The field has small samples and no agreed scale. — [Journal of Documentation 2025 (Crossref)](https://api.crossref.org/works/10.1108%2FJD-01-2024-0004); [Wikipedia: Digital hoarding](https://en.wikipedia.org/wiki/Digital_hoarding)
- [opinion] Psychologist Larry Rosen (press interview) says a large unread pile produces stress and that clearing thousands of items feels too daunting, so ignoring it feels easier. This is expert opinion, not a study. — [Upworthy](https://www.upworthy.com/psychologists-explain-what-the-number-of-unread-emails-in-your-inbox-reveals-about-your-personality)
- [opinion/review] Matter's queue buries older saves under new ones; the reviewer copes by bulk deleting. — [MacStories](https://www.macstories.net/reviews/matter-a-fresh-take-on-read-later-apps/)

### Inferences
- Manual tagging is effort the user is unlikely to repay through retrieval. One automatically assigned topic per card (a single "place", folder-like) fits the Bergman finding better than many tags.
- Because people prefer browsing to searching when re-finding, question-style search should sit beside a browsable topic view, not replace it.
- The hoarding literature (discarding is the hard part) and Readwise's Discard/Keep review suggest building the discard decision into the resurfacing flow, where it costs one tap, instead of expecting a separate clean-up session.
- No evidence supports showing a total unread count. Given the avoidance findings, the lower-risk choice is to show only today's small batch count.

### Gaps
- No controlled study found on unread badge counts and avoidance or guilt; only press commentary.
- No evidence found on queue caps, automatic expiry or snooze in read-later apps.
- No user study found comparing AI auto-tagging or topic clustering with manual organisation.
- Bergman et al. and the hoarding papers were read as abstracts only.

## 5. What habit-formation mechanisms apply, and what are the downsides of streaks?

### Takeaway
Habit research supports tying the behaviour to a stable daily cue and expects formation to take months and vary widely. Streaks raise short-term retention in Duolingo's own experiments, but peer-reviewed work indicates a broken streak makes people likelier to quit, so streaks are a poor fit for a low-pressure reading app.

### Cited Findings
- [measured, 2010] Lally et al., *European Journal of Social Psychology*: 96 participants chose a behaviour to repeat daily for 84 days, each tied to a daily cue. Median time to automaticity was 66 days, with a range of 18 to 254 days. — [UCL news](https://www.ucl.ac.uk/news/2009/aug/how-long-does-it-take-form-habit); [University of Surrey interview with Lally](https://www.surrey.ac.uk/news/does-it-really-take-66-days-form-habit-we-asked-expert-dr-pippa-lally?googsrc=ai-uk)
- [third-party critique] One close reading argues the 66-day figure is a median drawn from the 39 participants with good curve fits, i.e. the successful minority. Contested interpretation. — [The Behavioral Scientist](https://www.thebehavioralscientist.com/?p=8902)
- [measured, 2015] Stawarz, Cox and Blandford, "Beyond Self-Tracking and Reminders" (CHI 2015): a 4-week study of cue types and positive reinforcement plus a review of 115 habit apps, producing guidelines that favour contextual cues and implementation intentions ("after X, I will Y") over reminders and self-tracking alone. — [Paper](https://researchgate.net/profile/Katarzyna-Stawarz/publication/278405715_Beyond_Self-Tracking_and_Reminders_Designing_Smartphone_Apps_That_Support_Habit_Formation/links/55803b6c08ae15c822d24253/Beyond-Self-Tracking-and-Reminders-Designing-Smartphone-Apps-That-Support-Habit-Formation.pdf)
- [vendor experiment, undated in my results] Duolingo: separating the daily goal from the streak produced a 3.3% relative increase in Day-14 retention, a 1% increase in daily active learners and a 10.5% increase in the share of daily learners on a streak within 20 days. — [Duolingo blog: Improving the streak](https://blog.duolingo.com/improving-the-streak)
- [vendor experiment, undated in my results] Duolingo's Streak Wager raised Day-1, Day-7 and Day-14 retention with statistical significance, Day-7 by 14%. — [Duolingo: How streaks keep learners committed](https://making.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals)
- [measured, 2023, via secondary summary] Silverman and Barasch, *Journal of Consumer Research*: users who break a streak are more likely to stop using the platform entirely; users often treat extending the streak as more important than the underlying activity; and knowing a streak can be repaired reduces motivation to keep it. — [The Decision Lab](https://thedecisionlab.com/insights/consumer-insights/streak-creep-the-perils-of-too-much-gamification); [Psychology Today, June 2023](https://www.psychologytoday.com/us/blog/ulterior-motives/202306/how-broken-streaks-sap-motivation)
- [opinion] Gamification consultant Yu-kai Chou argues long streaks shift from pride to anxiety and obligation and recommends capped streaks (e.g. a 7-day streak that completes and resets). Peloton pairs a weekly streak with its daily one. — [Yu-kai Chou](https://yukaichou.com/gamification-analysis/streak-design-gamification-motivation-burnout/)

### Inferences
- The digest should be anchored to a routine the user names at setup (morning tea, commute), with the notification timed to it. That is the contextual-cue design Stawarz et al. recommend, and it matches the Lally protocol where every behaviour was tied to a cue.
- Expect weeks to months before the check becomes automatic; early drop-off is not proof the design failed.
- Duolingo's streak gains are relative lifts measured on a product whose users want daily practice. For reading saved items, a missed day carries no real cost, so the Silverman and Barasch downside (quit after a break) outweighs the benefit. If any streak-like feedback is used, a weekly, forgiving count ("4 cards read this week") is the safer form.
- The reward that matters is the content itself being useful. A short "done for today" end state gives closure without a score.

### Gaps
- The Silverman and Barasch paper was not read directly; its findings are known through two secondary summaries.
- Claims that streaks cause anxiety rest on practitioner commentary; I found no controlled measurement.
- I could not confirm from the text that Stawarz et al. say reminders actively undermine habit formation; the retrieved material supports only "contextual cues work better than reminders alone".
- No habit-formation study found that is specific to reading or read-later behaviour.

## 6. What are the known failure modes of AI summaries, and how do products mitigate them?

### Takeaway
Large 2025 studies found that a large minority of AI-generated summaries and answers contain significant problems, with sourcing errors and overgeneralisation the most documented types. Published mitigations (source links, quoting, lower temperature) are recommended by researchers, but I found no measurement showing how much they reduce user over-trust.

### Cited Findings
- [measured, October 2025] EBU-coordinated, BBC-led study: public service media in 18 countries reviewed more than 3,000 answers from ChatGPT, Copilot, Gemini and Perplexity in 14 languages. 45% of answers had at least one significant issue; about a fifth had major accuracy problems (invented or outdated details); about a third had serious sourcing errors (missing, misleading or incorrect attribution). — [The Register, 24 Oct 2025](https://theregister.com/2025/10/24/bbc_probe_ai_news); [TV Technology](https://www.tvtechnology.com/news/major-study-finds-high-levels-of-mistakes-in-ai-generated-news-summaries)
- [measured, February 2025] The BBC's earlier study found 51% of AI answers about the news had significant issues. — [The Register, 12 Feb 2025](https://www.theregister.com/2025/02/12/bbc_ai_news_accuracy/?td=rt-3a)
- Conflict in my retrieval: one search summary states the later study's comparable figure as 37% (versus the BBC's 51%) while the headline figure is 45%. These are probably different denominators (BBC-only versus all broadcasters), but I did not confirm this in the report itself.
- [survey, 2025, via search summary] A companion BBC survey found 42% of UK adults say they trust AI to produce accurate summaries. — [Security Management](https://www.asisonline.org/security-management-magazine/latest-news/today-in-security/2025/october/ai-assistant-news-inaccuracies/)
- [measured, April 2025] Peters and Chin-Yee, "Generalization bias in large language model summarization of scientific research", *Royal Society Open Science*: 10 LLMs, 4,900 summaries. LLM summaries were nearly five times more likely than human-written ones to contain broad generalisations (OR = 4.85). A typical error turns "was effective in this study" into "is effective". Prompting models to avoid inaccuracies made overgeneralisation about twice as likely. Newer models tended to do worse; Claude had the highest generalisation accuracy among those tested. The authors suggest lower temperature and benchmarking for generalisation. — [arXiv preprint](https://arxiv.org/abs/2504.00025v1); [Utrecht University news](https://www.uu.nl/en/news/most-leading-chatbots-routinely-exaggerate-science-findings)
- [press release figure, unverified against the paper] Up to 73% of summaries from some models contained inaccurate conclusions. — [EurekAlert](https://www.eurekalert.org/news-releases/1083402)
- [measured, July 2025] When an AI summary is present, people click through to sources about half as often (8% versus 15%), and click citations inside the summary in 1% of visits. — [Pew Research Center](https://www.pewresearch.org/short-reads/2025/07/22/google-users-are-less-likely-to-click-on-links-when-an-ai-summary-appears-in-the-results/)

### Inferences
- The Pew 1% citation-click figure means a source link alone does little to counter over-trust, because people rarely follow it. Verification aids have to be on the card: a verbatim quote, a video timestamp or a slide number beside each key point lets the user check without leaving.
- Peters and Chin-Yee's finding that "be accurate" prompts backfire suggests the summarisation prompt should constrain form (keep the source's tense, quantities, hedges and scope; quote numbers verbatim) and run at low temperature, not ask for accuracy in general terms.
- This app's highest-risk inputs are the ones with lossy extraction: OCR of carousel slides, sampled reel frames and Whisper transcripts. A card should say what it was built from ("caption + 6 slides", "audio transcript only") so the user knows when to distrust it. This is my inference from the error studies, not a tested pattern.
- For "steps" content (recipes, how-tos), a dropped or reordered step is the costly error. Showing step count and linking each step to its slide or timestamp is the matching mitigation.
- The EBU and BBC studies test assistants answering questions from the open web. Summarising one supplied document is an easier task, so those error rates are an upper-bound warning, not a prediction for this app.

### Gaps
- No measured evidence found that citations, confidence flags or timestamps reduce over-trust or increase checking.
- No study found on error rates for summarising multimodal social posts (carousels, reels) specifically.
- No documentation retrieved on how Recall, Readwise Ghostreader, Snipd or Glasp present provenance for their AI summaries.
- The EBU report and the *Royal Society Open Science* paper were not opened in full; figures come from press coverage and abstracts.

## 7. What concrete recommendations follow for card layout, feed organisation and resurfacing?

### Takeaway
The evidence supports a small, predictable daily batch delivered at a time tied to an existing routine, cards built in three layers with on-card provenance, a single automatic topic per card, and a one-tap keep-or-discard decision at each resurfacing, without daily streaks or a total unread count. Most of these are inferences from adjacent evidence; the app should measure its own return rates.

### Cited Findings
Each recommendation lists the evidence it rests on; all sources are cited in full in sections 1 to 6.

**Card layout**
- Three layers: one-line gist in the feed; key points or steps on tap; source one further tap. Basis: NN/g guidance to focus on essentials and defer secondary content on mobile. — [NN/g](https://www.nngroup.com/articles/defer-secondary-content-for-mobile/)
- Put a checkable anchor beside each key point (verbatim quote, timestamp, slide number) and a line stating what the card was built from. Basis: users click summary citations in 1% of visits, so a bare source link is not enough. — [Pew, July 2025](https://www.pewresearch.org/short-reads/2025/07/22/google-users-are-less-likely-to-click-on-links-when-an-ai-summary-appears-in-the-results/)
- Generate summaries at low temperature with form constraints (keep tense, numbers, hedges and scope). Do not rely on a general "be accurate" instruction. Basis: Peters and Chin-Yee, 2025. — [arXiv](https://arxiv.org/abs/2504.00025v1)

**Feed organisation**
- Assign one topic per card automatically and offer a browsable topic view next to question search. Do not ask the user to tag. Basis: strong preference for a single location over tags, and for browsing when re-finding. — [Bergman et al., 2013](https://ideas.repec.org/a/bla/jamist/v64y2013i10p1995-2012.html)
- Make "Today" (the current batch) the home screen, not a newest-first list of everything. Basis: newest-first queues bury older saves (reviewer observation, not a study). — [MacStories](https://www.macstories.net/reviews/matter-a-fresh-take-on-read-later-apps/)
- Show today's batch size, not a lifetime unread total. Basis: weak; avoidance-related behaviours aggravate digital hoarding, and press-level expert opinion on backlog stress. — [Journal of Documentation 2025](https://api.crossref.org/works/10.1108%2FJD-01-2024-0004)

**Resurfacing**
- One digest notification a day at a fixed time the user ties to a routine; no other notifications. Basis: predictable batching improved attention, mood and sense of control, and zero notifications backfired; contextual cues support habit formation. — [Fitz et al., 2019](https://static1.squarespace.com/static/57a40c19414fb54f51f8095f/t/614a55faa7b89e25f4e48ad1/1632261627146/2019+Fitz+Batching.pdf); [Stawarz et al., 2015](https://researchgate.net/profile/Katarzyna-Stawarz/publication/278405715_Beyond_Self-Tracking_and_Reminders_Designing_Smartphone_Apps_That_Support_Habit_Formation/links/55803b6c08ae15c822d24253/Beyond-Self-Tracking-and-Reminders-Designing-Smartphone-Apps-That-Support-Habit-Formation.pdf)
- Vary the notification text and name a real card in it. Basis: Duolingo's recency penalty on repeated templates and its finding that personalised copy won. — [Yancey and Settles, KDD 2020](https://research.duolingo.com/papers/yancey.kdd20.pdf); [First Round Review](https://review.firstround.com/the-tenets-of-a-b-testing-from-duolingos-master-growth-hacker)
- Keep the batch small (about three to five cards; five is Readwise's default for its weekly themed email) with a clear end state. Basis: product convention only. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- Select cards by weighted random choice with a sharp drop in probability after a card is shown, mixing new saves with older ones. Basis: Readwise's documented mechanism. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights)
- On each resurfaced card offer one-tap Keep, Later (roughly 7, 14 or 28 days) and Discard. Basis: Readwise's Discard/Keep flow and half-life tiers; fixed intervals are defensible because expanding schedules showed no advantage over uniform ones. — [Readwise docs](https://docs.readwise.io/readwise/docs/faqs/reviewing-highlights); [spaced retrieval meta-analysis](https://link.springer.com/10.1007/s10648-020-09572-8)
- Optionally phrase a resurfaced card as a question before revealing the gist. Basis: retrieval practice beats restudying for retention. — [Karpicke, 2025](https://learninglab.psych.purdue.edu/downloads/2025/2025_Karpicke_Retrieval_Based_Learning_Review.pdf)
- No daily streak. If progress is shown, use a weekly count with no penalty for gaps. Basis: broken streaks raise the chance of quitting. — [Silverman and Barasch via The Decision Lab](https://thedecisionlab.com/insights/consumer-insights/streak-creep-the-perils-of-too-much-gamification)

### Inferences
- The order of confidence is: predictable batched notification and no streaks (controlled or peer-reviewed evidence), then layered cards and single-topic organisation (established guidance and PIM studies), then batch size, selection weighting and hiding unread totals (convention or weak evidence).
- A single-user app cannot A/B test, but it can log save date, digest opens, card opens, source taps and discard rate, and let the user adjust batch size and time. That closes the gap the literature leaves.
- The 60-second card is likely to replace the original for most items. That is acceptable for this user's stated goal, provided the card makes its own reliability visible.

### Gaps
- None of these recommendations has been tested as a combined design in a read-later product; no such study was found.
- Batch size, digest timing and the value of question-phrased cards for return visits (as opposed to memory) have no direct evidence.
