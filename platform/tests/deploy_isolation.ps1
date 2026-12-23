<#
    deploy.ps1 with fake `docker` and `terraform` that only write down their arguments (KC-12). Nothing is deployed.
      1. With -ProjectName, every command names keycloak-verify-prod-* and nothing names the real environment.
      2. Without the new parameters, the commands are the ones it has always run.
      3. -ProjectName without -StateDir, or a variable that would bypass the parameters, stops before the first command.
    -Script and -Print: dump the commands of another copy of the script, to compare two versions.
#>
# The fakes must be visible from deploy.ps1, so they are global and hide the real commands on purpose.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSAvoidGlobalVars", "")]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSAvoidGlobalFunctions", "")]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSAvoidOverwritingBuiltInCmdlets", "")]
param([string] $Script = "$PSScriptRoot/../deploy/deploy.ps1", [switch] $Print)
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$deployScript = (Resolve-Path $Script).Path
$global:calls = [System.Collections.Generic.List[string]]::new()
$global:urls = [System.Collections.Generic.List[string]]::new()
function global:docker {
    $global:calls.Add("docker $args"); $global:LASTEXITCODE = 0
    if ("$args" -like "ps -q*") { return "0123" }
    if ("$args" -like "*show stat*") { foreach ($n in 1, 2) { "be_keycloak,keycloak-$n," + ("," * 15) + "UP," } }
}
function global:terraform {
    $global:calls.Add("terraform $args"); $global:LASTEXITCODE = 0
    if ("$args" -eq "state list") { foreach ($n in 1, 2) { "module.keycloak.docker_container.keycloak[`"$n`"]" } }
    # Replicas change (2); the final idempotency plan does not (0).
    if ($args[0] -eq "plan" -and "$args" -match "-target") { $global:LASTEXITCODE = 2 }
}
function global:Start-Sleep { }
function global:Invoke-WebRequest { param($Uri) $global:urls.Add($Uri); [pscustomobject]@{ StatusCode = 200 } }
function global:Invoke-RestMethod { param($Uri) $global:urls.Add($Uri); [pscustomobject]@{ issuer = $Uri -replace "/\.well-known.*" } }

function Invoke-Deploy([hashtable] $parameters) {
    $global:calls.Clear(); $global:urls.Clear()
    $env:TF_VAR_db_password = "fake-db-password"; $env:TF_VAR_keycloak_admin_password = "fake-admin-password"
    & $deployScript @parameters 6>$null | Out-Null
}
function Assert-True([bool] $condition, [string] $message) {
    if (-not $condition) { $global:calls | Out-Host; $global:urls | Out-Host; throw "deploy isolation: $message" }
}

$state = Join-Path ([System.IO.Path]::GetTempPath()) "deploy-isolation-$PID"
try {
    Invoke-Deploy @{ StateDir = $state; Image = "registry/image:tag" }
    if ($Print) { @($global:calls) + @($global:urls) | ForEach-Object { $_.Replace($state.Replace('\', '/'), "STATE") }; return }
    Assert-True ($global:calls -contains "terraform apply -auto-approve -input=false -var-file=environments/prod.tfvars -var=keycloak_image=registry/image:tag") "the default apply changed"
    Assert-True (@($global:calls | Where-Object { $_ -match "^docker exec" -and $_ -notmatch "^docker exec keycloak-prod-lb " }).Count -eq 0) "the default load balancer changed"
    Assert-True (@($global:urls | Where-Object { $_ -notlike "http://127.0.0.1:8081/*" }).Count -eq 0) "the default port changed"

    $extra = "lb_stats_port=18405", "keycloak_log_level=WARN"
    Invoke-Deploy @{ StateDir = $state; ProjectName = "keycloak-verify"; HttpPort = 18081; TerraformVars = $extra }
    $planned = @($global:calls | Where-Object { $_ -match "^terraform (plan|apply)" })
    Assert-True ($planned.Count -eq 6) "expected 6 plans and applies, got $($planned.Count)"
    foreach ($call in $planned) {
        foreach ($var in @("project_name=keycloak-verify", "keycloak_http_port=18081") + $extra) {
            Assert-True ($call.Contains("-var=$var")) "'$call' lacks $var"
        }
    }
    Assert-True ([bool]($global:calls -match "^terraform init .*workspace_dir=$([regex]::Escape($state.Replace('\', '/')))")) "init does not use its own state"
    $containers = @($global:calls | Where-Object { $_ -match "^docker" })
    Assert-True ($containers.Count -gt 0 -and @($containers | Where-Object { $_ -notmatch "keycloak-verify-prod-lb" }).Count -eq 0) "docker points outside keycloak-verify-prod"
    Assert-True (@($global:urls | Where-Object { $_ -notlike "http://127.0.0.1:18081/*" }).Count -eq 0) "a request leaves port 18081"

    foreach ($bad in @(
            @{ ProjectName = "keycloak-verify" },
            @{ ProjectName = "keycloak" },
            @{ ProjectName = "keycloak-verify"; StateDir = $state; TerraformVars = @("project_name=keycloak") },
            @{ ProjectName = "keycloak-verify"; StateDir = $state; TerraformVars = @("keycloak_http_port=8081") },
            @{ TerraformVars = @("-target=x") })) {
        $failed = $false
        try { Invoke-Deploy $bad } catch { $failed = $true }
        Assert-True ($failed -and $global:calls.Count -eq 0) "it had to stop before any command: $($bad | ConvertTo-Json -Compress)"
    }
    Write-Output "deploy isolation: ok, only keycloak-verify-prod-* with -ProjectName; same commands as always without it"
}
finally {
    if (Test-Path $state) { Remove-Item -Recurse -Force $state }
}
