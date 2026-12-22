# Dot-source me: sets every KEY=value of versions.env as an environment variable (KC-04).
#   . (Join-Path (git rev-parse --show-toplevel) "scripts/versions.ps1")
# Values already set in the environment win, so KC_IMAGE-style overrides keep working.
foreach ($line in Get-Content (Join-Path (git rev-parse --show-toplevel) "versions.env")) {
  if ($line -match '^([A-Z][A-Z0-9_]*)=(.*)$' -and -not [Environment]::GetEnvironmentVariable($Matches[1])) {
    [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2])
  }
}
