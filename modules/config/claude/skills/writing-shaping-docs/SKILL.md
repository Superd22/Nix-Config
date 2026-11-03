---
name: writing-shaping-docs
description: Write a shaping description (e.g. a Linear project description) a colleague who hasn't followed the project could hear read aloud in under 5 minutes, or improve, compare or audit an existing draft.
disable-model-invocation: true
---

# Write a shaping description

Goal: a text you could read out loud to a colleague who hasn't followed the project, in under 5 minutes (roughly 700 words at most), that leaves them understanding what we're building and why. How well it reads aloud is a main quality criterion.

## 1. Read the ticket graph, read-only

- Start from whatever the user points at: a project, a Wayfinder map issue, a doc. For a project, use `get_project` (with resources). For a map issue, use `get_issue` with relations, then list its sub-issues.
- Respect any source the user excludes, such as a description they've already rewritten. Don't read it, even for cross-checking.
- Follow linked documents, sub-issues and related issues until you understand the problem, the decisions, any impact or ROI analysis, and the open points.
- Read the comments on every ticket. The resolution comment is the decision, and it overrides the question in the description.
- Open the research findings behind a decision (research docs, analytics notes) when they might hold a number that sharpens a risk or the ROI. Summaries often drop the figure that makes a point land.
- Never edit any of it. The rewrite lives elsewhere.

## 2. Find the essence first

Before writing, put the project in one sentence you'd say out loud. Ex: "We display stock levels, locally and worldwide, wherever users pick parts." Everything you write must serve that sentence.

## 3. The relevance test

For every sentence, ask: if I removed this, would my colleague misunderstand what we're building or why, or expect or trust the wrong thing? If not, cut it.

- A detail belongs only where it explains something. Name a system where it causes a problem, not in the context. Name a place where it makes an example concrete, not in a list.
- Numbers are optional. Keep one only where it changes how seriously the listener takes a point, such as a risk or the ROI.
- Cut screenshots, tables, data models, technical notes, history, evidence links, and how numbers were calculated.
- Cut cosmetic UI (colours, layout, hover mechanics). Keep any UI element that tells the user something they'd otherwise miss. Ex: an icon showing another country has stock, or greying out parts with nothing on the shelf.
- State how fresh the data is when it affects how much users trust it. Ex: "Stock refreshes every hour from NetSuite."

## 4. Simplify without changing scope

Every simplification must still mean what the tickets decided. Check each one for:

- **Scope**: one warehouse or a whole country, local or worldwide.
- **Count**: one control or two, one number or several.
- **Who**: who can see it, who does the next step.

Ex: "available in the local warehouse" is wrong when the decision shows a country total split by warehouse in the detail.

## 5. The read-aloud test

Read every sentence as if you were saying it on a call.

- You can say it in one breath. Split anything longer.
- No parentheses or asides that you'd skip when speaking. Make them their own sentence or cut them.
- No symbols or shorthand you can't say: arrows, slashes, ticket IDs mid-sentence. Put links and ticket IDs at the end of a line.
- Numbers you can say naturally, with no strings of figures.
- It flows from one point to the next. Each section starts from where the last one ended.

## 6. Structure

Use plain section titles, prose and short numbered lists.

**Context**: the real-world flow only. Describe what happens in the business, defining basic objects as you go. Say who does what and where. No systems, numbers, usage shares or feature description here. Ex: "When we need to repair a lift, we create a repair request and, if required, add spare parts to it. Adding spare parts can happen in two places: 1. Engineers can add parts directly when creating the repair request in the app. 2. Ops managers can assign a catalog part in the admin after the request has been created."

**Problems**: a numbered list. For each problem, give the cause, then what goes wrong for us in practice, then a concrete example if it helps. Ex: "Ops managers and Engineers don't have NetSuite access, so they can't see the stock levels when they order a part. As a result, they contact Supply to get an estimate, creating communication overhead."

**Why now**: the return on investment. In one or two sentences, set what we gain (money, time, volume) against the effort.

- If the tickets contain an impact or ROI analysis, state its outcome with its real numbers.
- If not, look for a figure in the tickets or research that could stand in, such as a count of duplicate orders or of requests to another team.
- If there's none, give your own view and say plainly that it's subjective. Then add one line on how we could get the number. Ex: "No impact analysis was done. Subjectively, it's a small feature, and ordering right should save us far more than it costs. Counting last year's purchase orders on duplicate SKUs in NetSuite would put a number on it."
- Never fall back on "people asked for it" or "the data is already there" as the reason.

**What we're building**: a numbered list of what users will see.

- If it helps, open with one short line saying where it applies. Keep it as simple as possible.
- Phrase each item from the user's side. Use nested items for options or axes.
- Define terms in their own short sentence. Ex: "Available means in stock in one of our warehouses and not reserved. Dropship locations don't count."
- Give concrete examples of options when they make an item clearer.
- Add one line of links to prototypes if they exist.

**Not in this project**: short bullets. Phrase them as what the user should not expect. Ex: "Ordering a part that is available elsewhere won't always result in a transfer. You still need to talk to Supply." Put the ticket link at the end of the line.

**Risks**: one line each, only real threats to the outcome. Use a number when it shows how big the threat is. Ex: "SG Ops mostly order outside repair requests. If they don't open the picker before ordering, the problem stays in SG."

**How we'll know it works**: prefer what our systems already record over asking people. Subjective signals come last. Ex: "Fewer purchase orders on a SKU whose duplicate had stock at the time." If the tickets settled on subjective signals only, still propose signals our systems already record, and label them as a suggestion that departs from the decision.

**Open questions**: only if the tickets leave something open that a listener would ask about. One line each.

## 7. Style

- Write the way you talk: "we", short sentences, everyday words, little bold.
- No tables unless you're comparing several items across several attributes and prose would really fail.
- Keep the figures and names you use exactly as in the tickets. Never invent anything. A subjective view must always be labelled as one.

## 8. Probe before delivering

- Re-read as a listener and ask the questions they would: Can I do this? Who does the next step? Does this widen or narrow what I see? How fresh is this? If the tickets don't answer one that matters, list it under Open questions.
- Fix any sentence of yours that could be heard two ways.
- Re-check the Context for numbers and systems, and remove them.
- Re-check every item in What we're building and Not in this project. Rewrite it as something a user would say or notice, not as a spec.
- Check the length: if reading it aloud would take more than 5 minutes, cut again.

## 9. Deliver

- Write the rewrite in chat first.
- When improving someone else's draft, keep their wording and put your additions in bold so they can see what changed.
- When asked to compare or audit someone's draft, go section by section and group findings under three headings:
  - What's better in theirs.
  - What drifts from the tickets: scope changes, merged or split decisions, departures from settled choices.
  - What's missing that a listener needs. Flag claims that aren't in the tickets as unsourced, not wrong, since the author may know them. Offer to merge.
- When the user asks for a document, put the whole text in a doc artifact and apply later feedback by editing only the affected sections.
