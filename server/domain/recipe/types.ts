import type { Brand } from 'ts-brand'
import type { Count, UserId } from '~/domain/shared/types'
import type { PhotoPath } from '~/system/photo/types'

// The culinary experiment domains. Drives the shape of a version's content and the
// tab the recipe lives in — never a badge: what the cook reads on a row is its tags.
// `dish` is a cooked dish, `thermomix` a Thermomix recipe, `coffee` a brewed coffee.
export const RECIPE_TYPE_VALUES = ['dish', 'thermomix', 'coffee'] as const
export type RecipeType = (typeof RECIPE_TYPE_VALUES)[number]

// How a coffee is brewed — the axis the coffee tab reads on, what the dish
// category is to cooking. Detected by the AI at import and held on the aggregate:
// changing the brew method makes it another coffee, not another version of this
// one. The array order IS the business rank — see `methodRank`.
export const BREW_METHOD_VALUES = [
  'espresso',
  'americano',
  'flat-white',
  'cappuccino',
  'latte',
  'moka', // stovetop pot — Bialetti
  'v60',
  'chemex',
  'drip', // filter machine — Moccamaster
  'aeropress',
  'french-press',
  'cold-brew',
  'other',
] as const
export type BrewMethod = (typeof BREW_METHOD_VALUES)[number]

// The course a dish belongs to. Detected by the AI at import and drives sorting
// in the library (starter → main → dessert → soup → sauce → baking → drink). The
// array order IS the business rank — see `categoryRank`.
export const DISH_CATEGORY_VALUES = [
  'starter',
  'main',
  'dessert',
  'soup',
  'sauce',
  'baking',
  'drink',
] as const
export type DishCategory = (typeof DISH_CATEGORY_VALUES)[number]

// The pictograms a tag can wear — what stands for it on a library row, where there is
// no room for its words. Technical English symbols, never an icon file's name: the
// app owns the drawing, so redrawing one costs nothing here. Unranked, like
// `OVEN_PROGRAM_VALUES`: nothing sorts on a tag.
export const TAG_ICON_VALUES = [
  'thermomix',
  'oven',
  'microwave',
  'barbecue',
  'pan',
  'freezer',
  'quick',
  'slow', // low and slow — the shoulder that takes the afternoon
  'vegetarian',
  'fish',
  'guests',
  'kids',
  'festive',
] as const
export type TagIcon = (typeof TAG_ICON_VALUES)[number]

// How the paginated library is ordered. `updatedAt` honours the requested
// direction; `category` and `method` always follow their fixed business rank (see
// `categoryRank` / `methodRank`), then the recipe's `standing` (hearted first, then
// the best rating), with `updatedAt` desc as the last key.
export type RecipeSort = 'updatedAt' | 'category' | 'method'
export type SortOrder = 'asc' | 'desc'

export type RecipeId = Brand<string, 'RecipeId'>
export type RecipeTitle = Brand<string, 'RecipeTitle'>
export type VersionNumber = Brand<number, 'VersionNumber'>
export type Rating = Brand<number, 'Rating'> // integer 1..5
export type Remarks = Brand<string, 'Remarks'>
export type IngredientName = Brand<string, 'IngredientName'>
export type IngredientQuantity = Brand<string, 'IngredientQuantity'>
export type StepText = Brand<string, 'StepText'>
export type Tip = Brand<string, 'Tip'>
export type TagLabel = Brand<string, 'TagLabel'>
export type Warning = Brand<string, 'Warning'>
export type ThermomixTime = Brand<string, 'ThermomixTime'>
export type ThermomixTemperature = Brand<string, 'ThermomixTemperature'>
export type ThermomixSpeed = Brand<string, 'ThermomixSpeed'>
export type CoffeeGrind = Brand<string, 'CoffeeGrind'>
export type CoffeeWater = Brand<string, 'CoffeeWater'>
export type CoffeeTemperature = Brand<string, 'CoffeeTemperature'>
export type CoffeeTime = Brand<string, 'CoffeeTime'>
export type CoffeeYield = Brand<string, 'CoffeeYield'>
export type CoffeeBeanName = Brand<string, 'CoffeeBeanName'>
export type CoffeeCountry = Brand<string, 'CoffeeCountry'>
export type CoffeeProducer = Brand<string, 'CoffeeProducer'>
export type CoffeeDose = Brand<string, 'CoffeeDose'>
export type CoffeeWaterKind = Brand<string, 'CoffeeWaterKind'>
export type CoffeeMilkKind = Brand<string, 'CoffeeMilkKind'>
export type CoffeeMilkAmount = Brand<string, 'CoffeeMilkAmount'>
export type CoffeeMachine = Brand<string, 'CoffeeMachine'>
export type CoffeeGrinder = Brand<string, 'CoffeeGrinder'>
export type CoffeeProfile = Brand<string, 'CoffeeProfile'>

