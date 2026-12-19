# HoopLens

Follow your favorite NBA teams directly from the [Omarchy](https://omarchy.org) top bar — live scores, upcoming schedules, inline streaming logos (**NBA League Pass**, **YouTube TV**, **Peacock**, **Prime Video**, **ESPN**, **ABC**, **NBC**, **NBA TV**, **Hulu + Live TV**, **Fubo**, **Sling TV**, **DAZN**, and regional broadcasts), and a 1-click watch launcher.

![HoopLens preview](preview.png)

## Features

- **Follow 1 or multiple NBA teams (up to 8):** Pick any teams from the Western and Eastern Conferences in a color-coded team picker (`Teams & Services` drawer, with a `← Back` button and always-visible tabs).
- **Live & Upcoming Games (`Games` tab):** Shows live scores, quarter/clock, local tip-off dates and times, venue, and **inline vector logos** of the streaming/TV services carrying each game.
- **Click any game to watch:** Clicking a game expands a **Watch Service Picker** showing every available service carrying that broadcast — click **NBA League Pass**, **YouTube TV**, **Peacock**, **Prime Video**, **ESPN**, **Hulu + Live TV**, **Fubo**, **Sling TV**, **DAZN**, or regional stream to open the official webpage in your browser.
- **Star your subscriptions (`My Streaming Services`):** Toggle which streaming services you already pay for so they are highlighted on every game row and sorted first in the watch picker.
- **Recent Results (`Results` tab) & Spoiler-Free Mode:** View recent W/L results for your teams, or turn on `spoilerFree` in settings to hide scores until you click to reveal them.
- **Today Around the NBA (`League` tab):** Browse today's entire league slate with live scores, broadcast logos, and click-to-watch launching.
- **Compact Icon or Live Pill in the Bar:** Toggle inline between a minimal basketball icon (tinted orange during live games) and a live score / next matchup pill.
- **Zero API keys required & 7 built-in languages:** English, Danish, German, Spanish, French, Japanese, and Brazilian Portuguese.

## Security & Privacy

- **Fixed HTTPS read-only data source:** Fetches public NBA JSON strictly from `https://site.api.espn.com` (refuses HTTP, redirects, and arbitrary hosts; enforces strict system CA TLS verification, 10s wall-clock deadlines, and a 2 MiB response size cap).
- **Strict watch URL allowlist:** Clicking a streaming service only launches verified `https://` official streaming domains (`nba.com`, `tv.youtube.com`, `peacocktv.com`, `amazon.com`, `espn.com`, `abc.com`, `nbcsports.com`, `hulu.com`, `fubo.tv`, `watch.sling.com`, `dazn.com`, and official RSN hosts).
- **Zero remote image loads:** All streaming service logos and team badges are rendered locally with QML `Canvas` / vector primitives, and every text sink uses `PlainText` with markup neutralization on tooltips.
- **Private atomic local storage:** Followed teams and streaming preferences are stored atomically (`0600`) in `~/.config/omarchy/hoop-lens/config.json`.

## Installation

Clone into `~/.config/omarchy/plugins/io.github.yanntalhouarne.hoop-lens` and add `io.github.yanntalhouarne.hoop-lens` to your Omarchy bar:

```bash
omarchy bar put io.github.yanntalhouarne.hoop-lens --section right
```

## Configuration

| Setting | Default | Description |
| --- | --- | --- |
| `barDisplay` | `icon` | `icon` (compact basketball icon) or `pill` (live score / next game). Toggleable inside the header. |
| `refreshIntervalSec` | `60` | Poll interval in seconds (`30`–`900`). |
| `spoilerFree` | `false` | Hide live & final scores until clicked to reveal. |
| `desktopNotifications` | `false` | Send a desktop notification when a followed team tips off live. |
