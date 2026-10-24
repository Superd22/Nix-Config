import { Action, ActionPanel, Color, Grid, Icon, Keyboard, showHUD, showToast, Toast } from "@raycast/api";
import { useCachedPromise, useLocalStorage } from "@raycast/utils";
import { useEffect, useState } from "react";
import {
  disconnect,
  emojiImage,
  forgetToken,
  getGuilds,
  getSounds,
  playSound,
  REDIRECT_URI,
  SoundboardSound,
  soundKey,
} from "./discord";

const DEFAULT_GUILD = "0";
const RECENT_LIMIT = 6;

type Library = { sounds: SoundboardSound[]; guildNames: Record<string, string> };

async function loadLibrary(): Promise<Library> {
  const [sounds, guilds] = await Promise.all([getSounds(), getGuilds()]);
  const guildNames: Record<string, string> = { [DEFAULT_GUILD]: "Discord Defaults" };
  for (const g of guilds) guildNames[g.id] = g.name;
  return { sounds, guildNames };
}

export default function Command() {
  const { data, isLoading, error, revalidate } = useCachedPromise(loadLibrary, [], {
    keepPreviousData: true,
    failureToastOptions: { title: "Couldn't load soundboard" },
  });
  const { value: recents = [], setValue: setRecents } = useLocalStorage<string[]>("recents", []);
  const [guildFilter, setGuildFilter] = useState("all");

  useEffect(() => disconnect, []);

  const sounds = data?.sounds ?? [];
  const guildNames = data?.guildNames ?? {};
  const byKey = new Map(sounds.map((s) => [soundKey(s), s]));
  const visible = guildFilter === "all" ? sounds : sounds.filter((s) => s.guild_id === guildFilter);
  const visibleKeys = new Set(visible.map(soundKey));
  const recentSounds = recents.filter((k) => visibleKeys.has(k)).map((k) => byKey.get(k)!);
  // Servers alphabetically, Discord's defaults last.
  const allGuilds = [...new Set(sounds.map((s) => s.guild_id))].sort((a, b) =>
    a === DEFAULT_GUILD ? 1 : b === DEFAULT_GUILD ? -1 : (guildNames[a] ?? a).localeCompare(guildNames[b] ?? b),
  );
  const guildOrder = guildFilter === "all" ? allGuilds : allGuilds.filter((id) => id === guildFilter);

  async function play(sound: SoundboardSound, close: boolean) {
    const toast = close ? null : await showToast({ style: Toast.Style.Animated, title: `Playing ${sound.name}` });
    try {
      await playSound(sound);
      await setRecents([soundKey(sound), ...recents.filter((k) => k !== soundKey(sound))].slice(0, RECENT_LIMIT));
      if (close) await showHUD(`🔊 ${sound.name}`);
      else if (toast) {
        toast.style = Toast.Style.Success;
        toast.title = `Played ${sound.name}`;
      }
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      await showToast({ style: Toast.Style.Failure, title: `Couldn't play ${sound.name}`, message });
    }
  }

  async function reauthorize() {
    disconnect();
    await forgetToken();
    revalidate();
  }

  function card(sound: SoundboardSound, section: string) {
    const guildName = guildNames[sound.guild_id] ?? sound.guild_id;
    const image = emojiImage(sound);
    return (
      <Grid.Item
        key={`${section}-${soundKey(sound)}`}
        title={sound.name}
        subtitle={section === "recents" ? guildName : undefined}
        content={image ? { source: image } : { source: Icon.SpeakerOn, tintColor: Color.SecondaryText }}
        keywords={[guildName]}
        actions={
          <ActionPanel>
            <Action title="Play" icon={Icon.Play} onAction={() => play(sound, false)} />
            <Action
              title="Play and Close"
              icon={Icon.XMarkCircle}
              shortcut={{ modifiers: ["cmd"], key: "return" }}
              onAction={() => play(sound, true)}
            />
            <ActionPanel.Section>
              <Action
                title="Refresh Sounds"
                icon={Icon.ArrowClockwise}
                shortcut={Keyboard.Shortcut.Common.Refresh}
                onAction={revalidate}
              />
              <Action title="Re-Authorize Discord" icon={Icon.Key} onAction={reauthorize} />
            </ActionPanel.Section>
          </ActionPanel>
        }
      />
    );
  }

  return (
    <Grid
      columns={6}
      inset={Grid.Inset.Large}
      isLoading={isLoading}
      searchBarPlaceholder="Search sounds or servers…"
      searchBarAccessory={
        <Grid.Dropdown tooltip="Server" value={guildFilter} onChange={setGuildFilter}>
          <Grid.Dropdown.Item title="All Servers" value="all" />
          {allGuilds.map((id) => (
            <Grid.Dropdown.Item key={id} title={guildNames[id] ?? id} value={id} />
          ))}
        </Grid.Dropdown>
      }
    >
      {error && !data ? (
        <Grid.EmptyView
          icon={Icon.Warning}
          title="Couldn't reach Discord"
          description={`${error.message}\n\nDiscord must be running, and your app needs ${REDIRECT_URI} as an OAuth2 redirect.`}
          actions={
            <ActionPanel>
              <Action title="Retry" icon={Icon.ArrowClockwise} onAction={revalidate} />
              <Action title="Re-Authorize Discord" icon={Icon.Key} onAction={reauthorize} />
            </ActionPanel>
          }
        />
      ) : (
        <>
          <Grid.Section title="Recently Played">{recentSounds.map((s) => card(s, "recents"))}</Grid.Section>
          {guildOrder.map((guildId) => (
            <Grid.Section key={guildId} title={guildNames[guildId] ?? guildId}>
              {visible.filter((s) => s.guild_id === guildId).map((s) => card(s, guildId))}
            </Grid.Section>
          ))}
        </>
      )}
    </Grid>
  );
}
