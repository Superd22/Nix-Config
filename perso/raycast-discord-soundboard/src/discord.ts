import { getPreferenceValues, LocalStorage } from "@raycast/api";
import { randomUUID } from "node:crypto";
import { existsSync } from "node:fs";
import net from "node:net";
import os from "node:os";
import path from "node:path";

// Discord's local RPC, over the desktop client's IPC socket. Soundboard commands are private
// (undocumented) and lifted from buzs/ulanzi-discord-enhanced, so expect them to break someday.

const OAUTH_TOKEN_URL = "https://discord.com/api/oauth2/token";
// Must be registered verbatim under OAuth2 → Redirects of the Discord application.
export const REDIRECT_URI = "http://localhost:30910";
const SCOPES = ["rpc", "rpc.voice.read", "rpc.voice.write"];
const TOKEN_KEY = "discord-token";
const REQUEST_TIMEOUT_MS = 10_000;
const CONSENT_TIMEOUT_MS = 120_000;

enum Op {
  Handshake = 0,
  Frame = 1,
  Close = 2,
  Ping = 3,
  Pong = 4,
}

export type SoundboardSound = {
  sound_id: string;
  name: string;
  guild_id: string; // "0" for Discord's default sounds
  emoji_name?: string | null;
  emoji_id?: string | null;
  volume?: number;
  user_id?: string;
  available?: boolean;
  [key: string]: unknown;
};

export type Guild = { id: string; name: string; icon_url?: string | null };

type StoredToken = { accessToken: string; refreshToken?: string; expiresAt: number };

type RpcMessage = {
  cmd?: string;
  evt?: string | null;
  nonce?: string | null;
  data?: Record<string, unknown> & { code?: number; message?: string };
};

export class DiscordError extends Error {
  constructor(
    message: string,
    readonly code?: number,
  ) {
    super(message);
  }
}

type Preferences = { clientId: string; clientSecret: string };

function credentials(): Preferences {
  const { clientId, clientSecret } = getPreferenceValues<Preferences>();
  return { clientId: clientId.trim(), clientSecret: clientSecret.trim() };
}

function socketCandidates(): string[] {
  const dirs = [process.env.XDG_RUNTIME_DIR, process.env.TMPDIR, os.tmpdir(), "/tmp"].filter((d): d is string => !!d);
  return [...new Set(dirs)].flatMap((dir) => Array.from({ length: 10 }, (_, i) => path.join(dir, `discord-ipc-${i}`)));
}

function encode(op: Op, payload: unknown): Buffer {
  const json = JSON.stringify(payload);
  const buf = Buffer.alloc(8 + Buffer.byteLength(json));
  buf.writeInt32LE(op, 0);
  buf.writeInt32LE(Buffer.byteLength(json), 4);
  buf.write(json, 8);
  return buf;
}

class RpcClient {
  private socket: net.Socket | null = null;
  private buffer = Buffer.alloc(0);
  private pending = new Map<string, { resolve: (data: unknown) => void; reject: (err: Error) => void }>();
  private onReady: (() => void) | null = null;

  constructor(private readonly clientId: string) {}

  async connect(): Promise<void> {
    const candidates = socketCandidates().filter((p) => existsSync(p));
    if (candidates.length === 0) throw new DiscordError("Discord isn't running (no discord-ipc socket found).");
    let lastError: unknown;
    for (const candidate of candidates) {
      try {
        await this.connectTo(candidate);
        return;
      } catch (err) {
        lastError = err;
      }
    }
    throw lastError instanceof Error ? lastError : new DiscordError("Couldn't connect to Discord.");
  }

  private connectTo(socketPath: string): Promise<void> {
    return new Promise((resolve, reject) => {
      const socket = net.createConnection(socketPath);
      const timer = setTimeout(() => {
        socket.destroy();
        reject(new DiscordError(`Discord didn't answer the handshake on ${socketPath}.`));
      }, REQUEST_TIMEOUT_MS);
      socket.once("error", (err) => {
        clearTimeout(timer);
        reject(err);
      });
      socket.once("connect", () => socket.write(encode(Op.Handshake, { v: 1, client_id: this.clientId })));
      socket.on("data", (chunk) => this.onData(chunk));
      socket.once("close", () => this.onClose());
      this.onReady = () => {
        clearTimeout(timer);
        this.rejectHandshake = null;
        this.socket = socket;
        socket.removeAllListeners("error");
        socket.on("error", () => socket.destroy());
        resolve();
      };
      this.rejectHandshake = (err) => {
        clearTimeout(timer);
        socket.destroy();
        reject(err);
      };
    });
  }

