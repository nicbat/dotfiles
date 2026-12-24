---
name: Drive a local web app (Playwright)
description: Manually test a feature of any locally-running web app by discovering how to start it, launching it, and driving the running app with Playwright (headless Chromium) to capture PNG screenshots of specific states and/or a WebM video of a multi-step flow, then reporting the absolute file paths. Use when asked to test, verify, try out, screenshot, record, or "see working in the browser" a UI feature/route/change of a web app that runs locally on a port. Skip for non-web projects (libraries, CLIs, TUIs).
argument-hint: [feature or route to test, e.g. "login flow" or "/settings"]
allowed-tools: Bash, Read, Write
---

# Drive a local web app (Playwright)

Drive a **real running web app** with Playwright, screenshot the states worth showing (or record a
flow as video), and report what you observed with **clickable, absolute artifact paths**. The
feature to test is: **$ARGUMENTS** (if empty, ask the user what to test).

This is a **cross-repo personal skill** — it has no knowledge of any one app baked in. Everything
app-specific (how to start the server, which port, what to click) is **discovered or asked**, never
assumed. If the current project ships its own UI-testing skill or has documented harness commands
(e.g. a `CLAUDE.md` "testing in the browser" section, a `test:serve`/`dev` script), prefer that
project's documented flow and use this skill only for the generic Playwright driving.

Why Playwright and not the Claude-in-Chrome extension: the extension only returns screenshots
_inline_ (nothing persisted to a path reachable here), and most apps keep UI state out of the URL,
so a one-shot headless URL capture can't reproduce an open editor / applied filters. Playwright
drives **and** screenshots any state in one session, writing real files to disk.

## Shared install (already provisioned — verify, don't reinstall)

Playwright is installed **once** inside this skill's own folder
(`~/.claude/skills/test-web-ui/node_modules`) and the browser binaries live in the shared
`~/.cache/ms-playwright` cache. The capture helper (`ui-capture.mjs`, next to this file) resolves
playwright from here, so **the target repo does NOT need playwright as a dependency**.

Sanity check it before driving (cheap; fixes a stale/missing install):

```bash
node ~/.claude/skills/test-web-ui/ui-capture.mjs   # prints helper path, BASE_URL, SCREENSHOT_DIR
```

If that errors with `Cannot find package 'playwright'`, repair the shared install:

```bash
( cd ~/.claude/skills/test-web-ui && PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 npm install --no-audit --no-fund )
```

If chromium itself is missing (first ever use on this machine):
`( cd ~/.claude/skills/test-web-ui && npx playwright install chromium )`.

## 1. Discover how to start THIS app (do not assume)

Figure out the launch command, port, and any required env from the project itself — **read, don't
guess**:

- `package.json` `scripts` — look for `dev`, `start`, `serve`, `preview`, `test:serve`. Note the
  framework (Vite ~5173, Next ~3000, SvelteKit ~5173 dev / 3000 built, CRA ~3000, Astro ~4321).
- `CLAUDE.md` / `README` — many repos document the exact dev/serve command and **required env vars
  or a data root**. Respect those; some apps refuse to boot without them.
- A repo-local UI-testing skill or a committed fixture/seed (use it rather than reinventing setup).

**If the start command, port, or required setup is ambiguous, ask the user** rather than guessing —
a wrong guess here wastes a whole build/serve cycle. Confirm before running anything that **mutates
real data** (some apps heal/rewrite their data dir on boot — test against a throwaway copy, never a
folder the user cares about).

## 2. Start the server (background) and wait until ready

Run the discovered command with **`run_in_background: true`**, then poll the port until it answers —
**wait for a real readiness signal, never a fixed sleep**:

```bash
# Replace PORT with the discovered port (and the path with a known-cheap route, '/' is fine).
for i in $(seq 1 90); do curl -sf -o /dev/null http://localhost:PORT/ && { echo UP; break; }; sleep 1; done
```

Point the helper at the right place if it isn't the default `http://localhost:3000`:
`export UI_BASE_URL=http://localhost:PORT`.

## 3. Drive + capture with Playwright

**Pick the artifact that fits the feature:**

