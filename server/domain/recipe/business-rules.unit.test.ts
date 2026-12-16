import { describe, expect, test } from 'bun:test'
import {
  bestRating,
  categoryRank,
  cover,
  nextVersionNumber,
  ownsPhoto,
  standing,
  tagsAtBirth,
  tally,
  toTestCount,
  versionToOpen,
  withComponents,
  withTags,
} from '~/domain/recipe/business-rules'
import {
  type ComponentScale,
  DISH_CATEGORY_VALUES,
  type Photo,
  type Rating,
  type Recipe,
  type RecipeId,
  type RecipeTitle,
  type RecipeVersion,
  type TagLabel,
  type VersionNumber,
} from '~/domain/recipe/types'

const v = (n: number) => n as VersionNumber
const rating = (n: number) => n as Rating

// Minimal RecipeVersion fixture: bestRating/versionToOpen/toTestCount/standing only
// read `number`, `rating`, `toTest`, `basedOn` and `favorite`. An absent rating means the version was
// never cooked — the domain always writes the rating and the cook date together.
const version = (
  number: number,
  opts: { rating?: number; basedOn?: number; toTest?: true; favorite?: true } = {},
): RecipeVersion =>
  ({
    number: v(number),
    ...(opts.rating === undefined ? {} : { rating: rating(opts.rating), executedAt: new Date() }),
    ...(opts.basedOn === undefined ? {} : { basedOn: v(opts.basedOn) }),
    ...(opts.toTest === undefined ? {} : { toTest: opts.toTest }),
    ...(opts.favorite === undefined ? {} : { favorite: opts.favorite }),
  }) as RecipeVersion

describe('categoryRank', () => {
  test('ranks the courses in business order, not alphabetically', () => {
    expect(categoryRank('starter')).toBe(0)
    expect(categoryRank('main')).toBe(1)
    expect(categoryRank('dessert')).toBe(2)
    expect(categoryRank('soup')).toBe(3)
    expect(categoryRank('sauce')).toBe(4)
    expect(categoryRank('baking')).toBe(5)
    expect(categoryRank('drink')).toBe(6)
  })
  test('a starter outranks a dessert which outranks baking (non-alphabetical)', () => {
    expect(categoryRank('starter')).toBeLessThan(categoryRank('dessert'))
    expect(categoryRank('dessert')).toBeLessThan(categoryRank('baking'))
  })
  test('assigns a distinct rank to every category', () => {
    const ranks = DISH_CATEGORY_VALUES.map(categoryRank)
    expect(new Set(ranks).size).toBe(DISH_CATEGORY_VALUES.length)
  })
})

describe('nextVersionNumber', () => {
  test('increments the highest allocated number', () => {
    expect(nextVersionNumber(v(3))).toBe(v(4))
  })
})

describe('toTestCount', () => {
  test('counts nothing when the recipe owes no cook', () => {
    expect(toTestCount([])).toBe(0)
    expect(toTestCount([version(1, { rating: 3 }), version(2)])).toBe(0)
  })
  test('counts the versions waiting to be cooked, whatever the rest went through', () => {
    expect(toTestCount([version(1, { rating: 3 }), version(2, { toTest: true }), version(3)])).toBe(
      1,
    )
  })
})

describe('bestRating', () => {
  test('returns nothing when no version was ever cooked', () => {
    expect(bestRating([])).toBeUndefined()
    expect(bestRating([version(1), version(2)])).toBeUndefined()
  })
  test('returns the highest-rated version', () => {
    const v2 = version(2, { rating: 5 })
    expect(bestRating([version(1, { rating: 3 }), v2, version(3, { rating: 4 })])).toBe(v2)
  })
  test('breaks a rating tie toward the most recent version', () => {
    const v3 = version(3, { rating: 4 })
    expect(bestRating([version(1, { rating: 4 }), v3, version(2, { rating: 4 })])).toBe(v3)
  })
  test('ignores never-cooked versions', () => {
    const v1 = version(1, { rating: 4 })
    expect(bestRating([v1, version(2), version(3)])).toBe(v1)
  })
})

describe('standing', () => {
  test('a recipe never cooked stands last', () => {
    expect(standing([version(1), version(2, { toTest: true })])).toBe(0)
  })

  test('a cooked recipe stands at its best rating', () => {
    expect(standing([version(1, { rating: 2 }), version(2, { rating: 4 }), version(3)])).toBe(4)
  })

  test('a heart on any version stands above the best possible rating', () => {
    const hearted = standing([version(1, { rating: 2, favorite: true }), version(2, { rating: 3 })])
    expect(hearted).toBeGreaterThan(standing([version(1, { rating: 5 })]))
  })

  test('a heart flattens the rating under it — favourites are not ranked on stars', () => {
    expect(standing([version(1, { rating: 2, favorite: true })])).toBe(
      standing([version(1, { rating: 5, favorite: true })]),
    )
  })
})

