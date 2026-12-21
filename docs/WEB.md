# Web build (optional iPhone/iPad route; local only, nothing hosted)

The user won't pay Apple's $99/year, so iPhone players could use a free web version instead:
open it in Safari and "Add to Home Screen" (it installs like an app: own icon, full screen,
works offline after the first visit).

## Build and test locally
1. Export: `godot --headless --path game --export-release Web ../builds/web/index.html`
   (preset "Web": single-threaded, so no special server headers are needed; installable web app
   with the game's icons; portrait).
2. Serve on this PC only: `node toolchain/scripts/serve-web.js` -> http://127.0.0.1:8060/
3. Check: `node toolchain/scripts/web-check.js` (headless Edge: waits for the game, screenshots
   the menu, taps the daily puzzle, screenshots it, lists console errors) -> builds/qa/web_*.png

Result 2026-12-21: game running ~2 s after load; menu and daily puzzle work; no console errors.
Size: index.wasm 32 MB (the engine) + index.pck 1.3 MB (the game); a host with gzip/brotli
sends roughly a quarter of that.

## Not done (needs the user)
- Hosting (it must be public HTTPS for phones): e.g. itch.io (free, HTML5 upload), GitHub Pages,
  Netlify. That publishes the game, so it waits for the user's go-ahead and the final name.
- Testing on a real iPhone (Safari 15+ supports WebGL 2). Audio starts after the first tap
  (browser rule). Saves are kept in the browser's storage for that site.
