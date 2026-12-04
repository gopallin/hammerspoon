# Project Memory: Hammerspoon Configuration

## Core Concepts
- macOS automation using Hammerspoon.
- Modular configuration; every module lives under `modules/` and exposes
  `M.start()` / `M.stop()`.

## Architecture
- `init.lua`: entry point; requires keybindings then starts each module.
- `config/keybindings.lua`: all hotkey definitions.
- `modules/`: **one directory per module, no exceptions.** `require("modules.x")`
  resolves to `modules/x/init.lua`.
- `data/`: gitignored. Wallpaper videos and the generated player page.

### Module file layout
Every module directory follows the same split, so a file's name says what is in it:

| File | Holds |
|---|---|
| `init.lua` | State, lifecycle (`M.start()`/`M.stop()`), wiring. Nothing else. |
| `config.lua` | Tunables only — a table of constants, no `hs` calls at load. |
| `<domain>.lua` | Pure functions / one owned resource (`metrics`, `keymap`, `safari`, `plist`, …). |
| `canvas.lua` / `bar.lua` / `player.lua` / `panel.lua` | The drawing or webview layer. |
| `page.html` | The frontend page (`spotlight/`, `wallpaper/`). |

Two rules make the split hold:
1. **Only `init.lua` owns cross-cutting mutable state.** A helper file either is
   pure, or owns exactly one resource end to end (`keycap/buffer.lua` owns the
   char buffer, `wallpaper/player.lua` owns the webview) and exposes it as
   functions. Nothing reaches into another file's locals.
2. **`config.lua` is data.** It is required by every other file in the module, so
   it must not require any of them back.

> Keep this section honest. It described a `lib/` + `html/` + `spotlight_options/`
> layout for three months after the refactor that moved everything to `modules/`,
> and `.gitignore` was pinned to the same dead paths — which is how
> `ghostty_commands.json`, carrying two internal IPs and an SSH key path, ended
> up committed to a public repo. A stale map is not a harmless stale map.

## Key Rules
- All code must follow SOLID principles.
- Use `AGENTS.md` as the primary project context.
- **Never commit machine-local config.** `ghostty_commands.json` and
  `insights.env` are gitignored by filename, not by path, so moving a directory
  cannot silently re-expose them. Commit the `.example` file instead.
- `M.stop()` must tear down *every* timer, watcher and canvas it owns —
  **including the ones a helper file owns.** Since the split, a module's canvas
  or webview usually lives in `canvas.lua` / `player.lua` / `panel.lua`, so
  `init.lua`'s `M.stop()` has to call that file's teardown (`canvas.destroy()`,
  `player.hide()`, `panel.close()`) rather than only nilling its own locals.
  `modules/reload/` re-runs `M.start()` on each save, and anything leaked
  there doubles that module's power draw with nothing extra on screen.

## Known Modules
Each entry lists the files that are worth opening first.

- `grid/`: two-step 3x3 screen grid mouse positioning using timed input.
  `config.lua` (grid map + timeout), `position.lua` (cell maths).
- `mouse/`: click helpers and continuous move timers.
  `click.lua`, `move.lua` (bounded — see `config.MAX_MOVE_SECONDS`).
- `scroll/`: scroll helpers for four directions.
- `reload/`: path watcher that reloads on `.lua`/`.html`/`.json` changes,
  ignoring `data/`, `.git/` and `.claude/`. The ignore list and the reasons for
  each entry live in `config.lua`; the decision is `filter.shouldReload()`.
- `notification/`: queued canvas toasts (top-right). `canvas.lua` draws and lays
  out; `init.lua` owns the queue.
