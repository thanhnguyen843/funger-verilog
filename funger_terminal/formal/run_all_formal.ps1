$ErrorActionPreference = "Continue"
$env:PATH = "D:\Tools\oss-cad-suite\bin;D:\Tools\oss-cad-suite\lib;" + $env:PATH

$formalDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $formalDir

$targets = @(
    "battle_fsm.sby",
    "damage_alu.sby",
    "inventory_ram.sby",
    "rng_unit.sby",
    "collision_unit.sby",
    "sanity_meter_unit.sby",
    "tactical_stance_unit.sby",
    "monster_state_model.sby"
)

$failed = @()
foreach ($t in $targets) {
    Write-Host "=== Running sby -f $t ===" -ForegroundColor Cyan
    & sby -f $t
    Write-Host "Exit code: $LASTEXITCODE"
    if ($LASTEXITCODE -ne 0) { $failed += $t }
}

if ($failed.Count -gt 0) {
    Write-Host "FORMAL FAILED: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "ALL $($targets.Count) FORMAL TARGETS PASS" -ForegroundColor Green
exit 0
