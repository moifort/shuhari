import { randomUUID } from 'node:crypto'
import * as Sentry from '@sentry/node'
import { photoBucket } from '~/system/firebase'
import { SIGNED_URL_LIFETIME_MS, SIGNED_URL_WINDOW_MS } from '~/system/photo/limits'
import { PhotoPath } from '~/system/photo/primitives'
import type { PhotoPath as PhotoPathType, PhotoUpload, StoredPhoto } from '~/system/photo/types'

// The private photo bucket — the only way a picture goes in or comes out. Nothing
// here knows what a photo is OF: the caller hands a folder (which the recipe domain
// derives from the cook and the recipe) and gets paths back. The bucket refuses every
// client and every public reader (see infra/storage.tf); the app reads a photo through
// a signed link minted here, never through its path.
export namespace PhotoStorage {
  // Write the picture and its thumbnail under `folder` (ending with `/`), each under a
  // fresh random name: a new photo never overwrites an old one, so a failed command
  // can drop what it uploaded without touching what was there.
  export const store = async (folder: string, upload: PhotoUpload): Promise<StoredPhoto> => {
    const name = randomUUID()
    const path = PhotoPath(`${folder}${name}.jpg`)
    // No thumbnail of its own (an older app sent the picture alone): one object, read
    // for both.
    if (upload.thumbnail === upload.full) {
      await write(path, upload.full.bytes)
      return { path, thumbnailPath: path }
    }
    const thumbnailPath = PhotoPath(`${folder}${name}-thumb.jpg`)
    return writePair({ path, thumbnailPath }, [
      write(path, upload.full.bytes),
      write(thumbnailPath, upload.thumbnail.bytes),
    ])
  }

  // Duplicate a stored photo under another folder — a copied version takes its photo
  // along, and two recipes must never share an object one of them could delete.
  export const copy = async (photo: StoredPhoto, folder: string): Promise<StoredPhoto> => {
    const name = randomUUID()
    const path = PhotoPath(`${folder}${name}.jpg`)
    const thumbnailPath =
      photo.thumbnailPath === photo.path ? path : PhotoPath(`${folder}${name}-thumb.jpg`)
    const bucket = photoBucket()
    const copies = [bucket.file(photo.path).copy(bucket.file(path))]
    if (thumbnailPath !== path)
      copies.push(bucket.file(photo.thumbnailPath).copy(bucket.file(thumbnailPath)))
    return writePair({ path, thumbnailPath }, copies)
  }

  // Wait for both writes before cleaning up. A late successful upload must not
  // recreate an orphan just after its sibling failed.
  const writePair = async (target: StoredPhoto, writes: Promise<unknown>[]) => {
    const results = await Promise.allSettled(writes)
    const failure = results.find((result) => result.status === 'rejected')
    if (failure) {
      await remove([target])
      throw failure.reason
    }
    return target
  }

  // Delete photos the notebook no longer points to. Best effort and idempotent: an
  // object already gone is what was wanted, and a failure leaves an orphan the next
  // sweep (`removeAllExcept`) collects — never a broken reference.
  export const remove = async (photos: StoredPhoto[]): Promise<void> => {
    const paths = [...new Set(photos.flatMap(({ path, thumbnailPath }) => [path, thumbnailPath]))]
    if (!paths.length) return
    try {
      const bucket = photoBucket()
      await Promise.all(paths.map((path) => bucket.file(path).delete({ ignoreNotFound: true })))
    } catch (error) {
      Sentry.captureException(error)
    }
  }

  // Delete everything under a folder — a recipe deleted, an account erased.
  export const removeUnder = async (folder: string): Promise<void> => {
    await photoBucket().deleteFiles({ prefix: folder, force: true })
  }

  // Delete everything under a folder the notebook no longer references — the sweep
  // after a restore replaced the whole notebook.
  export const removeAllExcept = async (folder: string, kept: Set<string>): Promise<number> => {
    const [files] = await photoBucket().getFiles({ prefix: folder })
    const orphans = files.filter(({ name }) => !kept.has(name))
    await Promise.all(orphans.map((file) => file.delete({ ignoreNotFound: true })))
    return orphans.length
  }

  // The link the app reads one stored object through: signed, read-only, and stable
  // for a whole window so the app's image cache recognises a photo it already loaded.
  export const url = (path: PhotoPathType): Promise<string> => signedUrl(path)

  const write = (path: PhotoPathType, bytes: Buffer) =>
    photoBucket()
      .file(path)
      .save(bytes, {
        resumable: false,
        contentType: 'image/jpeg',
        metadata: { cacheControl: 'private, max-age=86400' },
      })

  // Minted links, per instance: signing costs a round trip to IAM, and the same path
  // in the same window always signs to the same link anyway.
  const minted = new Map<string, Promise<string>>()
  const MAX_MINTED = 5000

  const signedUrl = (path: PhotoPathType): Promise<string> => {
    const windowStart = Math.floor(Date.now() / SIGNED_URL_WINDOW_MS) * SIGNED_URL_WINDOW_MS
    const key = `${windowStart}:${path}`
    const known = minted.get(key)
    if (known) return known
    if (minted.size >= MAX_MINTED) minted.clear()
    const link = photoBucket()
      .file(path)
      .getSignedUrl({
        version: 'v4',
        action: 'read',
        accessibleAt: new Date(windowStart),
        expires: windowStart + SIGNED_URL_WINDOW_MS + SIGNED_URL_LIFETIME_MS,
      })
      .then(([url]) => url)
    // A failed signature must not be served from the cache for the rest of the window.
    link.catch(() => minted.delete(key))
    minted.set(key, link)
    return link
  }
}
