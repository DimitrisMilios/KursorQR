---
status: accepted
---

# CanvasKit Web Delivery, Locally Bundled Fonts, and Zero Viewport Grain

KursorQR relies on `Cross-Origin-Opener-Policy: same-origin-allow-popups` (without COEP) so Firebase Google Sign-In popups work, and `tools/fingerprint_web.mjs` targets `main.dart.js`. We decided to stay on the default CanvasKit release build (`flutter build web --release`) rather than migrating to `--wasm`/Skwasm in this optimization pass, while removing two runtime bottlenecks that hurt every browser: bundle the required Nunito font weights (`500`–`900`) locally and drop runtime `google_fonts` fetching (eliminating extra network stalls and full-app font-swap relayouts), and remove the full-viewport `grain_tile.png` overlay from `AmbientBackground` in favor of a flat warm canvas.

## Considered Options

- **Migrate to `--wasm` / Skwasm with CanvasKit fallback**: Potentially faster execution on modern WasmGC browsers, but requires rewriting asset fingerprinting and CI build logic while remaining single-threaded without COEP and risking Firebase JS interop regressions.

## Consequences

- Older and lightweight PCs without WasmGC continue to load a single predictable CanvasKit bundle, and Google Sign-In popups remain untouched.
- Removing `google_fonts` and the full-viewport grain texture lowers first-load network/memory overhead and eliminates an unnecessary full-screen compositing pass; `--wasm` can still be revisited independently later once Fast Clay is verified in production.
