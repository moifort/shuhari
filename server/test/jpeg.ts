/**
 * The smallest byte string the photo boundary reads as a JPEG: a start-of-image, an
 * APP0 segment, a baseline frame header declaring `width` × `height`, and an
 * end-of-image. No pixel — the server never decodes one, it only reads the header.
 */
export const fakeJpeg = (width: number, height: number, padding = 0): Buffer =>
  Buffer.concat([
    Buffer.from([0xff, 0xd8]),
    Buffer.from([
      0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0, 0, 1, 0, 1, 0, 0,
    ]),
    Buffer.from([
      0xff,
      0xc0,
      0x00,
      0x11,
      0x08,
      height >> 8,
      height & 0xff,
      width >> 8,
      width & 0xff,
      0x03,
    ]),
    Buffer.alloc(9),
    Buffer.alloc(padding),
    Buffer.from([0xff, 0xd9]),
  ])

export const fakeJpegBase64 = (width: number, height: number, padding = 0) =>
  fakeJpeg(width, height, padding).toString('base64')
