import { GraphQLError } from 'graphql'
import { ownsPhoto } from '~/domain/recipe/business-rules'
import type { Cover, Photo } from '~/domain/recipe/types'
import { builder } from '~/domain/shared/graphql/builder'
import type { UserId } from '~/domain/shared/types'
import { PhotoStorage } from '~/system/photo'
import { PHOTO_LIMITS } from '~/system/photo/limits'
import { Jpeg } from '~/system/photo/primitives'
import type { PhotoUpload } from '~/system/photo/types'

// A photo as the app reads it: two signed links, never a path, each signed only when
// selected — a list that reads thumbnails signs no full-size picture. A link expires
// within a day, so a client re-reads the field rather than storing it.
export const PhotoType = builder.objectRef<Photo>('Photo').implement({
  description:
    'A private photo, readable through two short-lived signed links: the picture and its ' +
    'thumbnail. Re-read the field rather than keeping a link — each one expires within a day.',
  fields: (t) => ({
    url: t.string({
      description:
        'The picture, at most 2048 px on its long side, e.g. `"https://…/a1.jpg?X-Goog…"`',
      resolve: ({ path }) => PhotoStorage.url(path),
    }),
    thumbnailUrl: t.string({
      description:
        'The same picture downscaled for a list row, e.g. `"https://…/a1-thumb.jpg?X-Goog…"` ' +
        '(the picture itself when the photo was stored without one)',
      resolve: ({ thumbnailPath }) => PhotoStorage.url(thumbnailPath),
    }),
  }),
})

export const CoverSourceEnum = builder.enumType('CoverSource', {
  description:
    'Where the picture a recipe is shown with comes from — so a generated picture is never ' +
    'mistaken for a real one.',
  values: {
    ATTEMPT: {
      value: 'attempt',
      description: 'The photo of the attempt the recipe opens on — a real plate',
    },
    RECIPE: { value: 'recipe', description: 'The photo the cook gave the recipe itself' },
    ILLUSTRATION: {
      value: 'illustration',
      description:
        'An illustration generated for a recipe that has no photo — not a real plate; label it ' +
        'as generated wherever it is shown',
    },
  } as const,
})

export const CoverType = builder.objectRef<Cover>('Cover').implement({
  description:
    'The picture a recipe is shown with, chosen in this order: the photo of the attempt it opens ' +
    'on, then the photo the cook gave the recipe, then a generated illustration. `null` when it ' +
    'has none of them — show a placeholder.',
  fields: (t) => ({
    source: t.field({
      type: CoverSourceEnum,
      description: 'Where the picture comes from, e.g. `ATTEMPT`',
      resolve: ({ source }) => source,
    }),
    url: t.string({
      description: 'The picture, signed like `Photo.url`',
      resolve: ({ photo }) => PhotoStorage.url(photo.path),
    }),
    thumbnailUrl: t.string({
      description: 'Its thumbnail, signed like `Photo.thumbnailUrl`',
      resolve: ({ photo }) => PhotoStorage.url(photo.thumbnailPath),
    }),
  }),
})

// A stored photo as readable by this cook — or nothing for a photo outside their own
// folder, which only a tampered or foreign backup could carry: it is never signed.
export const ownPhoto = (userId: UserId, photo: Photo | undefined) =>
  photo && ownsPhoto(userId, photo) ? photo : null

export const ownCover = (userId: UserId, cover: Cover | undefined) =>
  cover && ownsPhoto(userId, cover.photo) ? cover : null

export const PhotoInput = builder.inputType('PhotoInput', {
  description:
    'A photo to store, downscaled by the app: the picture and its thumbnail, both base64 JPEG.',
  fields: (t) => ({
    image: t.string({
      required: true,
      description: `Base64 JPEG, at most ${PHOTO_LIMITS.full.edge} px on its long side, e.g. \`"/9j/4AAQSkZJRg…"\``,
    }),
    thumbnail: t.string({
      required: true,
      description: `Base64 JPEG, at most ${PHOTO_LIMITS.thumbnail.edge} px on its long side`,
    }),
  }),
})

const badPhoto = (refusal: string) =>
  new GraphQLError(
    refusal === 'too-large'
      ? `A photo exceeds ${PHOTO_LIMITS.full.edge} px or ${PHOTO_LIMITS.full.bytes} bytes (thumbnail ${PHOTO_LIMITS.thumbnail.edge} px, ${PHOTO_LIMITS.thumbnail.bytes} bytes)`
      : 'A photo must be a base64 JPEG',
    { extensions: { code: 'BAD_USER_INPUT' } },
  )

// The upload a mutation received, checked at the boundary. An app that sends no
// thumbnail (one released before photos were stored) gets its picture used for both.
export const photoUpload = (
  image: string | null | undefined,
  thumbnail: string | null | undefined,
): PhotoUpload | undefined => {
  if (!image) return undefined
  const full = Jpeg(image, 'full')
  if (typeof full === 'string') throw badPhoto(full)
  if (!thumbnail) return { full, thumbnail: full }
  const small = Jpeg(thumbnail, 'thumbnail')
  if (typeof small === 'string') throw badPhoto(small)
  return { full, thumbnail: small }
}
