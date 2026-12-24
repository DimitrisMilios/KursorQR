---
status: accepted
---

# Strict Clean MVVM Layer Boundaries and Uniform Provider DI

The codebase mixed `MultiProvider` registration with constructor prop-drilling, leaked `firebase_auth` (`User?`, `FirebaseAuthException`) into ViewModels and Views, parsed Firestore snapshots inside `models/`, called top-level browser functions directly from ViewModels, imported `widgets/` from `core/` and `services/`, mutated/disposed `DashboardViewModel` inside `_AuthRouteGate.build()`, and wrapped entire screens and dialogs in coarse `ListenableBuilder`s that caused unnecessary full-tree rebuilds (including rebuilding the app underneath an opening `AuthDialog`). We decided to enforce strict unidirectional Clean MVVM boundaries: introduce pure domain models (`AuthUser`, `AuthFailure`) and move Firestore snapshot parsing out of `models/` into `QrLinkRepository` so neither `firebase_auth` nor `cloud_firestore` leaks past `repositories/`; wrap browser side effects (`FileDownloadService`, `LocalImagePickerService`) as injectable services matching `ClipboardService`; move pure brand-icon painting out of `widgets/` into `core/`; standardize dependency injection on `Provider` without duplicate constructor prop-drilling; and scope UI updates with narrow `Selector`s backed by memoized derived state (with no ViewModel lifecycle mutations inside `build()`).

## Considered Options

- **Pragmatic MVVM cleanup (keep Firebase `User?` and existing constructor wiring)**: Smaller immediate diff, but leaves SDK leaks across layers, keeps non-injectable top-level side effects untestable, and retains mixed DI patterns that confuse future contributors.

## Consequences

- ViewModels become pure, deterministic units testable with fake repositories and services without Firebase or widget harnesses.
- Oversized views (`DashboardScreen`, `QrStudioDialog`, `InstantQrSandbox`) decompose cleanly into focused sub-widgets where a single keystroke or toggle only rebuilds the affected leaf widget.
