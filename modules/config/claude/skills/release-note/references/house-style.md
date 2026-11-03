# #global-release house style

Read this before drafting. Examples are real posts from #global-release (channel `CE3DP3695`), trimmed. Marine and Georgia write the best ones; copy their structure and tone, not their "coming next" sections (see "What we drop").

## Contents
1. Skeleton
2. What makes the good ones good
3. What we drop
4. Examples (EN)
5. French conventions
6. Hong Kong Chinese conventions
7. Slack mrkdwn gotchas

## 1. Skeleton

```
Hello <!channel> :wave:

:rocket: *<Title: who can now do what, where>*
<1–2 lines: the problem, in the words of the people who had it.>

:new: *What's new*
→ <where to find it> : <what you can do>
→ ...

:zap: *Why it matters*
→ <concrete effect on someone's day: fewer calls, faster quote, no more X>
→ ...

:bulb: *Good to know*
→ <limits, conditions, who sees it, app version, what to do if it looks wrong>

Thanks <@dev> for this one :raised_hands: Any question, reply in this thread!
```

Variations seen and fine to use: Georgia's `>` blockquote lines with `.` spacer lines between sections; `:mega:` instead of `:wave:`; a `:werocket:` call-to-action line ("Engineers, on your next request, leave a comment…"); targeted pings (`<!subteam^…>`, named people) instead of `<!channel>` when only one team cares; `:iphone: Available from App version 1.430.0` for app features.

## 2. What makes the good ones good

- **Title says who + what + where.** "CSMs can now mark insurance items as fixed from the Admin". Not "New feature: insurance fix".
- **Problem first, in ops words.** Marine's inventory post: "Often the one they pick has zero stock while a duplicate has stock on hand." A reader recognises their own day.
- **What's new = navigation + action.** Every bullet says where to click ("In *Insurance items › Detailed list*, open an item") with the UI label exactly as it appears on screen, in bold or italics.
- **Why it matters = outcomes, not features.** "Fewer false SOS, so fewer calls to managers" beats "Improved notification reliability".
- **Good to know = the edges.** What it doesn't cover, who sees it, what can't be undone, which app version, where to report problems.
- **Thanks by name.** Devs and the person who asked for it. Ping the people who were waiting on it.
- **Short.** One screen in Slack. No paragraph longer than two lines.

## 3. What we drop (even though older posts do it)

- **"Coming next", "stay tuned :eyes:", "first step", "more to come", "very shortly", roadmap bullets.** Matthieu's Quote Composer post lists four unreleased features; Marine's inventory post ends with "we want to show this in the admin and the app, stay tuned". We don't. If it isn't live in prod for the people reading, it isn't in the post, not even as a hint. A teased feature becomes a promise someone in ops plans around.
- **Engineering words.** No PR, flag, migration, endpoint, backend, sync, event, service names. "Integrations (e.g. La Poste / Intent) see the defect closed" is the furthest we go, and only when it's verified.
- **Unverified numbers.** "-15/20% SOS so far" is great *if* it comes from a dashboard you checked this session. Otherwise cut it.
- **Machine-translation tone in the threads.** The bot replies ("Alerte de panne d'unité indisciplinée", "Quoi de neuf") read as auto-translated. Ours read like a colleague wrote them.

## 4. Examples (EN)

### Marine: inventory in Looker (good structure; last bullet is the kind of tease we drop)
```
Hi <!channel>

:rocket: *Check the inventory levels <https://…/dashboards/383|directly in Looker>*
You can now see the inventory levels in all our locations for all our SKUs directly in Looker.

:new: *What's new*
→ Use the filters to find the SKU you're looking for
→ Check the inventory level in your location, or even in all our locations across the globe

:zap: *Why it matters*
→ Our parts catalogue has many duplicate SKUs for the same physical part. When Ops raise a parts request, they can't tell the duplicates apart, so they pick one more or less at random. Often the one they pick has zero stock while a duplicate has stock on hand. Seeing inventory will cut the unnecessary lead time
→ If the supplier gives us several weeks of lead time and we have the part in another country, we can transfer it in a few days :runner:

:bulb: *Good to know*
→ ~This is just a first step, we want to show this directly in the admin and the app, stay tuned~  ← dropped
```

### Georgia: request details in the app
```
Hello <!channel>,
*Request details have been redesigned in the Engineers App.* Engineers can now find the *request history and its conversation in the App*.
.
:new: *What's new?*
>  → Information is now *organised into 3 tabs*: Overview, Items, Activity
>  → *Collect multiple parts in a single action* instead of one by one
>  → *Activity* tab: follow the complete history of a request, add comments, mention teammates with *@name*
.
:zap: *Why this matters*
> → No more searching through calls, messages, or Slack conversations to understand what's happening on a request
.
:werocket: Engineers, on your next request, leave a comment, mention a teammate, and keep the conversation where everyone can find it
.
:iphone: New features available in the Engineers' App, from the *App version 1.430.0*
```

