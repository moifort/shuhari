# Bucket holding the cooks' photos — attempt photos, the photo a cook gives a recipe,
# and the illustrations generated for recipes that have none. Objects are keyed
# users/{userId}/recipes/{recipeId}/{attempts|photo|illustration}/{uuid}[-thumb].jpg,
# so a recipe or a whole account is deleted with one prefix.
# No public / client access: uniform bucket-level access is on and public access
# is enforced-off, so the only way in is through the backend. The Nitro function
# reads/writes objects and mints V4 signed URLs with the runtime SA credentials.
# (The resource keeps its historical "trial_photos" name: renaming it would destroy
# and recreate the bucket, photos included.)
resource "google_storage_bucket" "trial_photos" {
  project                     = google_project.this.project_id
  name                        = "${google_project.this.project_id}-trial-photos"
  location                    = var.region
  force_destroy               = false
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Versioning keeps a deleted photo recoverable for a while — the same seven days
  # Firestore's point-in-time recovery covers (docs/data-recovery.md) — and the
  # lifecycle rule below makes sure "deleted" ends there: a cook who deletes a photo,
  # a recipe or their account leaves nothing behind after a week.
  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 7
      with_state                 = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.apis]
}

# The runtime SA needs objectAdmin (read, write, delete) so the function can store
# photos and delete them with the recipe or the account.
resource "google_storage_bucket_iam_member" "trial_photos_runtime" {
  bucket = google_storage_bucket.trial_photos.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.function.email}"
}

# Minting a V4 signed URL without a key file means asking IAM to sign the blob
# (iamcredentials signBlob) as the runtime SA itself: the SA must be allowed to
# create tokens for its own identity, and for nothing else.
resource "google_service_account_iam_member" "function_signs_photo_urls" {
  service_account_id = google_service_account.function.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${google_service_account.function.email}"
}