- `keycap/`: on-screen key display and privacy masking.
  `keymap.lua` (key tables), `buffer.lua` (the chars on screen),
  `canvas.lua` (drawing), **`protection.lua` (all of the masking logic)**.
    - Privacy: a three-state cycle (alt-cmd-P) over `auto` / `always` / `reveal`,
      OS secure-input detection, and an accessibility probe for password-ish
      fields. `reveal` only sees through an *unknown* focus state; a field the
      probe or the OS positively identified as secure stays masked in every mode.
    - The accessibility probe **never runs inside the event tap** — not merely
      "not on every keystroke". It is cached, invalidated on app switch, mouse
      down and focus-moving keys, and a cache miss now schedules the probe on the
      next runloop turn (`hs.timer.doAfter(0, …)`) for the *next* keystroke
      instead of blocking the current one. A keyDown callback runs before the
      keystroke reaches the app, so anything it waits for is input latency.
    - Why that is not negotiable: the spotlight panel is a webview owned by
      Hammerspoon, so while it is open Hammerspoon is the frontmost app and the
      probe asked HS's main thread for its own focused element while that same
      thread sat in the tap awaiting the reply. Nothing could answer until a
      timeout, and macOS meanwhile gave up on the unresponsive tap and released
      the key itself — a ~1s stall on the first character typed into spotlight.
      A global AX messaging timeout (`setTimeout` on the systemwide element,
      which is what sets the global default) bounds the main-thread cost too.
    - An in-flight probe is tagged with a generation counter, bumped by every
      invalidation, so an answer about the field focus just LEFT cannot land as
      though it described the new one.
    - It **fails closed** — an unreadable focus state masks the output, which is
      why `reveal` has to exist: apps that publish no focused element (Safari was
      one) are unreadable, and without an override there was no way back to
      plaintext keycaps. A cache MISS is unreadable too, so the first character
      after focus moves is masked for a few milliseconds until the async answer
      lands. A positive `yes` stays sticky once it has aged out, and only a
      *fresh* `no` may reveal anything — an expired `no` is treated as unknown.
    - Because an expired `no` masks, the cache must never be *allowed* to expire
      while someone is typing. It now refreshes at `AX_PROBE_REFRESH_AGE` — half
      of `AX_PROBE_MAX_AGE`, so the answer is re-confirmed before it can age out
      — and the expire timer calls `protection.keepFresh()` for as long as
      anything is on screen, which covers the pauses between bursts without
      adding a timer (that timer already exists only while the canvas shows).
    - The async answer repaints on a change of **decision**, not of answer
      string. A re-confirmed `no` is the same string, but it flips the display
      from "expired ⇒ unknown ⇒ masked" back to plaintext. Comparing strings
      skipped that repaint, so every expiry left a lock on screen until the next
      keystroke overwrote it — which reads, correctly, as "the lock shows up no
      matter what I type".
    - `M.flash(message)` is keycap's public message slot (used by
      `copy_on_select/`). It clears the key buffer, draws the message in a
      smaller font in a box widened leftward, and is never masked. The next
      keystroke or `MESSAGE_TTL` ends it; `canvas.update()` restores the key
      layout, so every path back to keys goes through `leaveMessageMode()`.
    - The probe calls `hs.axuielement.systemWideElement()`. There is no
      `systemElement()` — the module called that for months, the `pcall` ate the
      throw, and the probe never inspected a single field. Fail-open hid it;
      7d58136's fail-closed turned it into "everything is masked, forever".
- `statusbar/`: bottom bar (CPU/MEM/net/disk/battery). `metrics.lua` uses
  `hs.host` in-process for CPU and memory and one `hs.task` for the rest, with
  `df` on a slower cadence; `bar.lua` is the canvas.
- `countdown_chyron/`: vertical scrolling countdown near the right edge.
  Toggle alt-cmd-D. `track.lua` owns where the chyron is and what it reads;
  `canvas.lua` scrolls via one canvas transformation per frame; `geometry.lua`
  derives the column rect; `config.lua` holds every power knob. `init.lua` is
  left with only the pause set, the single timer, and the watchers.
    - `canvas.lua` owns **two** canvases, not one: the lead glyph and the body
      glyphs need different opacities, and a canvas has exactly one `alpha()`.
      The text itself is opaque so the black outline can be overdrawn cleanly;
      translucency is a canvas-level property. Both get the same frame and the
      same per-frame transformation, and `M.destroy()` must delete both.
    - `scriptable/countdown-chyron-widget.js`: the iOS counterpart, kept here for
      version control only — Hammerspoon never loads it, and `modules/reload`
      does not watch `.js`. Its `TARGET` duplicates `config.lua`'s `TARGET`;
      nothing syncs the two, so changing one means changing both. The widget's
      seconds are drawn by SwiftUI's `applyTimerStyle()`, which takes no format
      argument: the system picks one of `H:MM:SS`, `MM:SS` or `M:SS`, and strips
      the leading zero only of the *highest* field. So the ticker counts down to
      the moment `days` decrements
      (`TARGET` minus whole 24h steps): the highest field becomes hours, and
      `MM:SS` is then always two digits for free. `days` is the only static text,
      and `PAD_FIELDS` supplies a static prefix (`""`/`"0"`/`"00:"`/`"00:0"`) for
      the hours field, which changes at just four thresholds — **4 refreshes a
      day**. The first design counted down to the next *hour* instead, which put
      minutes in the highest field and needed 48 refreshes/day to pad them;
      WidgetKit dropped those (observed 2026-09-29) and the failure has no visual
      tell — a missed refresh does not freeze the widget, `.timer` counts *up*
      past the target and looks normal. Check it by reading the fields against
      the wall clock. `TICK_RESERVE` is the knob if the string gets truncated.
- `wallpaper/`: live video wallpaper behind the desktop icons. Pauses on
  battery, on sleep, and whenever the desktop is covered (`coverage.lua`).
  `player.lua` owns the webview, `page.lua` generates the player page.
- `spotlight/`: webview launcher over Safari bookmarks/history + Ghostty
  commands. `safari.lua`, `ghostty.lua`, `browser.lua` (URL safety),
  `panel.lua` (webview + template), `handlers.lua` (the `hs.urlevent` binds).