// The oven's heating functions — what the dial selects. Technical English symbols,
// never a manufacturer's code: `system/electrolux/program.ts` is the only place that
// knows how a given model spells them, so a new oven costs one mapping table and
// nothing else anywhere. Unranked, unlike `BREW_METHOD_VALUES`: nothing sorts on a
// heating function.
export const OVEN_PROGRAM_VALUES = [
  'conventional', // top + bottom heat, the default of every recipe book
  'convection', // fan-assisted hot air
  'convection-humid',
  'top-heat',
  'bottom-heat',
  'grill',
  'turbo-grill', // grill + fan
  'pizza', // bottom-biased, for a crisp base
  'air-fry', // high fan, low fat
  'steam',
  'steam-combi', // steam + hot air
  'defrost',
  // The oven's OWN programme — "Quiche et tarte fine" and its kin. Not a heating
  // function but a recipe the appliance runs, varying heat and humidity over time,
  // which is why it cannot be rewritten as one of the above: reproducing it means
  // sending the appliance its own code back. `OvenProfile.assisted` carries that
  // code, and this value is what says to read it.
  'assisted',
] as const
export type OvenProgram = (typeof OVEN_PROGRAM_VALUES)[number]

// The oven's numeric dials. Real numbers, not the display strings a Thermomix
// setting is: these are the only recipe values something is computed on — they
// leave as an appliance command.
export type OvenTemperature = Brand<number, 'OvenTemperature'> // integer °C
export type OvenDuration = Brand<number, 'OvenDuration'> // integer minutes
export type OvenCoreTemperature = Brand<number, 'OvenCoreTemperature'> // integer °C

// One of the oven's own assisted-cooking programmes, as the appliance names it
// ("ASSIST_QUICHEANDTARTETHIN"). Opaque on purpose: the notebook neither parses it
// nor curates the catalogue, it copies the code and hands it back.
export type AssistedProgram = Brand<string, 'AssistedProgram'>

// What goes in, with its measured quantity ("Gin" → "50 ml", "Beurre" → "170 g").
// The shopping-list view of the recipe. Ordered list, never a map.
export type Ingredient = {
  name: IngredientName
  quantity: IngredientQuantity
}

// Thermomix settings for one step, display-oriented strings (no computation is
// ever done on them — "Varoma" and "pétrin" are valid values, not numbers).
// Every field absent (`{}`) means "this step carries no Thermomix setting" — the
// single representation of a plain step inside a `ThermomixStep`.
export type ThermomixSettings = {
  time?: ThermomixTime // "3 min", "30 s", "1 h 10 min"
  temperature?: ThermomixTemperature // "100°C", "Varoma"
  speed?: ThermomixSpeed // "5", "3,5", "pétrin", "mijotage", "turbo"
  reverse?: boolean // reverse rotation
}

// How much of a linked recipe this one takes, as a multiplier of what that recipe
// writes: 0.2 is a fifth of it, 1 is it as written. A real number, not a display
// string — it is one of the very few recipe values something is computed on, like
// the oven's dials. Derived at link time from a target quantity the cook types on
// one of the linked recipe's lines ("my flour is 100 g", where it writes 500 g);
// the factor is what is stored, so the link keeps holding as that recipe changes.
export type ComponentScale = Brand<number, 'ComponentScale'>

// A recipe this one is made of, at the quantity it takes of it — the poolish of a
// bread dough, the pasta dough of a ravioli. It holds the RECIPE, never a version:
// which version answers for it is derived at read time (`versionToOpen`), so the
// poolish keeps improving on its own and the bread follows without a single write.
export type Component = {
  recipe: RecipeId
  scale: ComponentScale
}

// A word the cook files a recipe under, in their own words ("Thermomix", "Batch
// cooking", "Noël"), with the pictogram that stands for it where there is no room
// for the word. The icon is optional: a tag without one is read on the recipe sheet
// and simply does not show on a library row.
export type Tag = {
  label: TagLabel
  icon?: TagIcon
}

// A picture in the private bucket: the photo and its thumbnail, by path. Paths never
// leave the server — GraphQL hands out signed links (see `PhotoStorage.urls`).
export type Photo = { path: PhotoPath; thumbnailPath: PhotoPath }

// Where the picture a recipe is shown with comes from, in the order it is chosen
// (`cover`): the photo of the attempt the recipe opens on, then the photo the cook
// gave the recipe itself, then an illustration generated for it. The source is
// carried to the app so a generated picture is always labelled as one.
export const COVER_SOURCE_VALUES = ['attempt', 'recipe', 'illustration'] as const
export type CoverSource = (typeof COVER_SOURCE_VALUES)[number]
export type Cover = { source: CoverSource; photo: Photo }