describe('withComponents', () => {
  const poolish = 'poolish-recipe' as RecipeId
  const dough = 'dough-recipe' as RecipeId
  const scale = (n: number) => n as ComponentScale
  const recipe = {
    id: 'bread' as RecipeId,
    title: 'Pain' as RecipeTitle,
  } as Recipe

  test('writes the list and the flat ids as one fact', () => {
    const linked = withComponents(recipe, [
      { recipe: poolish, scale: scale(0.2) },
      { recipe: dough, scale: scale(1) },
    ])

    expect(linked.components).toEqual([
      { recipe: poolish, scale: scale(0.2) },
      { recipe: dough, scale: scale(1) },
    ])
    expect(linked.componentIds).toEqual([poolish, dough])
  })

  test('leaves neither field behind once the last link goes', () => {
    const linked = withComponents(recipe, [{ recipe: poolish, scale: scale(0.2) }])
    const unlinked = withComponents(linked, [])

    expect(unlinked).not.toHaveProperty('components')
    expect(unlinked).not.toHaveProperty('componentIds')
  })
})

describe('versionToOpen', () => {
  test('opens the latest version when nothing was ever rated', () => {
    const v3 = version(3)
    expect(versionToOpen([version(1), version(2), v3])).toBe(v3)
  })
  test('opens the best-rated version', () => {
    const v1 = version(1, { rating: 5 })
    expect(versionToOpen([v1, version(2, { rating: 3 })])).toBe(v1)
  })
  test('breaks a rating tie toward the most recent version', () => {
    const v2 = version(2, { rating: 4 })
    expect(versionToOpen([version(1, { rating: 4 }), v2])).toBe(v2)
  })
  test('never opens a version waiting to be cooked, however recent', () => {
    const best = version(1, { rating: 5 })
    expect(versionToOpen([best, version(2, { basedOn: 1 })])).toBe(best)
  })
  test('opens a lower-rated iteration only when it outranks nothing else', () => {
    const best = version(2, { rating: 5 })
    expect(versionToOpen([version(1, { rating: 3 }), best, version(3, { rating: 4 })])).toBe(best)
  })
})

describe('withTags', () => {
  const label = (text: string) => text as TagLabel
  const recipe = { id: 'risotto' as RecipeId, title: 'Risotto' as RecipeTitle } as Recipe

  test('keeps the tags in the order the cook wrote them', () => {
    const tagged = withTags(recipe, [
      { label: label('Thermomix'), icon: 'thermomix' },
      { label: label('Invités') },
    ])

    expect(tagged.tags).toEqual([
      { label: label('Thermomix'), icon: 'thermomix' },
      { label: label('Invités') },
    ])
  })

  test('a tag typed twice is one tag, whatever its case — the first spelling wins', () => {
    const tagged = withTags(recipe, [
      { label: label('Thermomix'), icon: 'thermomix' },
      { label: label('thermomix') },
    ])

    expect(tagged.tags).toEqual([{ label: label('Thermomix'), icon: 'thermomix' }])
  })

  test('leaves no field behind once the last tag goes', () => {
    const tagged = withTags(recipe, [{ label: label('Thermomix') }])

    expect(withTags(tagged, [])).not.toHaveProperty('tags')
  })
})

describe('tagsAtBirth', () => {
  test('a Thermomix recipe is born saying so', () => {
    expect(tagsAtBirth('thermomix')).toEqual([
      { label: 'Thermomix' as TagLabel, icon: 'thermomix' },
    ])
  })

  test('a dish and a coffee are born filed under nothing', () => {
    expect(tagsAtBirth('dish')).toEqual([])
    expect(tagsAtBirth('coffee')).toEqual([])
  })
})

const picture = (name: string) =>
  ({ path: `users/u1/${name}.jpg`, thumbnailPath: `users/u1/${name}-thumb.jpg` }) as Photo

describe('cover', () => {
  const attempt = picture('attempt')
  const own = picture('own')
  const generated = picture('generated')

  test('prefers the photo of the attempt the recipe opens on', () => {
    expect(cover({ attemptPhoto: attempt, photo: own, illustration: generated })).toEqual({
      source: 'attempt',
      photo: attempt,
    })
  })

  test('falls back to the recipe’s own photo, then to the illustration', () => {
    expect(cover({ photo: own, illustration: generated })).toEqual({ source: 'recipe', photo: own })
    expect(cover({ illustration: generated })).toEqual({
      source: 'illustration',
      photo: generated,
    })
  })

  test('is nothing when the recipe has no picture at all — the app shows its placeholder', () => {
    expect(cover({})).toBeUndefined()
  })
})

describe('tally', () => {
  test('carries the photo of the version the recipe opens on, never another one', () => {
    const best = { ...version(1, { rating: 5 }), photo: picture('best') }
    const latest = { ...version(2, { rating: 3 }), photo: picture('latest') }
    expect(tally([best, latest]).attemptPhoto).toEqual(picture('best'))
    expect(tally([version(1, { rating: 5 }), latest])).not.toHaveProperty('attemptPhoto')
  })
})

describe('ownsPhoto', () => {
  test('only a path inside the cook’s own folder is theirs', () => {
    expect(ownsPhoto('u1' as never, picture('a'))).toBe(true)
    expect(ownsPhoto('u2' as never, picture('a'))).toBe(false)
    // A sibling id that merely starts the same is someone else.
    expect(ownsPhoto('u' as never, picture('a'))).toBe(false)
  })
})
