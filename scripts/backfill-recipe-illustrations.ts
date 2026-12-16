// Give an illustration to every recipe that has no picture at all — the recipes
// written down before photos were stored, which the app would otherwise show with
// its placeholder. A dev tool, run by hand, in three deliberate steps:
//
//   bun scripts/backfill-recipe-illustrations.ts                 # 1. dry run (default)
//   bun scripts/backfill-recipe-illustrations.ts --sample 3      # 2. review a few, locally
//   bun scripts/backfill-recipe-illustrations.ts --apply --max-cost 2   # 3. write
//
//   (no flag)       list the recipes that would get one and what it would cost; calls
//                   nothing, writes nothing
//   --sample N      generate N illustrations into --out (default
//                   .output/illustration-samples) to look at; uploads nothing and writes
//                   nothing to Firestore — the only step besides --apply that is billed
//   --apply         generate, upload and attach. Stops before going over --max-cost
//   --max-cost USD  budget of this run, in dollars (default 1)
//   --limit N       stop after N recipes illustrated
//   --recipe <id>   one recipe only
//   --user <uid>    one cook's notebook only
//   --model <id>    the image model (default below; its price drives the estimate)
//   --bucket <name> the photo bucket (default `<project>-trial-photos`, infra/storage.tf)
//
// What it writes, and nothing else: `Recipe.illustration` — two objects under
// `users/<uid>/recipes/<id>/illustration/` and the field pointing to them. The rules it
// holds (docs/business-rules.md, "Photos"):
//   - never over a photo: a recipe with its own photo, an attempt photo, or an
//     illustration already is skipped, and that is re-checked inside the transaction
//     that writes, so a photo taken meanwhile wins;
//   - never as an attempt: all versions are checked for photos, none is written, no
//     rating, no date moves — the app labels the picture as generated;
//   - resumable: a re-run skips every recipe already illustrated, and a progress file
//     (`.output/illustration-backfill.json`) remembers failures so they are not retried
//     blindly — pass --retry-failed to try them again.
//
// It downscales with macOS `sips` (the server has no image codec), so it runs on the dev
// Mac, with application-default credentials for the production project
// (`gcloud auth application-default login`). The Gemini key comes from the environment or
// Secret Manager, as in scripts/backfill-mise-en-place.ts.
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { join } from 'node:path'
import { getApps, initializeApp } from 'firebase-admin/app'
import { getFirestore } from 'firebase-admin/firestore'
import { getStorage } from 'firebase-admin/storage'
import { GoogleAuth } from 'google-auth-library'
import type { RecipeVersion } from '../server/domain/recipe/version'
import { canIllustrate, coverPrompt, eligibleForCover } from './recipe-cover'
import { coverJpegs } from './recipe-cover-jpegs'

const PROJECT_ID = 'shuhari-polyforms'
// This paid Gemini fallback defaults to Nano Banana Pro. Prefer OpenAI's built-in
// image generator for new covers (docs/collaboration.md). The estimates below are
// per generated image at the default resolution, from the Gemini API price list —
// re-check them before a large run; the estimate is only as good as this table.
const DEFAULT_MODEL = 'gemini-3-pro-image'
const PRICE_PER_IMAGE_USD: Record<string, number> = {
  'gemini-3-pro-image': 0.134,
  'gemini-2.5-flash-image': 0.039,
}
const PAUSE_MS = 2000
const PROGRESS_FILE = '.output/illustration-backfill.json'

// ---- Arguments ---------------------------------------------------------------

const args = process.argv.slice(2)
const flag = (name: string) => {
  const at = args.indexOf(name)
  if (at < 0) return undefined
  const value = args[at + 1]?.trim()
  if (!value || value.startsWith('--')) throw new Error(`Missing value for ${name}`)
  return value
}
const apply = args.includes('--apply')
const sample = flag('--sample') ? Number(flag('--sample')) : undefined
const retryFailed = args.includes('--retry-failed')
const maxCost = Number(flag('--max-cost') ?? 1)
const limit = Number(flag('--limit') ?? Number.POSITIVE_INFINITY)
const onlyRecipe = flag('--recipe')
const onlyUser = flag('--user')
const model = flag('--model') ?? DEFAULT_MODEL
const bucketName = flag('--bucket') ?? `${PROJECT_ID}-trial-photos`
const sampleDir = flag('--out') ?? '.output/illustration-samples'
const price = PRICE_PER_IMAGE_USD[model]

