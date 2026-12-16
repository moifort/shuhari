import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { PHOTO_LIMITS } from '../server/system/photo/limits'
import { jpegDimensions } from '../server/system/photo/primitives'

// The backfill writes to the bucket directly. Enforce the same byte limits as the
// upload boundary, and never enlarge a generated picture to fill the app's frame.
export const coverJpegs = async (image: Buffer) => {
  const dir = await mkdtemp(join(tmpdir(), 'recipe-cover-'))
  try {
    const source = join(dir, 'source')
    await writeFile(source, image)
    const sips = (...args: string[]) => {
      const result = Bun.spawnSync(['sips', ...args])
      if (result.exitCode !== 0) throw new Error(`sips failed: ${result.stderr.toString()}`)
      return result.stdout.toString()
    }
    const info = sips('-g', 'pixelWidth', '-g', 'pixelHeight', source)
    const sides = Array.from(info.matchAll(/pixel(?:Width|Height):\s*(\d+)/g), ([, n]) => Number(n))
    if (sides.length !== 2 || sides.some((side) => side < 1)) throw new Error('Invalid cover image')
    const resize = async (kind: keyof typeof PHOTO_LIMITS, edge: number, quality: number) => {
      const out = join(dir, `${kind}.jpg`)
      const target = Math.min(edge, Math.max(...sides))
      for (const level of [quality, 60, 45]) {
        sips(
          '-s',
          'format',
          'jpeg',
          '-s',
          'formatOptions',
          String(level),
          '-Z',
          String(target),
          source,
          '--out',
          out,
        )
        const bytes = await readFile(out)
        const size = jpegDimensions(bytes)
        if (!size || Math.max(size.width, size.height) > target)
          throw new Error('Invalid JPEG size')
        if (bytes.length <= PHOTO_LIMITS[kind].bytes) return bytes
      }
      throw new Error(`JPEG exceeds the ${kind} upload limit`)
    }
    return {
      full: await resize('full', 1600, 80),
      thumbnail: await resize('thumbnail', 480, 70),
    }
  } finally {
    await rm(dir, { recursive: true, force: true })
  }
}
