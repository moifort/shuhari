import {
  attemptPhotoFolder,
  coverPhotoFolder,
  recipePhotoFolder,
  referencedPhotos,
  userPhotoFolder,
} from '~/domain/recipe/business-rules'
import {
  type CopyVersionInput,
  RecipeCommand,
  type RecordAttemptInput,
} from '~/domain/recipe/command'
import { randomRecipeId } from '~/domain/recipe/primitives'
import { RecipeQuery } from '~/domain/recipe/query'
import type { Photo, RecipeId, VersionNumber } from '~/domain/recipe/types'
import type { UserId } from '~/domain/shared/types'
import { PhotoStorage } from '~/system/photo'
import type { PhotoUpload } from '~/system/photo/types'

// The recipe commands that move a photo, with the bucket kept in step. Firestore and
// the bucket cannot share a transaction, so the order is what keeps them honest: an
// upload goes in BEFORE the document that points to it (a failed write leaves an
// orphan, dropped right away, never a broken link), and a replaced or deleted photo
// goes AFTER the document stopped pointing to it (a failed delete leaves an orphan the
// restore sweep collects, never a link to nothing).
export namespace RecipeUseCase {
  // Delete a recipe and everything attached to it. Its versions (each carrying its
  // own attempt outcome) cascade with the recipe command, then every photo under the
  // recipe's folder goes; AI proposals are ephemeral, so there is nothing else.
  export const removeCompletely = async (userId: UserId, recipeId: RecipeId) => {
    const result = await RecipeCommand.remove(userId, recipeId)
    if (result === 'not-found') return 'not-found'
    await PhotoStorage.removeUnder(recipePhotoFolder(userId, recipeId))
    return undefined
  }

  // Delete one version, and its photo with it. Deleting the sole version deletes the
  // recipe, and then the whole folder goes.
  export const removeVersion = async (
    userId: UserId,
    recipeId: RecipeId,
    number: VersionNumber,
  ) => {
    // Only the transaction that removed the version knows whether it was the last.
    const result = await RecipeCommand.removeVersion(userId, recipeId, number)
    if (result === 'not-found') return result
    if (result.removed === 'recipe')
      await PhotoStorage.removeUnder(recipePhotoFolder(userId, recipeId))
    else if (result.photo) await PhotoStorage.remove([result.photo])
    return undefined
  }

  // Record a cook, with the photo of the plate when there is one. The outcome replaces
  // the previous one, photo included: a re-cook without a photo erases the old one.
  export const recordAttempt = async (
    userId: UserId,
    input: Omit<RecordAttemptInput, 'photo'>,
    upload?: PhotoUpload,
  ) => {
    const before = await attemptPhotoOf(input.recipeId, input.versionNumber)
    const result = await withAttemptPhoto(userId, input.recipeId, upload, (photo) =>
      RecipeCommand.recordAttempt(userId, { ...input, ...(photo ? { photo } : {}) }),
    )
    // Once committed, a cleanup failure must never enter the upload rollback path.
    if (result !== 'not-found' && before) await PhotoStorage.remove([before])
    return result
  }

  // Store the photo of an attempt, run the command that points to it, and drop the
  // upload again when the command refused — the shared spine of both attempt flows
  // (`recordAttempt` here, `ProposalUseCase.accept` for the cook that asks for more).
  export const withAttemptPhoto = async <R>(
    userId: UserId,
    recipeId: RecipeId,
    upload: PhotoUpload | undefined,
    run: (photo: Photo | undefined) => Promise<R>,
  ): Promise<R> => {
    const photo = upload
      ? await PhotoStorage.store(attemptPhotoFolder(userId, recipeId), upload)
      : undefined
    try {
      const result = await run(photo)
      if (photo && typeof result === 'string') await PhotoStorage.remove([photo])
      return result
    } catch (error) {
      if (photo) await PhotoStorage.remove([photo])
      throw error
    }
  }

  // The photo an attempt is about to replace — read before the write, deleted only
  // once the write landed (which is also what proves the recipe is the cook's own).
  export const attemptPhotoOf = async (recipeId: RecipeId, number: VersionNumber) => {
    const version = await RecipeQuery.versionBy(recipeId, number)
    return version === 'not-found' ? undefined : version.photo
  }

  export const forgetPhotos = (photos: (Photo | undefined)[]) =>
    PhotoStorage.remove(photos.filter((photo): photo is Photo => photo !== undefined))

  // Copy a version into a recipe of its own, its photo duplicated into the new
  // recipe's folder: the two recipes never share an object.
  export const copyVersion = async (
    userId: UserId,
    input: Omit<CopyVersionInput, 'id' | 'photo'>,
  ) => {
    const id = randomRecipeId()
    const source = await RecipeQuery.versionBy(input.recipeId, input.number)
    // Only the cook's own version is copied; a stranger's answers 'not-found' from the
    // command, and none of its bytes is ever duplicated.
    const owned = source !== 'not-found' && source.userId === userId ? source : undefined
    const photo = owned?.photo
      ? await PhotoStorage.copy(owned.photo, attemptPhotoFolder(userId, id))
      : undefined
    const result = await RecipeCommand.copyVersion(userId, {
      ...input,
      id,
      ...(photo ? { photo } : {}),
    })
    if (result === 'not-found' && photo) await PhotoStorage.remove([photo])
    return result
  }

  // Give the recipe a photo of its own, or take it off (no upload).
  export const updatePhoto = async (userId: UserId, recipeId: RecipeId, upload?: PhotoUpload) => {
    const photo = upload
      ? await PhotoStorage.store(coverPhotoFolder(userId, recipeId), upload)
      : undefined
    const result = await RecipeCommand.updatePhoto(userId, recipeId, photo)
    if (result === 'not-found') {
      if (photo) await PhotoStorage.remove([photo])
      return result
    }
    if (result.replaced) await PhotoStorage.remove([result.replaced])
    return result.recipe
  }

  // Every photo of a cook, gone — the account is being erased.
  export const forget = async (userId: UserId) => {
    await RecipeCommand.forget(userId)
    await PhotoStorage.removeUnder(userPhotoFolder(userId))
  }

  // After the notebook was replaced wholesale (a restore): delete every photo of the
  // cook that no recipe and no version points to any more.
  export const sweepPhotos = async (userId: UserId) => {
    const [recipes, versions] = await Promise.all([
      RecipeQuery.all(userId),
      RecipeQuery.allVersions(userId),
    ])
    const kept = new Set(
      referencedPhotos(recipes, versions).flatMap(({ path, thumbnailPath }) => [
        path,
        thumbnailPath,
      ]),
    )
    return PhotoStorage.removeAllExcept(userPhotoFolder(userId), kept)
  }
}
