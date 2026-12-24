---
status: accepted
---

# Fast Clay Rendering Without Inner Blurs or Nested Opacity

KursorQR's clay surfaces caused severe frame drops and click-to-open lag on low-end PCs because `ClayDecoration` painted 2–4 `MaskFilter.blur` passes per widget (including 2 stroked `RRect` blurs inside `clipRRect`, which bypass Skia's filled-`RRect` analytic fast path and fall back to offscreen two-pass Gaussian rasterization), while dialogs, popovers, and staggered lists wrapped those blurs in nested `Opacity` `saveLayer`s and animated blur sigmas per frame. We decided to switch to a Fast Clay rendering contract: replace stroked inner blurs with crisp analytic or gradient inner bevels, remove the secondary edge blur so raised surfaces keep at most one static filled outer shadow and sunken wells use zero blurs, never animate blur, depth, or lift per frame, replace disabled `Opacity` wrappers with muted colors directly, isolate interactive controls and modals in `RepaintBoundary`, keep cards static on hover (preventing mouse-wheel scroll repaints), and replace `ClayStagger`, `JellyTransform`, and continuous 3D hero motion with 100–140 ms compositor-only transitions.

## Considered Options

- **Keep full blurs with a runtime Lite Mode toggle**: Preserves maximum blur depth on high-end GPUs, but keeps two rendering paths to maintain and still ships sluggish defaults to low-end PCs.
- **Zero-blur flat clay**: Eliminates every `MaskFilter.blur` call, including the single static outer shadow, at the cost of a flatter silhouette that loses most of the tactile clay depth.

## Consequences

- Dialogs such as QR Studio no longer repaint 140–190 blurs per hover frame or allocate multi-megapixel nested `saveLayer` buffers during open transitions.
- Future UI components must not re-introduce stroked `MaskFilter.blur`, disabled `Opacity` wrappers around clay surfaces, or per-frame `ClayDecoration` mutation.
