# App-Open Popup — Client Behaviour

**Audience:** Backend / Admin panel team
**Client status:** Implemented, **not yet released**. Keep the `addons.popup`
bridge until a release containing this change is live.

## Endpoints used

| Call | When |
|---|---|
| `GET /api/app-open` → `data.popup` | Once per app open, 15 seconds after the dashboard's onboarding steps are done, only if the dashboard is on top |
| `POST /api/app-open/popup/:popupId/dismiss` | When the user closes the popup; failures are ignored |

`addons.popup` is no longer read. Carousel and inline banners still come from
`GET /api/dashboard/banners`.

## What the app shows

- The popup **image**, a ✕ button, and the app's own "Connect on WhatsApp"
  button.
- `title`, `description` and `button.label` are **not displayed**.
- A popup with an empty `imageUrl`, or an image that fails to load, is not
  seen by the user, but the server has already counted it as shown. Always set
  a working image.

## Tapping the image

- `button.link` is opened the same way as a banner tap: an in-app page from
  [BANNER_INTERNAL_LINKS.md](BANNER_INTERNAL_LINKS.md), otherwise an external
  URL.
- `premium://home` is **not** a recognised page. Use
  `premium://premium-features`.
- With `button: null`, tapping the image does nothing.

## Dismiss

Sent for ✕, tapping outside, back, and tapping through the image. Not sent for
the `legacy` popup or when the image failed to load.

Nothing about the popup is cached or remembered on the device.
