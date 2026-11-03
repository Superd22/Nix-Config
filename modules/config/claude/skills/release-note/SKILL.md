---
name: release-note
description: Write and post a WeMaintain release announcement in Slack #global-release - an English post with annotated screenshots, then French and Hong Kong Chinese thread replies with their own localized screenshots. Use whenever the user wants to announce, communicate, present or "do the comms" for something shipped in the Admin, client platform, engineer app or Salesforce; asks for a release note, launch message, global-release post or feature announcement; or says a project, milestone or PR is live and people should know. Also use when they ask to draft, translate or screenshot an existing announcement.
---

# Release note for #global-release

You produce one Slack announcement in English with an annotated screenshot, plus a French and a Hong Kong Chinese version posted as thread replies, each with a screenshot of the UI in that language. Nothing is posted until the user has read all three in this conversation and said go.

The post goes to every office. Ops plan their week around what it says. So the post is held to two rules that override style:

1. **Only what is live, for the people reading it.** If a capability isn't deployed to prod and switched on for that audience, it is not in the post: no "coming next", no "first step", no "stay tuned", no roadmap. Older posts in the channel do this; we don't.
2. **Every sentence is checked.** Each claim traces to something you looked at this session: a screenshot, the code, the release, the flag, the Linear issue. A claim you can't trace gets cut, not softened.

Read `references/house-style.md` before drafting. It has the skeleton, real examples from Marine and Georgia, and the FR / zh-HK conventions.

## 1. Find out what shipped

Start from whatever the user gave you (a Linear project, PRs, a feature name) and collect:

- **Linear project** (if any): description, milestones, issues and their states. It tells you the *why* and who asked for it. Only issues that are Done *and* deployed count as scope. Keep the post non-technical unless the user asks otherwise: Linear is context, its wording is not the post's wording.
- **Deployed, not just merged.** For each PR, confirm the release that carries it: backend and wm-front cut `release x.y.z` commits/tags (`git tag --contains <sha>`, or the GitHub release list); for the engineer app note the first app version that has it, since engineers must update.
- **Feature flags.** Search the diff for flag keys and read their prod state and targeting in LaunchDarkly. Flag off → the feature isn't released; stop and tell the user. Targeted to a subset (a country, a role) → the post names that subset. Don't toggle a flag unless the user explicitly asks in this conversation.
- **Audience and pings.** Default channel `#global-release` (`CE3DP3695`) with `<!channel>`. Ask the user only for what you can't find: who to thank, which team to ping.

If anything here contradicts what the user believes is live, say so before doing more work.

## 2. Capture screenshots, in three languages

Screens show the feature where people meet it, in the order they use it. Usually 1–3 screens; more means the post is trying to say too much.

**Web (Admin, client platform)**: use claude-in-chrome (invoke the `claude-in-chrome` skill first). Staging is fine and safer for opening forms, but staging can run ahead of prod: check that every element in the shot exists in the prod release, and crop out anything that doesn't. Never submit or change data in prod to get a shot.
- Language: the web apps read `localStorage['wm-locale']`. Set it to `en-GB`, `fr-FR`, `zh-Hant-HK` in turn (`javascript_tool`), reload, retake the same screens.
- Use `zoom` with `save_to_disk: true` on the region for a sharp crop; screenshots land in a `claude-chrome-screenshots-*` temp folder, copy them to your scratchpad with clear names (`en-1-link.png`, `fr-1-link.png`, …).

**Engineer app**: the `argent` MCP (iOS simulator / Android emulator) is configured in `~/wmtn/tech-app/.mcp.json`, so its tools only load in a session started there. If they're in your tool list, drive it yourself. Otherwise, start a headless session in tech-app. An Agent sub-agent won't work: it inherits your MCP servers, not tech-app's.

```bash
cd ~/wmtn/tech-app && claude -p "<brief>" --allowedTools "mcp__argent__*,Read,Bash" --output-format text
```

Run it with `run_in_background`, since it takes minutes. Write the brief as if for a colleague who knows nothing about this release:
- which screens to reach and how to get there (role, menu, test site), and which state each screen should be in
- the three languages, `en-GB`, `fr-FR` and `zh-Hant-HK`, with the same screens in each. The app follows the device language (`RNLocalize`), so it switches the simulator language between rounds.
- read `.claude/skills/argent-device-interact/SKILL.md` first; navigate, never submit or change data
- save PNGs to an absolute path in your scratchpad, named `<lang>-<n>-<what>.png`, and print the list of paths at the end

Read the PNGs it returns before using them. If a screen is wrong, send a follow-up brief rather than accepting it.

