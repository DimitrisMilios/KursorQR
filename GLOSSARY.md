# KursorQR

A privacy-first dynamic QR code and smart mobile app redirection platform with zero tracking cookies, zero IP logging, and a tactile styling studio.

## Language

### Dynamic Routing

**QR Link**:
A saved dynamic routing record owned by an account and addressed by a permanent Slug.
_Avoid_: QR code (for the saved record), short link, dynamic link, slot

**Slug**:
The permanent URL-safe identifier (3–48 characters) that uniquely addresses a QR Link.
_Avoid_: Short link slug, link identifier

**Redirect URL**:
The scannable `/r/<slug>` URL encoded inside a QR code that resolves to a QR Link's Destinations.
_Avoid_: Short URL

**Destination**:
One of the target URLs—Web fallback, iOS App Store, or Google Play—that a QR Link routes scanners to based on device OS.
_Avoid_: Target link, fallback website

**Link Status**:
Whether a QR Link is **Active** (redirects scanners) or **Paused** (shows a paused notice without redirecting).
_Avoid_: Disabled

### QR Styling

**QR Style**:
The persisted visual configuration of a QR code, including colors, gradient, module shape, Center Icon, and error correction level.
_Avoid_: Design (in user-facing copy)

**QR Studio**:
The workspace styling editor for customizing and exporting a saved QR Link's QR Style.
_Avoid_: Designer

**Instant QR Studio**:
The public, no-account QR code generator on the landing page.
_Avoid_: Sandbox, Instant QR Sandbox (in user-facing copy)

**Center Icon**:
A built-in vector icon placed in the center of a QR code.
_Avoid_: Emblem, logo (when referring to built-in icons)

**Local Logo**:
A custom image selected from the user's device and rendered in browser memory only, never uploaded to servers.
_Avoid_: Uploaded logo, server logo

### Account & Privacy

**Free Quota**:
The account allowance of up to 10 saved QR Links on the free tier.
_Avoid_: Free limit, quota ledger, QR slots (in user-facing copy)

**Account & Privacy**:
The account settings surface for inspecting Free Quota, exporting account data as JSON, and erasing the account and all QR Links.
_Avoid_: Account & GDPR, Account & GDPR privacy, Account & Privacy Settings

**Privacy & Cookies**:
The GDPR transparency disclosure explaining zero tracking cookies, zero IP logging, and strictly necessary sign-in session storage.
_Avoid_: Privacy & cookie policy, GDPR privacy & cookie disclosure
