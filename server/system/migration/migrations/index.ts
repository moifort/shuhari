import { migration0001 } from '~/system/migration/migrations/0001-rename-version-count'
import { migration0002 } from '~/system/migration/migrations/0002-coffee-parameters'
import { migration0003 } from '~/system/migration/migrations/0003-version-updated-at'
import { migration0004 } from '~/system/migration/migrations/0004-recipe-dated-by-its-best-version'
import { migration0005 } from '~/system/migration/migrations/0005-coffee-roast-vocabulary'
import { migration0006 } from '~/system/migration/migrations/0006-warnings-onto-the-version'
import { migration0007 } from '~/system/migration/migrations/0007-favorite-onto-the-version'
import { migration0008 } from '~/system/migration/migrations/0008-components-onto-the-recipe'
import { migration0009 } from '~/system/migration/migrations/0009-profile-onto-the-gear'
import { migration0010 } from '~/system/migration/migrations/0010-standing-onto-the-recipe'
import { migration0011 } from '~/system/migration/migrations/0011-thermomix-tag-onto-the-recipe'
import { migration0012 } from '~/system/migration/migrations/0012-mise-en-place-onto-the-version'
import { migration0013 } from '~/system/migration/migrations/0013-tally-onto-the-recipe'
import { migration0014 } from '~/system/migration/migrations/0014-photo-onto-the-version'
import type { Migration } from '~/system/migration/types'

// Forward-only migrations, applied in order by the runner. Register new
// migrations here, in ascending version order.
export const migrations: Migration[] = [
  migration0001,
  migration0002,
  migration0003,
  migration0004,
  migration0005,
  migration0006,
  migration0007,
  migration0008,
  migration0009,
  migration0010,
  migration0011,
  migration0012,
  migration0013,
  migration0014,
]
