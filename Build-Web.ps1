param([Parameter(Mandatory=$true)][string]$Godot,[switch]$ExportWeb)
$ErrorActionPreference='Stop'
function Run-Godot([string[]]$Arguments) {
    $output = @(& $Godot --headless --path $PSScriptRoot @Arguments 2>&1)
    $code = $LASTEXITCODE
    $output | Write-Output
    if ($code -ne 0 -or ($output -match '^(SCRIPT ERROR|SHADER ERROR|ERROR):')) { throw 'Godot check failed; inspect output above.' }
}
Run-Godot @('--editor','--import')
# Reimport new scene dependencies before retiring old image files: otherwise an
# incremental editor can try to preload obsolete texture UIDs from its scene cache.
$archiveOutput = & python (Join-Path $PSScriptRoot 'tools/archive_cast_textures.py')
if($LASTEXITCODE -ne 0){throw 'Cast texture archiving failed'}
$archived = $archiveOutput | ConvertFrom-Json
if($archived.moved -gt 0){Run-Godot @('--editor','--import')}
foreach ($test in @('test_rules','test_persistence','test_checkpoint_integrity','test_cast','test_environment','test_props','test_lineup','test_collision','test_stealth','test_wetland','test_batching','test_story','test_reactive','test_layout','test_forensics','test_audio','test_polish_controls','test_ui_polish','test_audio_polish','test_lab_set','test_mission_status')) { Run-Godot @('--script',"res://tests/$test.gd") }
python (Join-Path $PSScriptRoot 'tools/verify_assets.py')
if($LASTEXITCODE -ne 0){throw 'Asset verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_prop_assets.py')
if($LASTEXITCODE -ne 0){throw 'Reviewed prop verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_cast_assets.py')
if($LASTEXITCODE -ne 0){throw 'Cast source verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_wetland_assets.py')
if($LASTEXITCODE -ne 0){throw 'Wetland source verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_polish_assets.py')
if($LASTEXITCODE -ne 0){throw 'Polish source verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_interior_assets.py')
if($LASTEXITCODE -ne 0){throw 'Interior source verification failed'}
python (Join-Path $PSScriptRoot 'tools/verify_forensic_assets.py')
if($LASTEXITCODE -ne 0){throw 'Forensic image verification failed'}
python -B (Join-Path $PSScriptRoot 'tools/verify_audio_assets.py')
if($LASTEXITCODE -ne 0){throw 'Ambient audio verification failed'}
python -B (Join-Path $PSScriptRoot 'tools/build_dialogue.py')
if($LASTEXITCODE -ne 0){throw 'Voice library verification failed'}
if($ExportWeb){
    New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'exports/web') | Out-Null
    Run-Godot @('--export-release','Web')
}
