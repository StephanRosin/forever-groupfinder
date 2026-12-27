# Forever Group Finder

A group finder for **WoW: Forever** (Interface 16001), in the look of the other
Forever addons. One window replaces Blizzard's group finder: search and list
groups and players, filter them, post your own listing and invite or whisper with
a click.

English, Deutsch, Español, Français.

## Install

Download the zip from CurseForge and unpack it into
`<WoW>/_forever_/Interface/AddOns/`, or install from this repository:

```sh
./install "<WoW>/_forever_/Interface/AddOns"
```

Then `/reload` or restart the game.

## Use

`/fgf` opens the window. Further commands:

| Command | Does |
| --- | --- |
| `/fgf options` | opens the options |
| `/fgf search` | runs a search (opens the window first if it is closed) |
| `/fgf lock` / `unlock` | locks or unlocks the window size (it always moves by its title) |
| `/fgf reset` | puts the window back to its default place and size |
| `/fgf ignore <name>` / `unignore <name>` | ignores a player or takes it back |

## Features

- **Fieldbook** is the default layout. It puts category tabs at the top, opens
  group details in the list and keeps your listing at the bottom. On the first
  login after updating to 1.13.4, all profiles and themes switch to Fieldbook.
  To switch to **List and details** or **Activity column**, open
  `/fgf options` → **Window** → **Layout**. Your choice and each layout’s size
  are saved.
- **Groups**, **Players** and **All** let you switch between finding a group
  and recruiting players. Pick a category and one or more activities.
- **My role** lets solo players choose a role or **Any role** for their class.
  Post or update your listing to submit the selection.
- **Hide 1–2 stars** filters players and groups containing someone you rated
  poorly. Unrated players stay visible. Ratings and notes are private.
- **Players** shows roles, level, class, location and personal ratings.
  Sort by entrance zone, rating, role, level or listing age. Hold Shift
  before hovering over a player to read all their activities and full notes.
- **Recruiting** in Fieldbook lets group leaders click a missing role to find
  matching players. Whisper, use a message template or invite from the list.
- **Filters** include room for your role, level, language, playstyle and text.
  When the game reports inconsistent openings, the role filter estimates
  vacancies from the roster. It reserves two tanks and two healers for
  Barrow Deeps, and two tanks and four healers for Hyjal Summit. In Hyjal,
  a fifth healer or another DPS can take the flexible spot.
- **My listing** lets you choose activities, roles and playstyle, edit your
  comment, update or remove the entry and extend it before it expires.
- **Raid listings** show up to 40 aligned slots or a role summary in narrow
  windows. Expand a raid in Fieldbook to scroll through the entire roster
  with the results list. Matching open slots are grouped together.
- **Group details** show members and free slots. The action menu lets you
  mark a listing as seen, hide it or ignore the leader.
- **Report player** opens Blizzard's report dialog for the selected listing.
  Right-click a player or group, choose **Report player...**, then select a reason and confirm.
- **Themes (beta)**: Classic plus eleven looks (wooden plaque, technology, parchment,
  runestone, stained glass, comic, frost, pixel, Swiss Clean, console, pitwall) for the window and its panels; each
  theme keeps a whole set of settings of its own, Classic stays as you set it up.
  "Apply to all Forever addons" puts the other Forever addons on the same theme and colour.
- **Options** in the Forever style: list look (font and icon sizes), button
  sizes, profiles shared across characters, export and import as text.

### Limits set by the game

- Searches run on clicks. The client blocks addons from searching on a timer, so
  the list never refreshes by itself; it pulses when it is outdated.
- Editing the comment of your own listing requires an account authenticator
  (a Blizzard rule).

## Development

| Path | Purpose |
| --- | --- |
| `tests/run` | the test suite, Lua 5.1 against a client mock (`tests/wowmock.lua`) |
| `./install <AddOns folder>` | copies the addon's files into an AddOns folder |
| `tools/package` | builds `dist/ForeverGroupFinder-<version>.zip` |
| `tools/release <release\|beta\|alpha> "<changelog>"` | runs the tests, packages and uploads to CurseForge (token from `$CURSEFORGE_TOKEN` or `~/.config/curseforge-token`) |

Run `tests/run --changed` to select groups for staged, unstaged and new files
since HEAD. Use `tests/run --changed origin/main` to include local commits.
The mapping in `tests/changed.lua` skips documentation and runs every group
for shared or unknown code. Each group starts in a fresh mock client.

Use `tests/run --list` to see the groups. For example, `tests/run fieldbook`
checks Fieldbook and `tests/run listing listing-ui` checks listing logic and UI.
`tests/run` and `tests/run --all` run the full suite. Releases always run it.

Before a release, bump `## Version` in the TOC and the expected version in
`tests/core.lua`.

## License note

The themes (textures, fonts, colours) come from the embedded library LibForeverThemes in
`Libs/LibForeverThemes` (source: https://github.com/StephanRosin/ForeverThemes, copied in with
its `tools/sync`). Its fonts in `Media/Fonts` are under the SIL Open Font License (see `OFL.txt`
and `FONTS.txt` there).

Forever Group Finder is written from scratch.