### Hocine: SOS alarms on Android (good "Good to know": platform, update needed, behaviour edges)
```
:rotating_light: *SOS warnings are now impossible to miss on Android*
Almost every SOS is a false alarm: the engineer is fine, but their phone is in their pocket and the two warnings before the SOS are silent notifications.

:new: *What's new*
→ Both SOS warnings now ring like an alarm clock, even when the phone is on silent or in Do Not Disturb
→ The last warning (5 min before the SOS) keeps ringing until the engineer taps it
...
:bulb: *Good to know*
→ Android only, engineers need to update the app
→ The alarm stops with a tap or a swipe. Only SOS warnings ring in Do Not Disturb
```
(The original said "iOS is next"; we'd drop that.)

### David via Claude: Mark as fixed (the reference run for this skill)
```
Hello <!channel> :wave:

:rocket: *CSMs can now mark insurance items as fixed from the Admin*
Many insurance items stay open even though one of our mechanics already fixed the defect, because nobody answered the defect question during the visit. You can now close them yourself.

:new: *What's new*
→ In *Insurance items › Detailed list*, open an item: a *Mark as fixed* link sits under _Link item / Create request_
→ *Pick the visit the work was done in*: the done visits on that unit are listed, newest first, with the worksheet one click away
→ No visit fits? Choose *Fixed outside a task*, then set the date, the mechanic and a short note explaining why
→ Every item in the group is fixed at once, and the customer gets a certificate, just like after an engineer fix

:zap: *Why it matters*
→ The "To fix" list stops filling up with work that's already done
→ Customers get the certificate for work we did

:bulb: *Good to know*
→ It *can't be undone*. You'll need to tick a confirmation box before the button turns on
→ The link only shows when no item in the group is fixed yet
→ You'll see a warning if a repair request is ongoing or a visit is in progress on the unit

Thanks <@U0216SBNYHF> for this one :raised_hands: Any question, reply in this thread!
```
The first draft had "Photos on the certificate are coming next :eyes:"; David cut it before posting. That cut is rule 2 of this skill.

## 5. French conventions

Opening line of the thread reply: `:flag-fr: Version française`

Section headers: `:new: *Les nouveautés*` · `:zap: *Pourquoi c'est important*` · `:bulb: *Bon à savoir*` · closing `Une question ? Répondez dans ce fil !`

Vocabulary used by the French teams (check the catalog when a UI label is involved, it wins):
- engineer / mechanic → *technicien*
- unit → *appareil*
- request → *demande* (ops say *DT*; use *demande* unless the UI says otherwise)
- visit → *visite*; visit worksheet → *questionnaire de visite*
- quote → *devis*; contracted rate list / SOR → *BPU*
- shutdown → *appareil à l'arrêt* / *arrêt*
- Admin, App, Salesforce, Looker stay as is

UI labels come from `~/wmtn/wm-front/apps/wm-admin/src/assets/i18n/fr-FR.json` (Admin), `~/wmtn/wm-front/apps/wm-front/src/assets/i18n/fr-FR.json` (client platform), `~/wmtn/tech-app/libs/tech/shared/i18n/utils/src/lib/locales/fr-FR/messages.po` (engineer app). Look up the English label, quote the French one exactly. Martin Calitz's Dilap thread reply is a good model of tone.

## 6. Hong Kong Chinese conventions

Opening line of the thread reply: `:flag-hk: 繁體中文版本`

Traditional characters, Hong Kong written usage (not Mainland Simplified, not Taiwan phrasing). Section headers: `:new: *新功能*` · `:zap: *為何重要*` · `:bulb: *注意事項*` · closing `如有任何問題，請在此討論串回覆！`

- Keep product names in English: Admin, App, Salesforce, Looker, WeMaintain.
- UI labels from the `zh-Hant-HK` catalogs, same paths as French (`zh-Hant-HK.json`, `zh-Hant-HK/messages.po`). If a label is untranslated in the catalog, the screen shows English, so the text uses the English label too.
- Lift = 升降機, escalator = 扭梯, engineer = 技術員/工程師 (use what the catalog uses), request = 工作請求 or the catalog's term, quote = 報價.
- Use full-width punctuation (，。：！？「」) in Chinese sentences.

## 7. Slack mrkdwn gotchas

- `<!channel>` in API text; `@channel` is not a mention when posted through the API.
- People: `<@U…>` with the ID from `slack_search_users`. Groups: `<!subteam^S…>`.
- `*bold*`, `_italic_`, `~strike~`. No `**`, no `#` headings, no markdown tables.
- Links: `<https://url|label>`.
- `→` arrows and `•` bullets render as typed. `>` at line start makes a quote block.