- **Screenshots (PNG)** — evidence is a _state_: a rendered list, an open editor, a populated form,
  a validation/empty state. Cheaper, eyeball-able, several per run. Use `shoot(name)`.
- **Video (WebM)** — evidence is _motion or a sequence_: drag-reorder, a layout reflow on resize, a
  multi-step submit/navigation flow. Enable with `launchUi({ video: true })`; finalized on `close()`.
- Do **both** in one run if useful (record video _and_ `shoot()` key frames).

Write a short throwaway script (e.g. to the scratchpad or `/tmp`) that imports the helper **by its
absolute path** and run it with `node`. Captures default to a per-repo subdir under the OS temp dir
(`SCREENSHOT_DIR`), so they never dirty the target repo's git tree — override with `UI_CAPTURE_DIR`
if the user wants them somewhere specific. The helper gives you `page` (a Playwright page scoped to
`UI_BASE_URL`), `errors` (console errors + page exceptions), `shoot(name)` (→ absolute PNG path),
and `close()` (→ absolute WebM path when `video` is on).

Screenshot template — adapt navigation/interaction to the feature under test:

```js
import { launchUi } from '/home/nicbat/.claude/skills/test-web-ui/ui-capture.mjs';

const ui = await launchUi(); // headless; viewport 1440x900; baseURL from UI_BASE_URL
try {
	await ui.page.goto('/');
	await ui.page.getByRole('heading').first().waitFor(); // wait for real content, not a fixed sleep
	await ui.shoot('home');

	// Interaction state that is NOT in the URL — exactly what needs a live driver:
	await ui.page.getByRole('button', { name: 'Settings' }).click();
	await ui.page.getByText('Preferences').waitFor();
	await ui.shoot('settings-open');

	console.log('CONSOLE_ERRORS:', ui.errors.length ? ui.errors : 'none');
	console.log('SHOTS:', ui.shots); // absolute paths
} finally {
	await ui.close(); // always close in finally so a failed assertion can't leak the browser
}
```

Video template — records the whole session; the `.webm` path comes back from `close()`:

```js
import { launchUi } from '/home/nicbat/.claude/skills/test-web-ui/ui-capture.mjs';

const ui = await launchUi({ video: true, videoName: 'my-flow' });
try {
	await ui.page.goto('/');
	// ...continue the flow; every step is recorded...
	console.log('CONSOLE_ERRORS:', ui.errors.length ? ui.errors : 'none');
} finally {
	const videoPath = await ui.close(); // finalizes + renames the WebM, returns its absolute path
	console.log('VIDEO:', videoPath);
}
```

WebM plays in any browser/VLC; convert to GIF with `ffmpeg` if a GIF is specifically needed.

General selector tips (framework-agnostic):

- Prefer `getByRole` / `getByText` / `getByLabel` over brittle CSS.
- Many reactive frameworks (Svelte, React controlled inputs) bind the input **value as the DOM
  property, not the `value` attribute** — `input[value="…"]` won't match. Assert on a visible label
  or read `await locator.inputValue()`.
- Headless Chromium renders the **light** theme by default; pass `colorScheme: 'dark'` to
  `launchUi` if you need dark (cosmetic).

## 4. Clean up

- Stop the background server. Some dev servers spawn a child that survives killing the top process
  and **leaves the port held** (next run → `EADDRINUSE`). Kill by **port** to be safe:
  ```bash
  PID=$(ss -ltnp 2>/dev/null | grep ':PORT' | grep -oP 'pid=\K[0-9]+' | head -1)
  [ -n "$PID" ] && kill "$PID"
  (ss -ltnp 2>/dev/null | grep ':PORT' && echo "STILL LISTENING") || echo "port PORT free"
  ```
- Playwright closes its own browser via the `finally` block — nothing else to stop.
- Captures live outside the repo (temp dir); leave them so the user can open them.

## 5. Report

Tell the user: the route/feature tested, the steps driven, and the result (pass/fail with concrete
evidence). **List every saved artifact as an absolute path** so they can open it. Include any
console errors — but note that a lone `404 /favicon.ico` is usually expected, not a real failure.
Be honest about anything you couldn't verify.
