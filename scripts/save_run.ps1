# save_run.ps1 - archive one FIR experiment run into results\ and commit it.
#
# Run from anywhere; paths are relative to the repository root. Example:
#   .\scripts\save_run.ps1 -Run fir128_new_idea -Src src_fir128 -Component fir128 -Msg "FIR128 new idea: 134/135, 205 LUT"
#
# -Run        new results subfolder name. Must not exist yet.
# -Src        source folder this run used (src_fir11, src_fir11_axi or src_fir128)
# -Component  Vitis HLS component folder (fir11_baseline, fir11_axi or fir128)
# -Msg        commit message; put the key numbers in it
# -Cosim      also archive the C/RTL co-simulation report and log (only if this run included co-sim)
#
# The script lists what it will archive, then what it staged, and asks before each step.
# It never pushes.

param(
    [Parameter(Mandatory = $true)][string]$Run,
    [Parameter(Mandatory = $true)][ValidateSet("src_fir11", "src_fir11_axi", "src_fir128")][string]$Src,
    [Parameter(Mandatory = $true)][ValidateSet("fir11_baseline", "fir11_axi", "fir128")][string]$Component,
    [Parameter(Mandatory = $true)][string]$Msg,
    [switch]$Cosim
)

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

$workDirs = @{ "fir11_baseline" = "fir"; "fir11_axi" = "fir11_axi"; "fir128" = "fir" }
$srcFor   = @{ "fir11_baseline" = "src_fir11"; "fir11_axi" = "src_fir11_axi"; "fir128" = "src_fir128" }
if ($srcFor[$Component] -ne $Src) { throw "$Component builds $($srcFor[$Component]), not $Src." }

$work = Join-Path $Component $workDirs[$Component]
$dst  = Join-Path "results" $Run
if (Test-Path $dst) { throw "results\$Run already exists. Pick a new run name so nothing is overwritten." }
if (-not (Test-Path $work)) { throw "Component work_dir not found: $work" }

# Reports and logs, saved under fixed names so every run folder looks the same
$files = [ordered]@{
    "logs/hls_run_csim.log"         = "csim.log"
    "logs/hls_compile.log"          = "hls_compile.log"
    "hls/syn/report/csynth.rpt"     = "csynth.rpt"
    "hls/syn/report/fir_csynth.rpt" = "fir_csynth.rpt"
}
# Co-sim reports stay in the work_dir after a co-sim run, so copy them only when this run included co-sim
if ($Cosim) {
    $files["hls/sim/report/fir_cosim.rpt"] = "cosim.rpt"
    $files["logs/hls_run_cosim.log"]       = "cosim.log"
}

# The source must be older than every result, otherwise the result came from different code
$sources = @(Get-ChildItem -Path $Src -File | Where-Object { $_.Extension -in ".cpp", ".h" })
$cfg     = Get-Item (Join-Path $Component "hls_config.cfg")
$newest  = ($sources + $cfg | Sort-Object LastWriteTime | Select-Object -Last 1)
$found   = @()
Write-Host "`nWill archive into results\${Run}:"
foreach ($s in $sources) { Write-Host "  $Src\$($s.Name)" }
Write-Host "  $Component\hls_config.cfg"
foreach ($f in $files.Keys) {
    $p = Join-Path $work $f
    if (-not (Test-Path $p)) { Write-Warning "Not found (will be skipped): $p"; continue }
    if ((Get-Item $p).LastWriteTime -lt $newest.LastWriteTime) {
        throw "$p is older than $($newest.Name), so it was not produced by the current source. Re-run that step first."
    }
    $found += $f
    Write-Host "  $p -> $($files[$f])"
}
if ((Read-Host "`nCopy these files? (y/n)") -ne "y") { Write-Host "Nothing was copied."; return }

New-Item -ItemType Directory $dst | Out-Null
foreach ($s in $sources) { Copy-Item $s.FullName $dst }
Copy-Item $cfg.FullName $dst
foreach ($f in $found) { Copy-Item (Join-Path $work $f) (Join-Path $dst $files[$f]) }

git add -- $dst $Src $cfg.FullName RESULTS.md
if ($LASTEXITCODE -ne 0) { throw "git add failed." }
Write-Host "`nStaged for commit:"
git --no-pager diff --cached --stat
if ((Read-Host "`nCommit with message '$Msg'? (y/n)") -ne "y") {
    Write-Host "Not committed. Files are in results\$Run and still staged; 'git reset' unstages them."
    return
}
git commit -m $Msg
if ($LASTEXITCODE -ne 0) { throw "git commit failed." }
Write-Host "Saved and committed results\$Run (not pushed)."
