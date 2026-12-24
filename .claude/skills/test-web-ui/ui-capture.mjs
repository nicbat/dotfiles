import { chromium } from 'playwright';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

/**
 * Generic Playwright capture helper for manually testing ANY locally-running web app.
 *
 * This is the cross-repo cousin of media-manager's `scripts/ui-capture.mjs`. The original was
 * already app-agnostic in its mechanics; this version drops the last two repo assumptions so it
 * can be driven from any project:
 *   - Playwright resolves from THIS skill folder's own `node_modules` (installed once here), so
 *     the target repo does not need playwright as a devDependency.
 *   - Captures default to an OS-temp scratch dir keyed by the repo name (override: UI_CAPTURE_DIR)
 *     so a run never dirties an arbitrary repo's git tree. The browser binaries come from the
 *     shared `~/.cache/ms-playwright` cache, so nothing is downloaded per repo.
 *
 * Two kinds of artifact:
 * - **Screenshots** (PNG) via `shoot(name)` — static states / end results; returns the absolute
 *   path immediately.
 * - **Video** (WebM) via `launchUi({ video: true })` — multi-step or animated flows; the file is
 *   finalized on `close()`, which renames it to a meaningful name and returns its absolute path.
 *
 * Env knobs:
 * - `UI_BASE_URL`    — base URL the page is scoped to (default `http://localhost:3000`).
 * - `UI_CAPTURE_DIR` — where PNG/WebM land (default a per-repo subdir under the OS temp dir).
 * - `PW_CHANNEL`     — set to `chrome` to drive the system Chrome instead of bundled chromium.
 *
 * Concerns / future improvements:
 * - WebM is broadly playable (browsers, VLC); convert to GIF with ffmpeg if a GIF is required.
 * - Single fixed viewport per launch; pass `viewport` to change it (also sets video size).
 */

const skillDir = path.dirname(fileURLToPath(import.meta.url));

/** Slug for the cwd's basename, used to namespace the default capture dir per project. */
function repoSlug() {
	return (
		path
			.basename(process.cwd())
			.replace(/[^a-zA-Z0-9._-]+/g, '-')
			.replace(/^-+|-+$/g, '')
			.toLowerCase() || 'app'
	);
}

/** Absolute path to the folder where captures (PNG + WebM) are written. */
export const SCREENSHOT_DIR =
	process.env.UI_CAPTURE_DIR ?? path.join(os.tmpdir(), 'ui-capture', repoSlug());

/** Base URL the page is scoped to. */
export const BASE_URL = process.env.UI_BASE_URL ?? 'http://localhost:3000';

/** Timestamp + slug → a stable, sortable filename stem under SCREENSHOT_DIR. */
function captureName(name, fallback) {
	const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
	const slug =
		String(name ?? '')
			.replace(/[^a-zA-Z0-9._-]+/g, '-')
			.replace(/^-+|-+$/g, '')
			.toLowerCase() || fallback;
	return `${stamp}-${slug}`;
}

/**
 * Launch a headless browser scoped to a running app and return drivers + capture helpers.
 *
 * Use case:
 * - Called by a short throwaway capture script (see the `test-web-ui` skill) that navigates,
 *   interacts, and either `shoot(name)`s key states and/or records the run as a video.
 *
 * @param {object} [opts]
 * @param {boolean} [opts.headless=true] - Run headless; set false only for live local debugging.
 * @param {{width:number,height:number}} [opts.viewport] - Viewport / video size (default 1440x900).
 * @param {boolean} [opts.video=false] - Record the session to a WebM (finalized on `close()`).
 * @param {string} [opts.videoName='recording'] - Slug used for the saved video filename.
 * @param {string} [opts.baseURL] - Override the base URL for this launch (else UI_BASE_URL/default).
 * @param {'light'|'dark'} [opts.colorScheme] - Emulated color scheme (default browser default).
 * @returns {Promise<{ browser: import('playwright').Browser, context: import('playwright').BrowserContext, page: import('playwright').Page, errors: string[], shots: string[], videos: string[], shoot: (name: string, o?: { fullPage?: boolean }) => Promise<string>, close: () => Promise<string|undefined> }>}
 */
export async function launchUi({
	headless = true,
	viewport = { width: 1440, height: 900 },
	video = false,
	videoName = 'recording',
	baseURL = BASE_URL,
	colorScheme
} = {}) {
	const browser = await chromium.launch({ headless, channel: process.env.PW_CHANNEL || undefined });

	const contextOpts = { viewport, baseURL };
	if (colorScheme) contextOpts.colorScheme = colorScheme;
	if (video) {
		fs.mkdirSync(SCREENSHOT_DIR, { recursive: true });
		// Playwright writes a hash-named WebM here on context close; we rename it afterwards.
		contextOpts.recordVideo = { dir: SCREENSHOT_DIR, size: viewport };
	}
	const context = await browser.newContext(contextOpts);
	const page = await context.newPage();

	const errors = [];
	page.on('console', (m) => {
		if (m.type() === 'error') errors.push(m.text());
	});
	page.on('pageerror', (e) => errors.push(String(e)));

	const shots = [];
	const videos = [];

	/**
	 * Screenshot the current page state to `<SCREENSHOT_DIR>/<timestamp>-<slug>.png`.
	 * @param {string} name - Human label for the state (slugified into the filename).
	 * @param {object} [o]
	 * @param {boolean} [o.fullPage=false] - Capture the full scrollable page.
	 * @returns {Promise<string>} Absolute path to the saved PNG.
	 */
	async function shoot(name, { fullPage = false } = {}) {
		fs.mkdirSync(SCREENSHOT_DIR, { recursive: true });
		const file = path.join(SCREENSHOT_DIR, `${captureName(name, 'shot')}.png`);
		await page.screenshot({ path: file, fullPage });
		shots.push(file);
		console.log(`[shot] ${file}`);
		return file;
	}

	/**
	 * Close the browser and finalize the video (if recording). Always call in a `finally` block
	 * so a failed assertion can't leak the browser or lose the recording.
	 * @returns {Promise<string|undefined>} Absolute path to the saved WebM when `video` was on.
	 */
	async function close() {
		let videoPath;
		const vid = video ? page.video() : null;
		// Closing the context flushes the recording to disk; then its path() resolves.
		await context.close();
		if (vid) {
			const raw = await vid.path();
			videoPath = path.join(SCREENSHOT_DIR, `${captureName(videoName, 'recording')}.webm`);
			fs.renameSync(raw, videoPath);
			videos.push(videoPath);
			console.log(`[video] ${videoPath}`);
		}
		await browser.close();
		return videoPath;
	}

	return { browser, context, page, errors, shots, videos, shoot, close };
}

// Allow `node ui-capture.mjs` to print where it lives + where captures go, for quick sanity checks.
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	console.log('helper:', fileURLToPath(import.meta.url));
	console.log('skillDir:', skillDir);
	console.log('BASE_URL:', BASE_URL);
	console.log('SCREENSHOT_DIR:', SCREENSHOT_DIR);
}
