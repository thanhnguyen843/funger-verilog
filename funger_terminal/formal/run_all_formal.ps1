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

foreach ($t in $targets) {
    Write-Host "=== Running sby -f $t ===" -ForegroundColor Cyan
    & sby -f $t
    Write-Host "Exit code: $LASTEXITCODE"
}