if (apply && sample !== undefined) {
  console.error('--apply and --sample are exclusive: review a sample first, then apply')
  process.exit(1)
}
if (
  !Number.isFinite(maxCost) ||
  maxCost < 0 ||
  (sample !== undefined && (!Number.isSafeInteger(sample) || sample <= 0)) ||
  (flag('--limit') && (!Number.isSafeInteger(limit) || limit <= 0))
)
  throw new Error('Expected a non-negative budget and positive integer counts')
if (!Object.hasOwn(PRICE_PER_IMAGE_USD, model)) {
  console.error(`No price known for ${model}: add it to PRICE_PER_IMAGE_USD first`)
  process.exit(1)
}

// ---- Credentials -------------------------------------------------------------

if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID })
const db = getFirestore()

const geminiApiKey = async (): Promise<string> => {
  const fromEnv =
    process.env.NITRO_GOOGLE_API_KEY ?? process.env.GEMINI_API_KEY ?? process.env.GOOGLE_API_KEY
  if (fromEnv) return fromEnv
  const auth = new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/cloud-platform'] })
  const client = await auth.getClient()
  const response = await client.request<{ payload: { data: string } }>({
    url: `https://secretmanager.googleapis.com/v1/projects/${PROJECT_ID}/secrets/google-api-key/versions/latest:access`,
    headers: { 'x-goog-user-project': PROJECT_ID },
  })
  return Buffer.from(response.data.payload.data, 'base64').toString('utf8')
}

// ---- The recipes to illustrate -------------------------------------------------

type Candidate = { id: string; userId: string; title: string; prompt: string }

const lineage = (id: string) => db.collection('recipe-versions').where('recipeId', '==', id)

const candidates = async (): Promise<Candidate[]> => {
  let query: FirebaseFirestore.Query = db.collection('recipes')
  if (onlyUser) query = query.where('userId', '==', onlyUser)
  const snap = onlyRecipe
    ? { docs: [await db.collection('recipes').doc(onlyRecipe).get()] }
    : await query.get()
  const result: Candidate[] = []
  for (const doc of snap.docs) {
    const data = doc.data()
    if (!data || !eligibleForCover(data, onlyUser)) continue
    const versions = (await lineage(doc.id).get()).docs.map((v) => v.data() as RecipeVersion)
    if (!canIllustrate(data.userId, versions)) continue
    result.push({
      id: doc.id,
      userId: data.userId,
      title: data.title,
      prompt: coverPrompt(data.title, data.method, versions),
    })
  }
  return result.sort((a, b) => a.title.localeCompare(b.title, 'fr'))
}

// ---- Generation and downscaling ----------------------------------------------

const generate = async (apiKey: string, text: string): Promise<Buffer> => {
  const response = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: 'POST',
      // The key travels in a header, never in a URL an error message would quote.
      headers: { 'content-type': 'application/json', 'x-goog-api-key': apiKey },
      body: JSON.stringify({
        contents: [{ parts: [{ text }] }],
        generationConfig: { responseModalities: ['IMAGE'], imageConfig: { aspectRatio: '4:3' } },
      }),
      signal: AbortSignal.timeout(120_000),
    },
  )
  if (!response.ok) throw new Error(`Gemini answered ${response.status}: ${await response.text()}`)
  const body = (await response.json()) as {
    candidates?: { content?: { parts?: { inlineData?: { data: string } }[] } }[]
  }
  const image = body.candidates?.[0]?.content?.parts?.find((part) => part.inlineData)
  if (!image?.inlineData) throw new Error('Gemini returned no image')
  return Buffer.from(image.inlineData.data, 'base64')
}

// ---- Progress ----------------------------------------------------------------

type Progress = { failed: Record<string, string>; spentUsd: number }

const loadProgress = async (): Promise<Progress> => {
  try {
    return JSON.parse(await readFile(PROGRESS_FILE, 'utf8')) as Progress
  } catch {
    return { failed: {}, spentUsd: 0 }
  }
}

const saveProgress = async (progress: Progress) => {
  await mkdir('.output', { recursive: true })
  await writeFile(PROGRESS_FILE, `${JSON.stringify(progress, null, 2)}\n`)
}

// ---- Writing -----------------------------------------------------------------

