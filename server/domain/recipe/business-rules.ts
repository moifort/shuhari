import { uniqBy } from 'lodash-es'
import { TagLabel, VersionNumber as toVersionNumber } from '~/domain/recipe/primitives'
import {
  BREW_METHOD_VALUES,
  type BrewMethod,
  type Component,
  type Cover,
  DISH_CATEGORY_VALUES,
  type DishCategory,
  type Photo,
  type Rating,
  type Recipe,
  type RecipeId,
  type RecipeType,
  type RecipeVersion,
  type Tag,
  type VersionNumber,
} from '~/domain/recipe/types'
import { Count } from '~/domain/shared/primitives'
import type { UserId } from '~/domain/shared/types'

// A version that has been cooked and rated (a `rating` is present) — the subset
// bestRating ranks over.
type RatedVersion = RecipeVersion & { rating: Rating }
const isRated = (version: RecipeVersion): version is RatedVersion => version.rating !== undefined

// The library's category sort follows the course order (starter → main → dessert →
// soup → sauce → baking), not the alphabetical order of the enum values. We
// denormalize that business rank (0..5) onto each recipe document so Firestore can
// order by it with a stable cursor — sorting client-side would break pagination.
export const categoryRank = (category: DishCategory): number =>
  DISH_CATEGORY_VALUES.indexOf(category)

// The coffee tab's method sort follows the brewing order (espresso → milk drinks →
// stovetop → pour-over → immersion), not the alphabetical order of the enum values.
// Denormalized onto the recipe document exactly like `categoryRank`, for the same
// reason: sorting client-side would break pagination.
export const methodRank = (method: BrewMethod): number => BREW_METHOD_VALUES.indexOf(method)

// A brew method belongs to a coffee and to nothing else: a dish or a Thermomix
// recipe that carried one — or a coffee that carried none — would be a recipe the
// coffee tab cannot rank. The aggregate-level twin of the `content.kind ===
// recipe.type` invariant, and the reason `Recipe.method` can stay optional.
export const methodMatchesType = (recipe: Pick<Recipe, 'type' | 'method'>): boolean =>
  recipe.type === 'coffee' ? recipe.method !== undefined : recipe.method === undefined

// The recipe carrying this list of links, and the flat ids that go with it. The two
// fields are one fact written twice — the list the cook reads, and the ids Firestore
// can answer `usedBy` on — so a single function writes both and no command is ever in
// a position to let them drift. An emptied list leaves neither field behind: absence
// IS "made of nothing else", the same spelling everywhere in the domain.
export const withComponents = (recipe: Recipe, components: Component[]): Recipe => {
  const { components: _, componentIds: __, ...rest } = recipe
  if (components.length === 0) return rest
  return { ...rest, components, componentIds: components.map(({ recipe: id }) => id) }
}

// The recipe wearing this list of tags. One entry per label — typed twice, a tag is
// still one tag, whatever the case it was typed in, and the first spelling wins. An
// emptied list leaves no field behind: absence IS "filed under nothing", the same
// spelling as `withComponents`.
export const withTags = (recipe: Recipe, tags: Tag[]): Recipe => {
  const { tags: _, ...rest } = recipe
  const worn = uniqBy(tags, ({ label }) => label.toLowerCase())
  return worn.length === 0 ? rest : { ...rest, tags: worn }
}

// What a recipe is filed under the day it is created, before the cook has written a
// word: a Thermomix recipe says so. It is the only thing a row ever told apart from
// a plain dish, and the tag is what says it now — a tag like any other from then on,
// the cook's to reword or to take off.
export const tagsAtBirth = (type: RecipeType): Tag[] =>
  type === 'thermomix' ? [{ label: TagLabel('Thermomix'), icon: 'thermomix' }] : []

export const nextVersionNumber = (lastVersionNumber: VersionNumber) =>
  toVersionNumber(lastVersionNumber + 1)

// The recipe's best attempt across its cooked versions, or nothing when none was
// ever tried. Highest rating wins; a tie breaks toward the most recent version
// (highest number), so the freshest high score is the reference. Returns the version
// itself so callers keep both the rating and its lineage position.
export const bestRating = (versions: RecipeVersion[]): RecipeVersion | undefined =>
  versions
    .filter(isRated)
    .reduce<RatedVersion | undefined>(
      (best, version) =>
        best === undefined ||
        version.rating > best.rating ||
        (version.rating === best.rating && version.number > best.number)
          ? version
          : best,
      undefined,
    )

// How many versions are waiting to be cooked — the very list the recipe sheet's
// flask CTA opens. Only an improvement puts a version there, and cooking it takes it
// off, so the count is what the recipe still owes the kitchen, never what it went
// through.
export const toTestCount = (versions: RecipeVersion[]): number =>
  versions.filter(({ toTest }) => toTest === true).length

// What a library row says of the lineage: its best rating, how many versions it
// holds, how many still owe a try. Denormalized onto the recipe document
// (`Recipe.bestRating`, `versionCount`, `toTestCount`) so a page of the library
// never reads a version, like `standing` for the order.
// The photo of the attempt it opens on rides along for the same reason: the row's
// cover is chosen from it first (`cover`). An empty lineage — a recipe being
// restored without its versions — opens on nothing and carries no photo.
export const tally = (
  versions: RecipeVersion[],
): Pick<Recipe, 'bestRating' | 'versionCount' | 'toTestCount' | 'attemptPhoto'> => {
  const best = bestRating(versions)
  const opened = versions.length > 0 ? versionToOpen(versions) : undefined
  return {
    ...(best ? { bestRating: best.rating } : {}),
    versionCount: Count(versions.length),
    toTestCount: Count(toTestCount(versions)),
    ...(opened?.photo ? { attemptPhoto: opened.photo } : {}),
  }
}

