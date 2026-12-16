import { expect, test } from 'bun:test'
import { resetFakeFirestore } from '~/test/fake-firestore'

const { migration0014 } = await import('./0014-photo-onto-the-version')

test('turns a stored photo path into a photo and stamps the cover of the recipe', async () => {
  const fake = resetFakeFirestore()
  fake.seed('recipes', 'r1', { id: 'r1', title: 'Crumble aux pommes' })
  fake.seed('recipe-versions', 'r1_1', { recipeId: 'r1', userId: 'u1', number: 1, rating: 3 })
  fake.seed('recipe-versions', 'r1_2', {
    recipeId: 'r1',
    userId: 'u1',
    number: 2,
    rating: 5,
    photoPath: 'users/u1/recipes/r1/attempts/a.jpg',
  })

  const result = await migration0014.migrate({ db: fake.db })

  const photo = {
    path: 'users/u1/recipes/r1/attempts/a.jpg',
    thumbnailPath: 'users/u1/recipes/r1/attempts/a.jpg',
  }
  expect(result).toEqual({ ok: true, transformed: 2 })
  expect(fake.snapshot('recipe-versions').get('r1_2')).toEqual({
    recipeId: 'r1',
    userId: 'u1',
    number: 2,
    rating: 5,
    photo,
  })
  expect(fake.snapshot('recipes').get('r1')).toEqual({
    id: 'r1',
    title: 'Crumble aux pommes',
    attemptPhoto: photo,
  })
})

test('drops a path outside the cook’s own folder rather than ever signing it', async () => {
  const fake = resetFakeFirestore()
  fake.seed('recipes', 'r2', { id: 'r2' })
  fake.seed('recipe-versions', 'r2_1', {
    recipeId: 'r2',
    userId: 'u1',
    number: 1,
    photoPath: 'users/someone-else/x.jpg',
  })

  await migration0014.migrate({ db: fake.db })

  expect(fake.snapshot('recipe-versions').get('r2_1')).toEqual({
    recipeId: 'r2',
    userId: 'u1',
    number: 1,
  })
  expect(fake.snapshot('recipes').get('r2')).toEqual({ id: 'r2' })
})

test('runs twice without changing anything the second time', async () => {
  const fake = resetFakeFirestore()
  fake.seed('recipes', 'r3', { id: 'r3' })
  fake.seed('recipe-versions', 'r3_1', {
    recipeId: 'r3',
    userId: 'u1',
    number: 1,
    photoPath: 'users/u1/recipes/r3/attempts/b.jpg',
  })

  await migration0014.migrate({ db: fake.db })
  const again = await migration0014.migrate({ db: fake.db })

  expect(again).toEqual({ ok: true, transformed: 0 })
})