// Upload, then point the recipe to it — in a transaction that re-reads the recipe and
// gives up when a picture appeared meanwhile. A recipe that refuses leaves no object.
const attach = async (candidate: Candidate, images: { full: Buffer; thumbnail: Buffer }) => {
  const bucket = getStorage().bucket(bucketName)
  const name = crypto.randomUUID()
  const folder = `users/${candidate.userId}/recipes/${candidate.id}/illustration/`
  const illustration = { path: `${folder}${name}.jpg`, thumbnailPath: `${folder}${name}-thumb.jpg` }
  const save = (path: string, bytes: Buffer) =>
    bucket.file(path).save(bytes, {
      resumable: false,
      contentType: 'image/jpeg',
      metadata: { cacheControl: 'private, max-age=86400', metadata: { generated: 'true', model } },
    })
  const discard = () =>
    Promise.all(
      [illustration.path, illustration.thumbnailPath].map((path) =>
        bucket.file(path).delete({ ignoreNotFound: true }),
      ),
    )
  const uploads = await Promise.allSettled([
    save(illustration.path, images.full),
    save(illustration.thumbnailPath, images.thumbnail),
  ])
  const failure = uploads.find((upload) => upload.status === 'rejected')
  if (failure) {
    await discard()
    throw failure.reason
  }
  const ref = db.collection('recipes').doc(candidate.id)
  const written = await db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).data()
    if (!current || !eligibleForCover(current, candidate.userId)) return false
    const versions = await tx.get(lineage(candidate.id).select('userId', 'photo', 'photoPath'))
    if (
      !canIllustrate(
        candidate.userId,
        versions.docs.map((doc) => doc.data()),
      )
    )
      return false
    tx.update(ref, { illustration })
    return true
  })
  if (!written) await discard()
  return written
}

// ---- Run ---------------------------------------------------------------------

const pause = () => new Promise((resolve) => setTimeout(resolve, PAUSE_MS))
const dollars = (amount: number) => `$${amount.toFixed(2)}`

const run = async () => {
  const progress = await loadProgress()
  const all = await candidates()
  const todo = all.filter(({ id }) => retryFailed || !(id in progress.failed))
  const skipped = all.length - todo.length
  console.log(
    `${all.length} recipe(s) without any picture` +
      (skipped ? `, ${skipped} skipped after an earlier failure (--retry-failed)` : ''),
  )
  console.log(
    `model ${model}, ${dollars(price)} per image: ${dollars(todo.length * price)} for all of them` +
      ` (${dollars(progress.spentUsd)} spent by earlier runs)`,
  )

  if (!apply && sample === undefined) {
    for (const { id, title, userId } of todo)
      console.log(`  would illustrate  ${title}  (${id}, ${userId})`)
    console.log(
      '\nDry run: nothing generated, nothing written. Review with --sample N, then --apply.',
    )
    return
  }

  const count = Math.min(sample ?? Number.POSITIVE_INFINITY, limit, todo.length)
  const affordable = Math.floor(maxCost / price)
  const planned = Math.min(count, affordable)
  if (planned < count)
    console.log(`--max-cost ${dollars(maxCost)} allows ${planned} image(s) of the ${count} asked`)
  if (planned === 0) return

  const apiKey = await geminiApiKey()
  if (sample !== undefined) await mkdir(sampleDir, { recursive: true })
  let done = 0
  let failed = 0
  for (const candidate of todo.slice(0, planned)) {
    try {
      const image = await generate(apiKey, candidate.prompt)
      progress.spentUsd += price
      const images = await coverJpegs(image)
      if (sample !== undefined) {
        const out = join(sampleDir, `${candidate.id}.jpg`)
        await writeFile(out, images.full)
        console.log(`  sample  ${candidate.title}  → ${out}`)
      } else if (await attach(candidate, images)) {
        delete progress.failed[candidate.id]
        console.log(`  illustrated  ${candidate.title}`)
      } else {
        console.log(`  skipped      ${candidate.title}  (a picture appeared meanwhile)`)
      }
      done++
    } catch (error) {
      failed++
      progress.failed[candidate.id] = error instanceof Error ? error.message : String(error)
      console.error(`  FAILED  ${candidate.title}: ${progress.failed[candidate.id]}`)
    }
    await saveProgress(progress)
    await pause()
  }
  console.log(
    `\n${done} done, ${failed} failed, ${todo.length - done - failed} left — ${dollars(progress.spentUsd)} spent in total`,
  )
  if (failed > 0) process.exitCode = 1
}

await run()
