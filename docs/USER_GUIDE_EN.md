# mTOKENS user guide

Version 1.0.5 · macOS 14 or later (Apple Silicon) · DESKTOP MAC TOOLKIT

mTOKENS shows what is left of your AI quotas and credits in the menu bar. The screenshots in this guide show sample values.

## Install

1. Download `mTOKENS.zip` from the [latest release](https://github.com/starbudweiser/mTOKENS/releases/latest).
2. Unzip it and drag the app to Applications.
3. Open it. macOS asks for permission to send notifications, which the alerts use.

The app has no Dock icon. It follows the Mac's language (French, English, Spanish or Italian, otherwise English).

## Connect your accounts

| Service | What you need |
| --- | --- |
| Claude | A signed-in Claude Code (`claude` command). If its token has expired or is missing, mTOKENS reads the claude.ai usage page. |
| Antigravity | Nothing to do. The section only appears if its sign-in can be read. |
| ElevenLabs | An API key: Settings, Credits, “Edit key”. It is stored in the Keychain. mTOKENS also reads `ELEVENLABS_API_KEY` from `~/.config/elevenlabs/.env`. |
| Google AI, HeyGen, Higgsfield, Un.tablo, Jev | Sign in once on the site: Settings, Credits, “Open” or “Sign in”. |

If [wCLAUDE](https://github.com/starbudweiser/wCLAUDE) is installed, the page opens there and the accounts signed in to wCLAUDE are used. Otherwise mTOKENS opens its own window: sign in, then click “Done”. The session is kept for later readings.

![Settings, Credits page](img/credits-en.png)

## The menu bar

The icon shows up to three quota windows, the most used ones. Each has the service letter, a coloured ring and the percentage. The letter inside the ring gives the length: `s` for the short window, `w` for the week.

- Click to open the panel. Click again, or elsewhere, to close it.
- Right-click for the menu: About, Settings, Check for updates, Quit.

## Reading the panel

![The panel](img/panel-en.png)

The sentence at the top names the quota window in the worst shape, or says everything is on track. The two buttons refresh the figures and open Settings.

On a quota window, the bar shows how much is used and the tick shows where you would be if you spent evenly.

| Colour | Meaning |
| --- | --- |
| Green | At or below the tick. |
| Orange | Above it, up to one and a half times. |
| Red | More than one and a half times the tick, or more than 90% used. |

On a credit line with a bar (ElevenLabs, HeyGen, Higgsfield), the bar shows what is left. It turns orange under 25%, and red under 10% or when the estimated runway drops below the number of days you chose. The runway (`~12 d`) appears after at least six hours of observed decrease and is worked out over the last seven days.

Google AI, Un.tablo and Jev give no total, so they have no bar. The amount turns orange under 100 credits, or under $5 for Jev.

In the right-hand column:

- a time, day or date: when the quota resets, or when the balance was last read;
- “to connect”: the site session has expired;
- “unreadable”: the balance has never been read yet.

## Refresh

Quotas are read every 10 minutes and when the Mac wakes. Web balances are read at most once an hour. The panel's refresh button and “Refresh balances” force a reading.

## The desktop card

![The desktop card](img/card-en.png)

Turn on “Show the desktop card” in Settings, General. It shows the most loaded window and the meters that have a bar. Drag it anywhere; its position is remembered. “Keep the card in front” puts it above other windows. Right-click it to refresh balances, open Settings or quit. While the card is shown, the menu bar icon shrinks to a single ring.

## Settings

### General

![Settings, General page](img/general-en.png)

Open at login, refresh interval (5, 10, 15, 30 or 60 minutes), desktop card, automatic update installation, manual update check and About.

### Appearance

![Settings, Appearance page](img/look-en.png)

Dark, light or automatic theme, highly readable font (Atkinson Hyperlegible Next), text size and interface size. When an mTOKENS window is active, ⌥ + and ⌥ − change the interface size and ⌥ 0 goes back to 100%.

### Working hours

![Settings, Working hours page](img/hours-en.png)

With “Spread the quota over working hours”, the tick moves according to the days and hours you choose (Monday to Friday, 9:00 to 19:00 to begin with). Outside those hours it follows the clock again.

### Alerts

![Settings, Alerts page](img/alerts-en.png)

- Usage: a window reaches 50, 70, 80 (default) or 90%.
- Off track: more than one and a half times the tick. Way off track: more than three times. Both wait until the tick and the usage have reached 10%.
- Low balance: for credits with a bar, under 10% or under 1, 3 (default), 7 or 14 days of runway.

Each quota alert is sent once per window and becomes possible again after the reset.

## Your data

- Claude Code and Antigravity tokens are read from the Keychain. They are never renewed or copied.
- mTOKENS sees neither your passwords nor what you type on the sites.
- Settings and the latest balances are in `~/Library/Application Support/mTOKENS/config.json`.

## Troubleshooting

| What you see | What to do |
| --- | --- |
| “Sign-in needed: Settings, Credits, Claude” | Open Claude from the Credits page and sign in. |
| “Session expired: open the provider's app” | Reopen Claude Code or Antigravity and sign in. |
| “to connect” on a balance | Settings, Credits, “Sign in”. |
| A balance stays “unreadable” | Check that the page shows it once you are signed in. If its layout changed, you need to wait for an update. |
| The Antigravity section is missing | Its sign-in cannot be read: open Antigravity. |
