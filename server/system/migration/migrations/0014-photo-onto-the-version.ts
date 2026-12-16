import { MigrationName, MigrationVersion } from '~/system/migration/primitives'
import type { Migration } from '~/system/migration/types'

// Photos are stored now. A version carried a bare `photoPath` string on the contract
// (never written in production: the field was a placeholder), and now carries a
// `photo` — its picture and its thumbnail, by path — while the recipe denormalizes the
// photo of the attempt it opens on (`attemptPhoto`), which a library row reads its
// cover from. This turns any stored `photoPath` into a `photo` read for both (no
// thumbnail was ever made of it), drops one that points outside its cook's own folder
// (it could never be signed for them), and stamps each recipe's `attemptPhoto`.
//
// Forward-only and idempotent: a second run finds nothing left to move and every
// recipe already stamped. The rules are spelled out here rather than imported (see
// migration 13): the twins live in `recipe/business-rules.ts` (`tally`,
// `versionToOpen`).
export const migration0014: Migration = {
  version: MigrationVersion(14),
  name: MigrationName('photo-onto-the-version'),
  migrate: async ({ db }) => {
    const [recipes, versions] = await Promise.all([
      db.collection('recipes').get(),
      db.collection('recipe-versions').get(),
    ])
    let transformed = 0
    const lineages = new Map<string, StoredVersion[]>()
    for (const doc of versions.docs) {
      let version = doc.data() as StoredVersion
      if (typeof version.photoPath === 'string' || version.photoPath === null) {
        const { photoPath, ...rest } = version
        const owned =
          typeof photoPath === 'string' &&
          photoPath.startsWith(`users/${version.userId}/`) &&
          !version.photo
        version = owned ? { ...rest, photo: { path: photoPath, thumbnailPath: photoPath } } : rest
        await doc.ref.set(version)
        transformed++
      }
      const lineage = lineages.get(version.recipeId) ?? []
      lineage.push(version)
      lineages.set(version.recipeId, lineage)
    }
    for (const doc of recipes.docs) {
      const data = doc.data()
      const lineage = lineages.get(data.id) ?? []
      const photo = lineage.length > 0 ? opened(lineage).photo : undefined
      if (sameJson(data.attemptPhoto, photo)) continue
      const { attemptPhoto: _stale, ...rest } = data
      await doc.ref.set({ ...rest, ...(photo ? { attemptPhoto: photo } : {}) })
      transformed++
    }
    return { ok: true, transformed }
  },
}

type StoredPhoto = { path: string; thumbnailPath: string }
type StoredVersion = {
  recipeId: string
  userId: string
  number: number
  rating?: number
  photoPath?: string | null
  photo?: StoredPhoto
}

// The version a recipe opens on: the best-rated (the latest wins a tie), else the latest.
const opened = (lineage: StoredVersion[]) => {
  const rated = lineage.filter(({ rating }) => typeof rating === 'number')
  const pool = rated.length > 0 ? rated : lineage
  return pool.reduce((best, version) =>
    (version.rating ?? 0) > (best.rating ?? 0) ||
    ((version.rating ?? 0) === (best.rating ?? 0) && version.number > best.number)
      ? version
      : best,
  )
}

const sameJson = (a: unknown, b: unknown) => JSON.stringify(a ?? null) === JSON.stringify(b ?? null)