  private rejectHandshake: ((err: Error) => void) | null = null;

  private onData(chunk: Buffer) {
    this.buffer = Buffer.concat([this.buffer, chunk]);
    while (this.buffer.length >= 8) {
      const op = this.buffer.readInt32LE(0);
      const len = this.buffer.readInt32LE(4);
      if (this.buffer.length < 8 + len) return;
      const body = this.buffer.subarray(8, 8 + len).toString("utf8");
      this.buffer = this.buffer.subarray(8 + len);
      let msg: RpcMessage;
      try {
        msg = JSON.parse(body);
      } catch {
        continue;
      }
      this.onMessage(op, msg);
    }
  }

  private onMessage(op: Op, msg: RpcMessage) {
    if (op === Op.Ping) {
      this.socket?.write(encode(Op.Pong, msg));
      return;
    }
    if (op === Op.Close) {
      // Handshake refused, e.g. an unknown client_id.
      const reason = msg.data?.message ?? (msg as { message?: string }).message ?? "Discord closed the connection.";
      this.rejectHandshake?.(new DiscordError(`Handshake refused: ${reason} (check the Client ID preference)`));
      return;
    }
    if (msg.cmd === "DISPATCH" && msg.evt === "READY") {
      this.onReady?.();
      return;
    }
    if (!msg.nonce) return;
    const waiter = this.pending.get(msg.nonce);
    if (!waiter) return;
    this.pending.delete(msg.nonce);
    if (msg.evt === "ERROR")
      waiter.reject(new DiscordError(msg.data?.message ?? "Discord RPC request failed.", msg.data?.code));
    else waiter.resolve(msg.data);
  }

  private onClose() {
    this.rejectHandshake?.(new DiscordError("Discord closed the connection during the handshake."));
    this.socket = null;
    for (const waiter of this.pending.values()) waiter.reject(new DiscordError("Discord closed the connection."));
    this.pending.clear();
    client = null;
  }

  request<T>(cmd: string, args: Record<string, unknown> = {}, timeoutMs = REQUEST_TIMEOUT_MS): Promise<T> {
    const socket = this.socket;
    if (!socket) return Promise.reject(new DiscordError("Not connected to Discord."));
    const nonce = randomUUID();
    return new Promise<T>((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(nonce);
        reject(new DiscordError(`Discord didn't answer ${cmd}.`));
      }, timeoutMs);
      this.pending.set(nonce, {
        resolve: (data) => {
          clearTimeout(timer);
          resolve(data as T);
        },
        reject: (err) => {
          clearTimeout(timer);
          reject(err);
        },
      });
      socket.write(encode(Op.Frame, { cmd, args, nonce }));
    });
  }

  close() {
    this.socket?.end(encode(Op.Close, {}));
  }
}

async function exchangeToken(params: Record<string, string>): Promise<StoredToken> {
  const { clientId, clientSecret } = credentials();
  const res = await fetch(OAUTH_TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ client_id: clientId, client_secret: clientSecret, ...params }),
  });
  const body = (await res.json()) as {
    access_token?: string;
    refresh_token?: string;
    expires_in?: number;
    error?: string;
    error_description?: string;
  };
  if (!res.ok || !body.access_token) {
    const detail = body.error_description ?? body.error ?? res.status;
    const hint =
      body.error === "invalid_client" ? " (Client Secret doesn't match the Client ID; reset it and paste again)" : "";
    throw new DiscordError(`OAuth token exchange failed: ${detail}${hint}`);
  }
  const token = {
    accessToken: body.access_token,
    refreshToken: body.refresh_token,
    expiresAt: Date.now() + (body.expires_in ?? 604800) * 1000,
  };
  await LocalStorage.setItem(TOKEN_KEY, JSON.stringify(token));
  return token;
}

