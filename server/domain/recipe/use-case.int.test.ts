import { beforeEach, describe, expect, mock, spyOn, test } from 'bun:test'
import type { Rating, RecipeTitle, VersionNumber } from '~/domain/recipe/types'
import type { UserId } from '~/domain/shared/types'
import { fakeBucket, fakeFirebase, resetFakeFirestore } from '~/test/fake-firestore'
import { fakeJpeg } from '~/test/jpeg'

mock.module('~/system/firebase', fakeFirebase)

const { RecipeCommand } = await import('~/domain/recipe/command')
const { RecipeUseCase } = await import('~/domain/recipe/use-case')
const { ProposalUseCase } = await import('~/domain/proposal/use-case')

const userId = 'user-1' as UserId
const one = 1 as VersionNumber
const upload = () => ({
  full: { bytes: fakeJpeg(1600, 1200), width: 1600, height: 1200 },
  thumbnail: { bytes: fakeJpeg(480, 360), width: 480, height: 360 },
})

let fake = resetFakeFirestore()
beforeEach(() => {
  fake = resetFakeFirestore()
})

const objects = () => [...fakeBucket().objects.keys()].sort()

const newRecipe = async () => {
  const recipe = await RecipeCommand.create(userId, {
    type: 'dish',
    category: 'main',
    title: 'Lasagnes' as RecipeTitle,
    content: { kind: 'dish', ingredients: [], miseEnPlace: [], steps: [] },
    tips: [],
  })
  if (typeof recipe === 'string') throw new Error(recipe)
  return recipe
}

describe('RecipeUseCase.recordAttempt', () => {
  test('stores the photo and its thumbnail in the cook’s folder, and covers the recipe with it', async () => {
    const recipe = await newRecipe()
    const version = await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    if (typeof version === 'string') throw new Error(version)

    expect(version.photo?.path).toStartWith(`users/user-1/recipes/${recipe.id}/attempts/`)
    expect(version.photo?.thumbnailPath).toEndWith('-thumb.jpg')
    expect(objects()).toEqual(
      [String(version.photo?.path), String(version.photo?.thumbnailPath)].sort(),
    )
    expect(fake.snapshot('recipes').get(recipe.id)?.attemptPhoto).toEqual(version.photo)
  })

  test('a re-cook replaces the old photo in the bucket too', async () => {
    const recipe = await newRecipe()
    const first = await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 3 as Rating },
      upload(),
    )
    const second = await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    if (typeof first === 'string' || typeof second === 'string') throw new Error('not recorded')

    expect(objects()).toEqual(
      [String(second.photo?.path), String(second.photo?.thumbnailPath)].sort(),
    )
    expect(objects()).not.toContain(first.photo?.path)
  })

  test('a failed delete of the previous image leaves the committed replacement readable', async () => {
    const recipe = await newRecipe()
    const input = { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating }
    await RecipeUseCase.recordAttempt(userId, input, upload())
    const deletion = spyOn(fakeBucket().objects, 'delete').mockImplementationOnce(() => {
      throw new Error('Storage unavailable')
    })
    try {
      const replacement = await RecipeUseCase.recordAttempt(userId, input, upload())
      if (typeof replacement === 'string' || !replacement.photo)
        throw new Error('Missing replacement')
      expect(deletion).toHaveBeenCalled()
      expect(fake.snapshot('recipes').get(recipe.id)?.attemptPhoto).toEqual(replacement.photo)
      expect(objects()).toContain(replacement.photo.path)
      expect(objects()).toContain(replacement.photo.thumbnailPath)
    } finally {
      deletion.mockRestore()
    }
  })

  test('a partial upload leaves neither an orphan nor a document reference', async () => {
    const recipe = await newRecipe()
    const save = spyOn(fakeBucket().objects, 'set').mockImplementationOnce(() => {
      throw new Error('Upload failed')
    })
    try {
      const input = { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating }
      await expect(RecipeUseCase.recordAttempt(userId, input, upload())).rejects.toThrow(
        'Upload failed',
      )
      expect(objects()).toEqual([])
      expect(fake.snapshot('recipes').get(recipe.id)).not.toHaveProperty('attemptPhoto')
    } finally {
      save.mockRestore()
    }
  })

  test('drops the upload when the recipe is not the cook’s', async () => {
    const recipe = await newRecipe()
    const result = await RecipeUseCase.recordAttempt(
      'someone-else' as UserId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    expect(result).toBe('not-found')
    expect(objects()).toEqual([])
  })
})

describe('ProposalUseCase.accept', () => {
  test('stores the cook’s photo on the version it was made from', async () => {
    const recipe = await newRecipe()
    const updated = await ProposalUseCase.accept(
      userId,
      recipe.id,
      {
        basedOn: one,
        changeSummary: 'Plus de sauce',
        rationale: 'Trop sec',
        content: { kind: 'dish', ingredients: [], miseEnPlace: [], steps: [] },
        tips: [],
        attempt: { rating: 3 as Rating },
      },
      upload(),
    )
    if (typeof updated === 'string') throw new Error(updated)

    const base = fake.snapshot('recipe-versions').get(`${recipe.id}_1`)
    expect(base?.photo).toBeDefined()
    // The new version owes a try: it carries no photo, and generated nothing.
    expect(fake.snapshot('recipe-versions').get(`${recipe.id}_2`)).not.toHaveProperty('photo')
    expect(objects()).toHaveLength(2)
  })

  test('a change already eaten carries its photo on the version created', async () => {
    const recipe = await newRecipe()
    await ProposalUseCase.accept(
      userId,
      recipe.id,
      {
        basedOn: one,
        changeSummary: 'Moins de sel',
        rationale: '',
        content: { kind: 'dish', ingredients: [], miseEnPlace: [], steps: [] },
        tips: [],
        attempt: { rating: 5 as Rating },
        cooked: true,
      },
      upload(),
    )
    expect(fake.snapshot('recipe-versions').get(`${recipe.id}_2`)?.photo).toBeDefined()
    expect(fake.snapshot('recipe-versions').get(`${recipe.id}_1`)).not.toHaveProperty('photo')
  })
})