export type VersionOriginKind = 'import' | 'ai-proposal' | 'manual'
export type VersionOrigin = { kind: VersionOriginKind; detail?: string }

// The lineage entry lives in its own module (the type-agnostic versioning
// envelope), re-exported here so callers keep a single recipe-domain import.
export type { RecipeVersion } from '~/domain/recipe/version'

// The aggregate root. A light pointer document: the heavy version data lives in
// the satellite `recipe-versions` collection keyed `${recipeId}_${number}`. The
// recipe carries no reference/pending pointers: the best rating and the version
// to open are derived from the lineage (see `bestRating`/`versionToOpen`).
export type Recipe = {
  id: RecipeId
  userId: UserId
  type: RecipeType
  // Aggregate-level identity: the dish category is fixed at import and never
  // changes across versions (unlike the versioned recipe content). A coffee is a
  // `drink` — its own axis is `method`.
  category: DishCategory
  // How the coffee is brewed. Aggregate-level identity like `category`, and present
  // if and only if `type === 'coffee'` — the invariant `RecipeCommand.create` and
  // `update` enforce, returning `'method-mismatch'`. Absent, never `null`.
  method?: BrewMethod
  title: RecipeTitle
  // Whether any version of it is hearted — `favorited(versions)`, denormalized here
  // so Firestore can filter the library's favourites lens on a flat field (like
  // `updatedAt` carrying `lastWorkedOn`, and `categoryRank`). Never written by the
  // cook: `updateFavorite` hearts a VERSION, and every command that rewrites the
  // lineage restamps this. Absent rather than false, so presence is the single
  // spelling the query matches on.
  favorite?: true
  // Where the recipe stands within its course — `standing(versions)`: hearted first,
  // then the best rating, never cooked last. Denormalized for the same reason as
  // `favorite`, and restamped by the same commands; required on every document,
  // since Firestore silently drops from an ordered query the ones missing the field.
  standing: number
  // What a library row says of the lineage — `tally(versions)`: its best rating
  // (absent when nothing was ever cooked), how many versions it holds, and how many
  // still owe a try. Denormalized so a page of the library reads recipes and nothing
  // else: resolved from the versions, twenty rows cost the whole lineage of each.
  // Restamped by the same commands as `standing`.
  bestRating?: Rating
  versionCount: Count
  toTestCount: Count
  // What the cook files it under. Aggregate level like `category`: a tag says what
  // the recipe IS (made on the Thermomix, for guests), which no iteration changes.
  // Ordered as the cook wrote them, one entry per label (`withTags`). Absent rather
  // than empty, like every other absence in the domain.
  tags?: Tag[]
  // The recipes this one is made of, with the quantity it takes of each. Aggregate
  // level, deliberately: the cook links from the recipe sheet, the link holds for
  // every version of it, and no iteration has to carry it forward. Ordered by when
  // they were linked, one entry per recipe (`linkComponent` upserts). Absent rather
  // than empty, like every other absence in the domain.
  components?: Component[]
  // The same links, ids alone. Denormalized for one reason: `array-contains` cannot
  // query an array of objects, and this is what makes the link readable the OTHER
  // way round — `usedBy`, the recipes a given one is used by. Derived, never a value
  // of its own: `withComponents` writes the two together and nothing else writes
  // either. Same denormalization as `categoryRank` or `favorite`.
  componentIds?: RecipeId[]
  // The photo the cook gave the recipe itself — the dish as it should look, rather
  // than one attempt at it. Set and removed from the edit sheet; never generated.
  photo?: Photo
  // A picture generated for a recipe that has no photo at all — written only by the
  // illustration backfill, never over a photo, and never counted as an attempt. The
  // app labels it as generated wherever it shows it.
  illustration?: Photo
  // The photo of the attempt the recipe opens on (`versionToOpen`), denormalized by
  // `tally` like `bestRating`, so a page of the library picks each row's cover without
  // reading a version. Derived, never written by the cook.
  attemptPhoto?: Photo
  // Highest version number ever allocated — a monotonic allocator, never decremented
  // when a version is deleted, so a number is never reused by a later iteration.
  lastVersionNumber: VersionNumber
  createdAt: Date
  // When the recipe was last worked on — NOT when the document was last written.
  // It carries `lastWorkedOn(versions)`, the date of the version the recipe opens
  // on, denormalized here so Firestore can order and page the library on it. Every
  // command that rewrites the lineage restamps it; the ones that only touch the
  // aggregate (`update`, `updateWarnings`) deliberately leave it alone.
  updatedAt: Date
}
