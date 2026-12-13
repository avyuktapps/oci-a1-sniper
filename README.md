# oci-a1-sniper

GitHub Actions workflow that tries every 5 minutes to create an Oracle Cloud
**Always Free** Ampere A1 VM (`VM.Standard.A1.Flex`, 2 OCPU / 12 GB, Ubuntu 24.04,
200 GB boot volume) in the existing public subnet `public subnet-nebula-vcn`.

- "Out of capacity" → the run ends green and quietly; the next run retries.
- VM created (or already exists) → opens an issue (you get an email) and **disables
  the workflow itself**, so retries stop automatically.
- Any other error (bad key, wrong OCID…) → the run fails red so you notice.

Settings (name, sizes, subnet) are in the `env:` block of
`.github/workflows/oci-a1.yml`.

## Secrets (Settings → Secrets and variables → Actions)

| Secret | Value |
|---|---|
| `OCI_USER_OCID` | `user=` from the API key config preview |
| `OCI_TENANCY_OCID` | `tenancy=` |
| `OCI_FINGERPRINT` | `fingerprint=` |
| `OCI_REGION` | `region=` (e.g. `ap-mumbai-1`) |
| `OCI_PRIVATE_KEY` | full contents of the API private key `.pem` |
| `SSH_PUBLIC_KEY` | contents of the SSH `.pub` key for logging into the VM |

`set-secrets.ps1` fills them from local files with the GitHub CLI.

Note: GitHub pauses scheduled workflows in a repo with no activity for 60 days;
re-enable it in the Actions tab if that happens.
