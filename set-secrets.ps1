# Run this yourself. It copies your OCI API credentials into the repo's GitHub Actions secrets.
# Nothing is printed to screen and nothing is written into the repository.
param(
  [Parameter(Mandatory)] [string] $Repo,                 # e.g. avyuktapps/oci-a1-sniper
  [string] $ConfigFile   = "$env:USERPROFILE\Downloads\oci_config.txt",
  [string] $ApiKeyFile   = "",                            # the *.pem private key downloaded from "Add API key"
  [string] $SshPubFile   = "$env:USERPROFILE\Downloads\ssh-key-2026-12-13.key.pub"
)
$ErrorActionPreference = 'Stop'

if (-not $ApiKeyFile) {
  $ApiKeyFile = Get-ChildItem "$env:USERPROFILE\Downloads" -Filter "*.pem" |
    Where-Object { $_.Name -notlike "*public*" } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
foreach ($f in @($ConfigFile, $ApiKeyFile, $SshPubFile)) {
  if (-not $f -or -not (Test-Path $f)) { throw "File not found: $f" }
}

$cfg = @{}
Get-Content $ConfigFile | ForEach-Object {
  if ($_ -match '^\s*([a-z_]+)\s*=\s*(.+?)\s*$') { $cfg[$Matches[1]] = $Matches[2] }
}
foreach ($k in 'user','fingerprint','tenancy','region') {
  if (-not $cfg[$k]) { throw "'$k=' line missing in $ConfigFile" }
}

function Set-Secret($name, $value) {
  $value | gh secret set $name --repo $Repo
  if ($LASTEXITCODE -ne 0) { throw "Failed to set $name" }
  Write-Host "  set $name"
}

Write-Host "Setting secrets on $Repo ..."
Set-Secret OCI_USER_OCID    $cfg['user']
Set-Secret OCI_FINGERPRINT  $cfg['fingerprint']
Set-Secret OCI_TENANCY_OCID $cfg['tenancy']
Set-Secret OCI_REGION       $cfg['region']
Set-Secret OCI_PRIVATE_KEY  (Get-Content $ApiKeyFile -Raw)
Set-Secret SSH_PUBLIC_KEY   (Get-Content $SshPubFile -Raw).Trim()
Write-Host "Done. Used API key file: $ApiKeyFile"