describe('deleting', () => {
  test('a recipe takes every photo under its folder with it', async () => {
    const recipe = await newRecipe()
    await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    await RecipeUseCase.updatePhoto(userId, recipe.id, upload())
    expect(objects()).toHaveLength(4)

    await RecipeUseCase.removeCompletely(userId, recipe.id)

    expect(objects()).toEqual([])
  })

  test('deleting the last version also removes the recipe cover', async () => {
    const recipe = await newRecipe()
    await RecipeUseCase.updatePhoto(userId, recipe.id, upload())
    expect(objects()).toHaveLength(2)
    await RecipeUseCase.removeVersion(userId, recipe.id, one)
    expect(objects()).toEqual([])
    expect(fake.snapshot('recipes').has(recipe.id)).toBeFalse()
  })

  test('a version takes its own photo and leaves the others', async () => {
    const recipe = await newRecipe()
    await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    await ProposalUseCase.accept(
      userId,
      recipe.id,
      {
        basedOn: one,
        changeSummary: 'Moins de sel',
        rationale: '',
        content: { kind: 'dish', ingredients: [], miseEnPlace: [], steps: [] },
        tips: [],
        attempt: { rating: 5 as Rating },
        cooked: true,
      },
      upload(),
    )
    const kept = fake.snapshot('recipe-versions').get(`${recipe.id}_2`)?.photo as { path: string }

    await RecipeUseCase.removeVersion(userId, recipe.id, one)

    expect(objects()).toHaveLength(2)
    expect(objects()).toContain(kept.path)
  })

  test('an account takes every photo of the cook, and nobody else’s', async () => {
    const recipe = await newRecipe()
    await RecipeUseCase.updatePhoto(userId, recipe.id, upload())
    fakeBucket().objects.set('users/user-2/recipes/x/photo/y.jpg', fakeJpeg(10, 10))

    await RecipeUseCase.forget(userId)

    expect(objects()).toEqual(['users/user-2/recipes/x/photo/y.jpg'])
  })
})

describe('RecipeUseCase.updatePhoto', () => {
  test('replaces the recipe’s own photo, and takes it off', async () => {
    const recipe = await newRecipe()
    const first = await RecipeUseCase.updatePhoto(userId, recipe.id, upload())
    const second = await RecipeUseCase.updatePhoto(userId, recipe.id, upload())
    if (typeof first === 'string' || typeof second === 'string') throw new Error('not updated')

    expect(objects()).toEqual(
      [String(second.photo?.path), String(second.photo?.thumbnailPath)].sort(),
    )
    // The recipe's photo is not an attempt: nothing was cooked, and nothing redated.
    expect(fake.snapshot('recipe-versions').get(`${recipe.id}_1`)).not.toHaveProperty('rating')
    expect(fake.snapshot('recipes').get(recipe.id)?.updatedAt).toEqual(recipe.updatedAt)

    const removed = await RecipeUseCase.updatePhoto(userId, recipe.id)
    if (typeof removed === 'string') throw new Error(removed)
    expect(removed).not.toHaveProperty('photo')
    expect(objects()).toEqual([])
  })
})

describe('RecipeUseCase.copyVersion', () => {
  test('duplicates the photo into the copy’s own folder', async () => {
    const recipe = await newRecipe()
    const cooked = await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    if (typeof cooked === 'string') throw new Error(cooked)

    const copy = await RecipeUseCase.copyVersion(userId, {
      recipeId: recipe.id,
      number: one,
      title: 'Lasagnes de Nonna' as RecipeTitle,
    })
    if (typeof copy === 'string') throw new Error(copy)

    const copied = fake.snapshot('recipe-versions').get(`${copy.id}_1`)?.photo as {
      path: string
    }
    expect(copied.path).toStartWith(`users/user-1/recipes/${copy.id}/`)
    expect(copy.attemptPhoto).toEqual(copied as never)
    // Deleting the original leaves the copy's picture alone.
    await RecipeUseCase.removeCompletely(userId, recipe.id)
    expect(objects()).toContain(copied.path)
  })
})

describe('RecipeUseCase.sweepPhotos', () => {
  test('deletes the cook’s photos nothing points to any more', async () => {
    const recipe = await newRecipe()
    const cooked = await RecipeUseCase.recordAttempt(
      userId,
      { recipeId: recipe.id, versionNumber: one, rating: 4 as Rating },
      upload(),
    )
    if (typeof cooked === 'string') throw new Error(cooked)
    fakeBucket().objects.set('users/user-1/recipes/gone/attempts/x.jpg', fakeJpeg(10, 10))

    expect(await RecipeUseCase.sweepPhotos(userId)).toBe(1)
    expect(objects()).toEqual(
      [String(cooked.photo?.path), String(cooked.photo?.thumbnailPath)].sort(),
    )
  })
})
