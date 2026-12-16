import { make } from 'ts-brand'
import { z } from 'zod'
import { PHOTO_LIMITS } from '~/system/photo/limits'
import type { Jpeg as JpegType, PhotoPath as PhotoPathType } from '~/system/photo/types'

export const PhotoPath = (value: unknown) => {
  const v = z
    .string()
    .min(1)
    .regex(/^users\/[^/]+\/.+\.jpg$/)
    .parse(value)
  return make<PhotoPathType>()(v)
}

// The SOFn markers that carry a frame's dimensions. 0xC4 (DHT), 0xC8 (JPG) and 0xCC
// (DAC) share the range but are not frames.
const isFrameMarker = (marker: number) =>
  marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc

// The width and height a JPEG declares in its frame header, or nothing when the bytes
// are not a JPEG. Walks the marker segments from the SOI; reads no pixel.
export const jpegDimensions = (bytes: Buffer): { width: number; height: number } | undefined => {
  if (bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8) return undefined
  let offset = 2
  while (offset + 4 <= bytes.length) {
    if (bytes[offset] !== 0xff) return undefined
    const marker = bytes[offset + 1]
    // Fill bytes and standalone markers carry no length.
    if (marker === 0xff) {
      offset += 1
      continue
    }
    if (marker === 0xd8 || (marker >= 0xd0 && marker <= 0xd7) || marker === 0x01) {
      offset += 2
      continue
    }
    if (marker === 0xd9 || marker === 0xda) return undefined
    const length = bytes.readUInt16BE(offset + 2)
    if (length < 2) return undefined
    if (isFrameMarker(marker)) {
      if (offset + 9 > bytes.length) return undefined
      const height = bytes.readUInt16BE(offset + 5)
      const width = bytes.readUInt16BE(offset + 7)
      return width > 0 && height > 0 ? { width, height } : undefined
    }
    offset += 2 + length
  }
  return undefined
}

export type JpegRefusal = 'not-a-jpeg' | 'too-large'

// A base64 JPEG from the app, checked against the bounds of its kind: a picture or a
// thumbnail. Refuses anything that is not a JPEG, and anything larger than allowed —
// in bytes or on its long side.
export const Jpeg = (base64: string, kind: keyof typeof PHOTO_LIMITS): JpegType | JpegRefusal => {
  const limit = PHOTO_LIMITS[kind]
  // Four base64 characters per three bytes: refuse before decoding a payload that
  // cannot fit, so an oversized upload costs no allocation.
  if (Math.floor((base64.length * 3) / 4) > limit.bytes + 3) return 'too-large'
  const bytes = Buffer.from(base64, 'base64')
  if (bytes.length > limit.bytes) return 'too-large'
  const size = jpegDimensions(bytes)
  if (!size) return 'not-a-jpeg'
  if (Math.max(size.width, size.height) > limit.edge) return 'too-large'
  return { bytes, ...size }
}
