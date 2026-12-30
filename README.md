# NBALens

Follow your favorite NBA teams directly from the [Omarchy](https://omarchy.org) top bar — official NBA team logos, live scores, upcoming schedules, past games with 1-click YouTube highlights, inline streaming logos (**NBA League Pass**, **YouTube TV**, **Peacock**, **Prime Video**, **ESPN**, **ABC**, **NBC**, **NBA TV**, **Hulu + Live TV**, **Fubo**, **Sling TV**, **DAZN**, and regional broadcasts), and direct-to-game streaming links.

![NBALens preview](preview.png)

## Features

- **Follow 1 or multiple NBA teams (up to 8):** Pick any teams from the Western and Eastern Conferences with **official NBA team logos** cached locally (`Teams & Services` drawer, with a `← Back` button and always-visible tabs).
- **Live & Upcoming Games (`Games` tab):** Shows team logos, live scores, quarter/clock, local tip-off dates and times, venue, and **inline vector logos** of the streaming/TV services carrying each game.
- **Direct-to-game watch launcher & team records:** Clicking any game reveals each team's W–L record (including upcoming games, live games, and historical records on past games) and expands a **Watch Service Picker** — **NBA League Pass** opens the exact game player (`nba.com/game/{away}-vs-{home}-{gameId}?watch`), and **Prime Video**, **Peacock**, **ESPN**, **ABC**, **DAZN**, and regional streams open exact per-game broadcast deep links whenever published by the NBA schedule feed (with official service-hub fallback and **YouTube TV**).
- **In-panel Player Box Score & Team Stats:** Every expanded game includes **Player Stats (`Box Score`)** and **Team Stats** tabs right inside the panel — view full player box scores (`MIN`, `PTS`, `REB`, `AST`, `FG`, `3PT`, `+/-`, starters vs bench, DNP) and quarter-by-quarter linescores + head-to-head team comparison bars (`FG`, `3PT`, `FT`, `Rebounds`, `Assists`, `Steals`, `Blocks`, `Turnovers`, `Pts in Paint`, `Fast Break`, `Biggest Lead`), or season leaders & averages before tip-off.
- **Star your subscriptions (`My Streaming Services`):** Toggle which streaming services you already pay for so they are highlighted on every game row and sorted first in the watch picker.
- **Past Games (`Past` tab) & 1-Click YouTube Highlights:** Browse recent completed games with W/L badges, an inline red **`▶ Highlights`** button next to every game (opens YouTube full-game highlights), and expandable **League Pass Replay** (direct game URL) & **ESPN Box Score** links.
- **1-Click Hide Scores (Spoiler-Free Mode):** Toggle **`Hide Scores`** right on the main window (or press `H`) to hide live and final scores, W/L badges, team records, bar-pill scores, tooltips, and box scores/team stats until you explicitly click **`Reveal`** on a single game — while still launching League Pass / Replay streams spoiler-free.
- **Today Around the NBA (`League` tab):** Browse today's entire league slate with live scores, broadcast logos, and click-to-watch launching.
- **Conference Standings (`Standings` tab):** Full Eastern and Western Conference tables with official team logos, `W-L`, `PCT`, `GB`, `L10`, color-coded `STRK` & `DIFF`, Playoff (`1–6`) and Play-In (`7–10`) cutoff lines, and automatic row highlighting for your followed teams.
- **Player Lookup, League Top 5 / Top 20 & Full Player Detail Page (`Players` tab):** Displays the **Top 5 NBA players** ranked by **Yahoo Fantasy Basketball** season average (`#1`–`#5`, expandable to **Top 20**, with ESPN scoring-leader fallback), plus instant autocomplete search (or click any player in a game Box Score / Leaders list) to inspect **Season**, **Last Season**, and **Career** per-game averages (**MPG**, **PPG**, **RPG**, **APG**, **SPG**, **BPG**, **TO**, **FG%**, **3P%**, **FT%**, **GP**) and bio details. Click the player card to open a dedicated **Player Detail** page showing Season, Last Season, and Career averages alongside their **Last 10 Games** box score log (with W/L record and L10 averages) and a 1-click **Basketball-Reference** link.
- **Compact Icon or Live Pill in the Bar:** Toggle inline between a minimal basketball icon (tinted orange during live games) and a live score / next matchup pill.
- **Zero API keys required & 7 built-in languages:** English, Danish, German, Spanish, French, Japanese, and Brazilian Portuguese.

## Security & Privacy

- **Fixed HTTPS read-only data sources:** Fetches public NBA JSON strictly from `https://site.api.espn.com`, `https://site.web.api.espn.com`, `https://cdn.nba.com`, `https://pub-api-ro.fantasysports.yahoo.com`, and `https://www.basketball-reference.com/short/inc/players_search_list.csv` (refuses HTTP, redirects, and arbitrary hosts; enforces strict system CA TLS verification, wall-clock socket deadlines, and bounded response/gzip-decompression caps).
- **Strict watch URL allowlist:** Clicking any streaming, highlights, or Basketball-Reference button only launches verified `https://` official domains (`nba.com`, `basketball-reference.com`, `youtube.com`, `tv.youtube.com`, `peacocktv.com`, `peacocktv.app.link`, `amazon.com`, `primevideo.com`, `espn.com`, `espn.smart.link`, `abc.com`, `nbc.com`, `nbcsports.com`, `hulu.com`, `fubo.tv`, `watch.sling.com`, `dazn.com`, and official RSN hosts).
- **Local verified logo cache:** Team PNG logos are fetched once from a fixed 30-team table on `https://a.espncdn.com`, verified against PNG magic bytes, `IHDR` pixel dimensions (`<= 1024×1024`), and a 256 KiB size cap both on download and on cached-file scan (invalid/oversized legacy files are pruned and excluded from the helper's `verifiedLogos` allowlist, and `TeamBadge.qml` refuses to load any unverified path), bounded by wall-clock socket/batch deadlines and explicit QML `sourceSize` limits, cached privately (`0600`) in `~/.cache/omarchy/nba-lens/logos/`, and fall back automatically to local color-coded badges when offline. Streaming service icons are drawn locally with QML `Canvas`, and every text sink uses `PlainText` with markup neutralization on tooltips.
- **Private atomic local storage:** Followed teams and streaming preferences are stored atomically (`0600`) in `~/.config/omarchy/nba-lens/config.json`.

## Installation & Removal

Install from the Omarchy Plugin Marketplace (or place the plugin directory in `~/.config/omarchy/plugins/io.github.yanntalhouarne.nba-lens`) and add it to your Omarchy bar:

```bash
omarchy plugin install io.github.yanntalhouarne.nba-lens
omarchy bar put io.github.yanntalhouarne.nba-lens --section right
```

To remove NBALens, uninstall via Omarchy and optionally remove its local preferences and cached team logos (`~/.config/omarchy/nba-lens` and `~/.cache/omarchy/nba-lens`):

```bash
omarchy bar remove io.github.yanntalhouarne.nba-lens
omarchy plugin remove io.github.yanntalhouarne.nba-lens
```

## Dependencies

- **Python 3** (standard library only — zero third-party Python packages required)
- **`xdg-open`** (standard on Omarchy; opens verified streaming and highlight links in your default browser)
- **`notify-send`** (optional; used only if `desktopNotifications` is enabled)

## Configuration

| Setting | Default | Description |
| --- | --- | --- |
| `barDisplay` | `icon` | `icon` (compact basketball icon) or `pill` (live score / next game). Toggleable inside the header. |
| `refreshIntervalSec` | `60` | Poll interval in seconds (`30`–`900`). |
| `spoilerFree` | `false` | Hide live & final scores, W/L badges, bar-pill scores, and box scores until explicitly revealed. Toggleable directly on the main window (`Hide Scores` button or `H`). |
| `desktopNotifications` | `false` | Send a desktop notification when a followed team tips off live. |

## License

MIT — see [LICENSE](LICENSE).