async function loadToken(): Promise<StoredToken | null> {
  const raw = await LocalStorage.getItem<string>(TOKEN_KEY);
  if (!raw) return null;
  try {
    return JSON.parse(raw) as StoredToken;
  } catch {
    return null;
  }
}

export async function forgetToken() {
  await LocalStorage.removeItem(TOKEN_KEY);
}

async function authorize(rpc: RpcClient, prompt: "none" | "consent"): Promise<StoredToken> {
  const { clientId } = credentials();
  const { code } = await rpc.request<{ code: string }>(
    "AUTHORIZE",
    { client_id: clientId, scopes: SCOPES, prompt },
    prompt === "consent" ? CONSENT_TIMEOUT_MS : REQUEST_TIMEOUT_MS,
  );
  return exchangeToken({ grant_type: "authorization_code", code, redirect_uri: REDIRECT_URI });
}

async function authenticate(rpc: RpcClient) {
  let token = await loadToken();
  // Each fallback is tried in turn: cached token → refresh token → silent re-authorize → consent popup.
  if (token && token.expiresAt - Date.now() < 60_000 && token.refreshToken) {
    token = await exchangeToken({ grant_type: "refresh_token", refresh_token: token.refreshToken }).catch(() => null);
  }
  if (token) {
    try {
      await rpc.request("AUTHENTICATE", { access_token: token.accessToken });
      return;
    } catch {
      await forgetToken();
    }
  }
  token = await authorize(rpc, "none").catch(() => authorize(rpc, "consent"));
  await rpc.request("AUTHENTICATE", { access_token: token.accessToken });
}

let client: RpcClient | null = null;
let connecting: Promise<RpcClient> | null = null;

// One authenticated connection per command run; Raycast tears the process down afterwards.
export function getClient(): Promise<RpcClient> {
  if (client) return Promise.resolve(client);
  if (!connecting) {
    connecting = (async () => {
      const rpc = new RpcClient(credentials().clientId);
      await rpc.connect();
      try {
        await authenticate(rpc);
      } catch (err) {
        rpc.close();
        throw err;
      }
      client = rpc;
      return rpc;
    })().finally(() => {
      connecting = null;
    });
  }
  return connecting;
}

export function disconnect() {
  client?.close();
  client = null;
}

export async function getSounds(): Promise<SoundboardSound[]> {
  const rpc = await getClient();
  const data = await rpc.request<SoundboardSound[] | { sounds?: SoundboardSound[] }>("GET_SOUNDBOARD_SOUNDS");
  const sounds = Array.isArray(data) ? data : (data?.sounds ?? []);
  return sounds.filter((s) => typeof s?.sound_id === "string");
}

export async function getGuilds(): Promise<Guild[]> {
  const rpc = await getClient();
  const data = await rpc.request<{ guilds?: Guild[] }>("GET_GUILDS");
  return data?.guilds ?? [];
}

// Discord wants back the exact object GET_SOUNDBOARD_SOUNDS returned.
export async function playSound(sound: SoundboardSound) {
  const rpc = await getClient();
  await rpc.request("PLAY_SOUNDBOARD_SOUND", sound);
}

// Custom emoji come from Discord's CDN; unicode emoji from Twemoji, the set Discord renders with.
export function emojiImage(sound: SoundboardSound): string | undefined {
  if (sound.emoji_id) return `https://cdn.discordapp.com/emojis/${sound.emoji_id}.png?size=128`;
  if (!sound.emoji_name) return undefined;
  const codepoints = Array.from(sound.emoji_name).map((c) => c.codePointAt(0)!.toString(16));
  // Twemoji file names drop the FE0F variation selector unless the emoji is a ZWJ sequence.
  const name = (codepoints.includes("200d") ? codepoints : codepoints.filter((c) => c !== "fe0f")).join("-");
  return `https://cdn.jsdelivr.net/gh/jdecked/twemoji@latest/assets/72x72/${name}.png`;
}

export function soundKey(sound: SoundboardSound) {
  return `${sound.guild_id}:${sound.sound_id}`;
}
