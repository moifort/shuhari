// How large a stored photo may be. The app sends a picture already downscaled
// (`PHOTO_LIMITS.full.edge` on its long side) and a thumbnail; anything beyond these
// bounds is refused at the boundary rather than stored, since the bucket bills every
// byte and the list reads every thumbnail.
export const PHOTO_LIMITS = {
  full: { edge: 2048, bytes: 3 * 1024 * 1024 },
  thumbnail: { edge: 640, bytes: 400 * 1024 },
} as const

// How long a signed link stays readable. Links are minted for a fixed window rather
// than from "now" (see `signingWindow`), so the same photo read twice in that window
// gets the same URL — which is what lets the app's image cache hit.
export const SIGNED_URL_WINDOW_MS = 6 * 60 * 60 * 1000
export const SIGNED_URL_LIFETIME_MS = 24 * 60 * 60 * 1000
