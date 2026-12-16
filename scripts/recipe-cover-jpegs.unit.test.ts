import { expect, test } from 'bun:test'
import { PHOTO_LIMITS } from '../server/system/photo/limits'
import { jpegDimensions } from '../server/system/photo/primitives'
import { coverJpegs } from './recipe-cover-jpegs'

test.skipIf(process.platform !== 'darwin')(
  'the macOS backfill preserves small originals and produces a bounded portrait thumbnail',
  async () => {
    const source = Bun.file(
      new URL('../ios/Shuhari/DebugFixtures/Photos/carnet-sample-9501561.jpg', import.meta.url),
    )
    const image = Buffer.from(await source.arrayBuffer())
    const { full, thumbnail } = await coverJpegs(image)
    expect(jpegDimensions(full)).toEqual(jpegDimensions(image))
    expect(jpegDimensions(thumbnail)).toEqual({ width: 320, height: 480 })
    expect(full.length).toBeLessThanOrEqual(PHOTO_LIMITS.full.bytes)
    expect(thumbnail.length).toBeLessThanOrEqual(PHOTO_LIMITS.thumbnail.bytes)
  },
  30_000,
)