// The picture a recipe is shown with, or nothing — the app then draws its
// placeholder. A real photo always wins over a generated one: the attempt the recipe
// opens on first (it is what the sheet shows), then the photo the cook gave the
// recipe, and only then the illustration generated for it.
export const cover = (
  recipe: Pick<Recipe, 'attemptPhoto' | 'photo' | 'illustration'>,
): Cover | undefined => {
  if (recipe.attemptPhoto) return { source: 'attempt', photo: recipe.attemptPhoto }
  if (recipe.photo) return { source: 'recipe', photo: recipe.photo }
  if (recipe.illustration) return { source: 'illustration', photo: recipe.illustration }
  return undefined
}

// The picture the sheet shows for one version: that version's own photo, then the
// recipe's — the same order as `cover`, read from the version on screen.
export const versionCover = (
  recipe: Pick<Recipe, 'photo' | 'illustration'>,
  version: Pick<RecipeVersion, 'photo'>,
): Cover | undefined => cover({ ...recipe, attemptPhoto: version.photo })

// Where a cook's photos live in the bucket. Every path starts with the cook's own
// folder, so a whole account goes with one prefix and a path read back from storage
// (a restored backup) is checked against it before it is ever signed (`ownsPhoto`).
export const userPhotoFolder = (userId: UserId) => `users/${userId}/`
export const recipePhotoFolder = (userId: UserId, recipeId: RecipeId) =>
  `${userPhotoFolder(userId)}recipes/${recipeId}/`
export const attemptPhotoFolder = (userId: UserId, recipeId: RecipeId) =>
  `${recipePhotoFolder(userId, recipeId)}attempts/`
export const coverPhotoFolder = (userId: UserId, recipeId: RecipeId) =>
  `${recipePhotoFolder(userId, recipeId)}photo/`
export const illustrationFolder = (userId: UserId, recipeId: RecipeId) =>
  `${recipePhotoFolder(userId, recipeId)}illustration/`

export const ownsPhoto = (userId: UserId, photo: Photo): boolean =>
  photo.path.startsWith(userPhotoFolder(userId)) &&
  photo.thumbnailPath.startsWith(userPhotoFolder(userId))

// Every photo a notebook points to — what a sweep must keep.
export const referencedPhotos = (recipes: Recipe[], versions: RecipeVersion[]): Photo[] =>
  [
    ...recipes.flatMap(({ photo, illustration }) => [photo, illustration]),
    ...versions.map(({ photo }) => photo),
  ].filter((photo): photo is Photo => photo !== undefined)

// Whether the recipe belongs in the favourites lens: any version hearted is enough.
// Deliberately not `versionToOpen(versions).favorite` — the heart is a mark the cook
// put on an attempt, and a mark must not disappear because another version took a
// better rating. Denormalized onto the recipe document (`Recipe.favorite`) so
// Firestore can filter on it, like `lastWorkedOn` onto `updatedAt`.
export const favorited = (versions: RecipeVersion[]): boolean =>
  versions.some(({ favorite }) => favorite === true)

// Where a recipe stands within its course (or its brew method) — what the library
// ranks on inside a section, highest first: a hearted recipe stands above everything,
// then the best rating decides, and a recipe never cooked stands last. A heart
// deliberately flattens the rating under it: the row of a favourite shows the heart
// and no stars, so ranking favourites on a number the cook cannot see would be an
// order nothing on screen explains — `updatedAt` desc orders them instead, as it
// breaks every other tie. Denormalized onto the recipe document (`Recipe.standing`)
// so Firestore can order and page on it, like `lastWorkedOn` onto `updatedAt`.
export const HEARTED_STANDING = 10
export const standing = (versions: RecipeVersion[]): number =>
  favorited(versions) ? HEARTED_STANDING : (bestRating(versions)?.rating ?? 0)

// Which version the recipe sheet opens on when entered from the home: the best-rated
// one, falling back to the latest version when nothing was ever cooked (a brand-new,
// untried recipe). A version that still owes a cook is never opened — the sheet shows
// what is known to work, and the versions waiting to be tried are reached through the
// flask CTA. Assumes a non-empty lineage (a recipe always owns at least its v1).
export const versionToOpen = (versions: RecipeVersion[]): RecipeVersion =>
  bestRating(versions) ?? versions.reduce((a, b) => (b.number > a.number ? b : a))

// When the recipe was last worked on: the date of the version it opens on — the
// reference version, the one the cook would make again. It is what the library
// files and sorts a recipe by, so the notebook is ordered by cooking, not by
// housekeeping: renaming a recipe, refiling it or hearting it touches the document
// without touching the kitchen, and none of them moves this date. The consequence
// is deliberate: a fresh attempt rated below the reference leaves the recipe where
// it was, because the version that answers for the recipe has not changed.
// Denormalized onto the recipe document (`Recipe.updatedAt`) so Firestore can order
// and page on it — like `categoryRank`, a derived value the write side stamps.
export const lastWorkedOn = (versions: RecipeVersion[]): Date => versionToOpen(versions).updatedAt
