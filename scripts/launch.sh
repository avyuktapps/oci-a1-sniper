#!/usr/bin/env bash
# Try once to launch the Always Free A1 instance.
# Exit codes: 0 = instance exists/created (DONE), 10 = no capacity yet (retry later), anything else = real error.
set -uo pipefail

: "${INSTANCE_NAME:?}" "${COMPARTMENT_ID:?}" "${SUBNET_NAME:?}" "${OCPUS:?}" "${MEMORY_GB:?}" "${BOOT_GB:?}"
SHAPE="VM.Standard.A1.Flex"

log() { echo "[$(date -u +%H:%M:%S)] $*"; }

# 1. Already have it? (anything not terminated counts)
existing=$(oci compute instance list -c "$COMPARTMENT_ID" --display-name "$INSTANCE_NAME" --all \
  --query 'data[?"lifecycle-state"!=`TERMINATED` && "lifecycle-state"!=`TERMINATING`].id | [0]' --raw-output 2>/dev/null || true)
if [[ -n "$existing" && "$existing" != "null" ]]; then
  log "Instance '$INSTANCE_NAME' already exists: $existing"
  echo "instance_id=$existing" >> "${GITHUB_OUTPUT:-/dev/null}"
  exit 0
fi

# 2. Resolve availability domain, subnet and latest Ubuntu 24.04 aarch64 image.
AD=$(oci iam availability-domain list -c "$COMPARTMENT_ID" --query 'data[0].name' --raw-output) || exit 1
SUBNET_ID=$(oci network subnet list -c "$COMPARTMENT_ID" --display-name "$SUBNET_NAME" \
  --query 'data[0].id' --raw-output) || exit 1
IMAGE_ID=$(oci compute image list -c "$COMPARTMENT_ID" --operating-system "Canonical Ubuntu" \
  --operating-system-version "24.04" --shape "$SHAPE" --sort-by TIMECREATED --sort-order DESC \
  --query 'data[?!contains("display-name", `Minimal`)] | [0].id' --raw-output) || exit 1

for v in AD SUBNET_ID IMAGE_ID; do
  if [[ -z "${!v}" || "${!v}" == "null" ]]; then log "Could not resolve $v"; exit 1; fi
done
log "AD=$AD"; log "SUBNET=$SUBNET_ID"; log "IMAGE=$IMAGE_ID"

# 3. Try to launch.
# --no-retry: one request per run; the CLI's built-in retries just add to "TooManyRequests".
out=$(oci --no-retry compute instance launch \
  --compartment-id "$COMPARTMENT_ID" \
  --availability-domain "$AD" \
  --display-name "$INSTANCE_NAME" \
  --shape "$SHAPE" \
  --shape-config "{\"ocpus\": $OCPUS, \"memoryInGBs\": $MEMORY_GB}" \
  --image-id "$IMAGE_ID" \
  --boot-volume-size-in-gbs "$BOOT_GB" \
  --subnet-id "$SUBNET_ID" \
  --assign-public-ip true \
  --ssh-authorized-keys-file "$HOME/ssh_key.pub" \
  --query 'data.id' --raw-output 2>&1)
rc=$?

if [[ $rc -eq 0 ]]; then
  log "SUCCESS: launched $out"
  echo "instance_id=$out" >> "${GITHUB_OUTPUT:-/dev/null}"
  exit 0
fi

if grep -qiE 'out of (host )?capacity|TooManyRequests|InternalError|"status": 5[0-9][0-9]' <<<"$out"; then
  log "No capacity yet (or throttled) - will retry next run."
  grep -iE '"(code|message)"' <<<"$out" | head -n 2
  exit 10
fi

log "Launch failed with an unexpected error:"
echo "$out"
exit 1
