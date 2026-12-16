import { describe, expect, test } from 'bun:test'
import { Jpeg, jpegDimensions, PhotoPath } from '~/system/photo/primitives'
import { fakeJpeg, fakeJpegBase64 } from '~/test/jpeg'

describe('jpegDimensions', () => {
  test('reads the size the frame header declares', () => {
    expect(jpegDimensions(fakeJpeg(1600, 1200))).toEqual({ width: 1600, height: 1200 })
  })

  test('reads nothing from bytes that are not a JPEG', () => {
    expect(jpegDimensions(Buffer.from('<svg/>'))).toBeUndefined()
    expect(jpegDimensions(Buffer.from([0x89, 0x50, 0x4e, 0x47]))).toBeUndefined()
    // A JPEG cut before its frame header.
    expect(jpegDimensions(fakeJpeg(10, 10).subarray(0, 12))).toBeUndefined()
  })
})

describe('Jpeg', () => {
  test('accepts a downscaled picture and a thumbnail', () => {
    expect(Jpeg(fakeJpegBase64(2048, 1536), 'full')).toMatchObject({ width: 2048, height: 1536 })
    expect(Jpeg(fakeJpegBase64(480, 360), 'thumbnail')).toMatchObject({ width: 480 })
  })

  test('refuses a picture larger than allowed on its long side', () => {
    expect(Jpeg(fakeJpegBase64(1200, 4000), 'full')).toBe('too-large')
    expect(Jpeg(fakeJpegBase64(1200, 900), 'thumbnail')).toBe('too-large')
  })

  test('refuses a picture heavier than allowed', () => {
    expect(Jpeg(fakeJpegBase64(400, 300, 500 * 1024), 'thumbnail')).toBe('too-large')
  })

  test('refuses anything that is not a JPEG', () => {
    expect(Jpeg(Buffer.from('hello').toString('base64'), 'full')).toBe('not-a-jpeg')
  })
})

describe('PhotoPath', () => {
  test('only names a JPEG inside a cook’s folder', () => {
    expect(PhotoPath('users/u1/recipes/r1/attempts/a.jpg')).toBe(
      'users/u1/recipes/r1/attempts/a.jpg' as never,
    )
    expect(() => PhotoPath('recipes/r1/a.jpg')).toThrow()
    expect(() => PhotoPath('users/u1/a.png')).toThrow()
  })
})