What the brief and you need to know about this machine:
- argent's tool-server needs Xcode, not the Nix SDK: start the headless session with `DEVELOPER_DIR=/Applications/Xcode-26.5.0.app/Contents/Developer` (check the real path with `ls -d /Applications/Xcode*.app`) and call simctl as `/usr/bin/xcrun`. A tool-server started without it keeps failing on taps ("SimulatorKit could not be loaded"); if you started it, kill it and re-run.
- The simulator usually holds a Debug build with the Expo dev client, loading JS from whatever Metro the user runs. To show released code, serve it from a worktree on the right branch with `CI=1 npx expo start --port <free port>` and point the app at it: `/usr/bin/xcrun simctl openurl booted "exp+tech-app://expo-development-client/?url=http%3A%2F%2Flocalhost%3A<port>"`. Don't touch Metros you didn't start; when done, point the app back at the user's port and stop yours.
- The user signs in; never type credentials. The app has its own language picker on the Profile screen. The feed is a WebView, so taps there go by coordinates, and the simulator keyboard may be AZERTY: paste text instead of typing.

Keep customer personal data out of frame where you can (crop, or pick a test site).

Staging data isn't prod data: a data migration run in prod may not have run on staging, so a staging shot can contradict the post (a duplicate that prod no longer has). Prefer prod for the web, read-only: type in a field to open a picker, screenshot, then Cancel; never send or save. Move the mouse out of the frame before `zoom`.

## 3. Annotate

One composite image per language, because a Slack message carries one file.

1. Copy `assets/annotate-template.html` into a scratchpad folder per language, next to that language's PNGs. Set `lang`, write the header, step captions and callout tags in that language. Ring and tag positions are percentages of the image, so they carry over between languages when the crops are the same size.
2. Ring the thing to click or notice; put the tag beside or below it, never on top of the control it points at. One or two rings per screen.
Crop with `sips -c <h> <w> --cropOffset <y> <x>`, and never pass `0` as the offset: sips ignores a zero offset and crops from the centre. Use `1`.
3. Render: `scripts/render.sh <page.html> <out.png>` (headless Chrome, 2x, cropped to content). Look at the PNG with Read and fix overlaps, then re-render. Expect two or three passes.
4. Publish the English page as an Artifact (load `artifact-design` first; pass the PNGs through `files`) so the user has a link to the walkthrough. `open` the three PNGs locally so the user sees them.

Captions follow rule 2 like the post does: describe what the screen shows, nothing it doesn't.

## 4. Draft the English post

Follow the skeleton in `references/house-style.md`. UI labels appear exactly as on screen. Then build a **claim ledger**: every sentence of the post, and the evidence for it.

| Claim | Evidence |
|---|---|
| "a *Mark as fixed* link sits under _Link item / Create request_" | en-1-link.png |
| "the customer gets a certificate" | `services/…/certificate…ts:42`, PR #6243 in release 5.1063.0 |
| "visible to all CSMs" | flag `audit-report-line-admin-fix` on in prod, no targeting |

Cut rows with no evidence. Then reread the post for anything that points at the future ("next", "soon", "first step", "will", "more to come", ":eyes:" used as a tease) and remove it.

## 5. Translate

Write the French and zh-HK versions from the verified English, not from scratch, so they say the same things and no more. They are written for colleagues, not machine-translated:
- UI labels come verbatim from the locale catalogs listed in `references/house-style.md`, and must match the localized screenshot.
- Domain words follow the conventions there (technicien, appareil, devis; 升降機, 技術員).
- Each opens with its flag line (`:flag-fr: Version française`, `:flag-hk: 繁體中文版本`). Keep the same mentions and thanks.

## 6. Review in the conversation

Show the user, in this order:
- destination (channel, mentions, who is thanked) and the facts from step 1 (releases, flag state, app version)
- the English post, exactly as it will be sent
- the claim ledger
- the French and zh-HK posts
- the three PNG paths (already opened) and the artifact link

Then stop and wait. Apply edits and show the changed text again. Only an explicit go ("post it", "send") moves to step 7; approval of the draft is not approval to post if the flag is still off.

## 7. Post

Slack drafts can't hold images, so the post goes out directly, as the user. For each message: `slack_get_file_upload_url` (exact byte size from `wc -c`, alt text in that language) → `curl -X POST "$URL" -H 'Content-Type: image/png' --data-binary @file` (assign the URL to a shell variable, byte-for-byte) → `slack_complete_file_upload`.

1. English: `channel_id` + `initial_comment` = the post.
2. Get the parent `ts`: `slack_read_channel` with `limit: 3`, match your message.
3. French, then zh-HK: same upload with `thread_ts` = parent ts.

Read the thread back and confirm three messages, three images. Report the permalink. If a draft of the same post exists in Slack, remind the user to delete it.
