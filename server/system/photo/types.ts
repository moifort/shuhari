import type { Brand } from 'ts-brand'

// Where a photo lives in the private bucket, e.g. `users/u1/recipes/r1/attempts/9f…jpg`.
// Never handed to a client: the app only ever reads a short-lived signed URL of it.
export type PhotoPath = Brand<string, 'PhotoPath'>

// A JPEG that passed the boundary checks — its bytes, and the size its header declares.
export type Jpeg = { bytes: Buffer; width: number; height: number }

// What a cook sends for one photo: the picture itself and the thumbnail the app
// derived from it. The app downscales both before sending — the server has no image
// codec and only checks that what it stores is a JPEG of a bounded size.
export type PhotoUpload = { full: Jpeg; thumbnail: Jpeg }

// One stored photo: the picture and its thumbnail, two objects side by side. A
// thumbnail path equal to the full path is a photo stored without a thumbnail (an
// older app that sent none): readers then simply load the full picture twice.
export type StoredPhoto = { path: PhotoPath; thumbnailPath: PhotoPath }
