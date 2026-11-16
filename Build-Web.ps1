param([Parameter(Mandatory=$true)][string]$Godot,[switch]$ExportWeb)
$ErrorActionPreference='Stop'
function Run-Godot([string[]]$Arguments) {
    $output = @(& $Godot --headless --path $PSScriptRoot @Arguments 2>&1)
    $code = $LASTEXITCODE
    $output | Write-Output
    if ($code -ne 0 -or ($output -match '^(SCRIPT ERROR|ERROR):')) { throw 'Godot check failed; inspect output above.' }
}
Run-Godot @('--editor','--import')
foreach ($test in @('test_rules','test_persistence','test_cast','test_environment')) { Run-Godot @('--script',"res://tests/$test.gd") }
python (Join-Path $PSScriptRoot 'tools/verify_assets.py')
if($LASTEXITCODE -ne 0){throw 'Asset verification failed'}
if($ExportWeb){
    New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'exports/web') | Out-Null
    Run-Godot @('--export-release','Web')
}
