import { describe, expect, test } from 'bun:test'
import type { RecipeVersion } from '../server/domain/recipe/version'
import { canIllustrate, coverPrompt, eligibleForCover } from './recipe-cover'

describe('generated recipe covers', () => {
  test('respects the requested notebook and excludes every source of existing pictures', () => {
    const entry = { userId: 'owner' }
    expect(eligibleForCover(entry, 'someone-else')).toBeFalse()
    expect(eligibleForCover(entry, 'owner')).toBeTrue()
    for (const field of ['photo', 'photoPath', 'attemptPhoto', 'illustration']) {
      const pictured = { ...entry, [field]: 'existing' }
      expect(eligibleForCover(pictured)).toBeFalse()
      expect(canIllustrate('owner', [pictured, entry])).toBeFalse()
    }
    expect(canIllustrate('owner', [])).toBeFalse()
    expect(canIllustrate('owner', [entry, { userId: 'other' }])).toBeFalse()
    expect(canIllustrate('owner', [entry, entry])).toBeTrue()
  })

  test('photographs the best rated version, with no attempt notes or account details', () => {
    const versions = [
      {
        number: 1,
        rating: 5,
        remarks: 'private',
        userId: 'secret-id',
        content: {
          kind: 'thermomix',
          ingredients: [{ name: 'pumpkin' }],
          steps: [{ text: 'Puree until smooth' }],
        },
      },
      {
        number: 2,
        rating: 3,
        content: { kind: 'dish', ingredients: [], steps: ['Roast in cubes'] },
      },
    ] as unknown as RecipeVersion[]
    const text = coverPrompt('Soup', undefined, versions)
    expect(text).toContain('photorealistic')
    expect(text).toContain('pumpkin')
    expect(text).toContain('Puree until smooth')
    expect(text).not.toMatch(/private|secret-id|Roast in cubes/)
  })

  test('uses the latest unrated dish or the brewing method and milk of a coffee', () => {
    const versions = [
      { number: 2, content: { kind: 'dish', ingredients: [], steps: ['Glaze the apples'] } },
      { number: 1, content: { kind: 'dish', ingredients: [], steps: [] } },
    ] as unknown as RecipeVersion[]
    expect(coverPrompt('Tart', undefined, versions)).toContain('Glaze the apples')
    const coffee = {
      number: 1,
      content: { kind: 'coffee', milk: { kind: 'oat' } },
    } as unknown as RecipeVersion
    const text = coverPrompt('Morning', 'flat-white', [coffee])
    expect(text).toContain('flat-white')
    expect(text).toContain('oat')
  })
})
