# Discord Soundboard for Raycast

Search every soundboard sound you can use (Discord defaults plus every server you're in) and play it in your current voice channel, through Discord desktop's local RPC socket.

Soundboard RPC (`GET_SOUNDBOARD_SOUNDS`, `PLAY_SOUNDBOARD_SOUND`) is private and undocumented. The calls are lifted from [buzs/ulanzi-discord-enhanced](https://github.com/buzs/ulanzi-discord-enhanced), so expect them to break when Discord changes them.

## Setup

1. Create an application at <https://discord.com/developers/applications>.
2. Under **OAuth2**, add the redirect `http://localhost:30910` exactly, then copy the **Client ID** and reset/copy the **Client Secret**. Nothing listens on that port; the token exchange just requires a registered redirect.
3. Unapproved apps can only use RPC for their owner and listed testers, so your own account works as-is.
4. `npm install && npm run dev` loads the extension into Raycast. Paste the ID and secret into the preferences it asks for.
5. The first run shows Discord's consent popup. After that the token is cached in Raycast's LocalStorage, refreshed, and re-authorized silently if needed.

## Usage

**Discord Play Soundboard** is the only command: a 6-column grid of cards grouped by server (Discord's defaults last), with Recently Played on top and a server filter in the search bar. ↵ plays and keeps Raycast open (Esc to leave); ⌘↵ plays and closes it. Emoji are Twemoji (what Discord renders) or the server's custom emoji from Discord's CDN.

You must be connected to a voice channel; otherwise Discord's error is shown as a toast.

## Notes

- Each command run opens one socket and authenticates once (~100 ms); the list view reuses it for every play.
- Only the IPC socket transport is implemented, not the `ws://127.0.0.1:6463` fallback.
- `npm run build` / `npm run typecheck` check everything; `src/discord.ts` is the whole RPC client.