- `grayscale/`: turns the **whole screen** grayscale while the frontmost browser
  tab is on a domain in `config.DOMAINS`, or the frontmost app is in
  `config.APPS` (iPhone Mirroring, `com.apple.ScreenContinuity`). macOS has no per-window colour filter,
  so everything on screen goes gray, not just the browser. `domain.lua` (pure
  host matching, label-boundary suffix), `browser.lua` (AppleScript for the
  front tab's URL — needs the Automation permission per browser),
  `display.lua` (owns the system colour filter and the one `hs.task` that
  writes it).
    - **Do not use `hs.screen.setForceToGray()`.** On macOS 27 it sets a legacy
      CoreGraphics flag and `getForceToGray()` reads back `true`, while the
      screen stays in colour. The switch the system honours is
      MediaAccessibility's `MADisplayFilterPrefSetCategoryEnabled` (the Color
      Filters toggle in System Settings), reached through `/usr/bin/python3` +
      `ctypes` because Hammerspoon's Lua has no FFI. The readback lies; only
      looking at the screen verifies this.
    - Event-driven, no polling: app activation plus `hs.window.filter`'s
      `windowFocused` / `windowTitleChanged` for the configured browsers,
      debounced. A navigation that changes the domain without changing the
      window title would be missed until the next event.
    - Grayscale is system state, not Lua state — `hs.reload()` does not undo it.
      `display.lua` therefore starts with an *unknown* cache so the first
      evaluation always writes, and the module overrides a grayscale filter the
      user turned on by hand in System Settings.
    - It **fails open** (colour) when the URL cannot be read, unlike keycap's
      masking: this is a nudge, not a privacy control. URLs are never logged.
- `copy_on_select/`: system-wide copy-on-select. Drag (≥ `DRAG_THRESHOLD` px),
  double/triple click or Shift+click copies the selection, and
  `keycap.flash()` shows "Copied N chars to clipboard" in keycap's box.
  `gesture.lua` / `decide.lua` are pure and covered by `test.lua`
  (`luajit modules/copy_on_select/test.lua`); `selection.lua` owns AX reads,
  the `cmd+c` fallback and its changeCount check timer.
    - AX first: read the focused element's `AXSelectedText`. Fall back to
      `cmd+c` **only when AX is unreadable** (`nil`). An empty string means the
      app answers AX and nothing is selected — sending `cmd+c` there copies
      canvas objects. Apps that return `""` for a real selection go in
      `config.FORCE_KEYSTROKE_APPS`; apps where dragging is not selecting
      (Finder) go in `config.EXCLUDED_APPS`.
    - Same rule as keycap: the mouse tap only records positions and schedules a
      timer; AX and the keystroke run in `hs.timer.doAfter`, never in the tap.
    - The fallback's synthetic `cmd+c` passes through keycap's key tap, so a
      "⌘C" can blink before the flash message replaces it.
    - The clipboard is overwritten on every selection, by design — no toggle,
      no restore.
- `launchd_manager/`: generates and loads user LaunchAgents from `config.lua`.
  Manual only — call `deployLaunchd()` from the console.

## Keybindings
- Option + 1..9: grid mouse positioning.
- Option + F/V: left/right click.
- Option + W/A/S/D: continuous mouse move while held.
- Option + H/J/K/L: scroll left/up/down/right.
- Alt + Cmd + Space: open spotlight webview.
- Alt + Cmd + P: cycle keycap privacy mode (auto → always → reveal).
- Alt + Cmd + D: toggle countdown chyron.

## Spotlight UI/Behavior
- Safari bookmarks from `~/Library/Safari/Bookmarks.plist`; history from a
  private copy of `~/Library/Safari/History.db`. Both cached for 60s.
- Ghostty commands from `modules/spotlight/commands/ghostty_commands.json`
  (gitignored **by filename**, so this directory rename cannot re-expose it;
  see `.example`).
- Renders `page.html`; modes: Safari, Ghostty, Search.
- **No remote asset may appear in `page.html`.** Every icon is an inline
  `data:image/svg+xml` URI. Favicons were fetched from Google, handing it the
  domain of every bookmark and of the 300 newest history entries on each open;
  7d58136 turned that off (now `config.USE_REMOTE_FAVICONS`) but missed one
  hardcoded favicon URL still in the HTML, so the panel kept beaconing Google on
  every open. Turning a fetch off in the Lua does not turn it off in the page.

### Security invariant for the URL handlers
`hs.urlevent` handlers are a public entry point — **any** process or web page
that can open a URL reaches them, and Hammerspoon cannot tell them apart from
this config's own webview. They therefore accept only an **index** into a list
this module loaded, and only while the panel is open. Never add a handler that
takes a command, a path or a URL as free text: the first version took
`?cmd=<string>` and typed it into a terminal followed by Return.
