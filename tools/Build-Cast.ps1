param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
function Run-Step([string]$Program,[string[]]$Arguments){
 $output=@(& $Program @Arguments 2>&1)
 $code=$LASTEXITCODE
 $output | Write-Output
 if($code -ne 0 -or ($output -match '^(SCRIPT ERROR|ERROR):')){throw 'Cast authoring failed; no export was started.'}
}
Push-Location $PSScriptRoot
try {
 Run-Step $Godot @('--headless','--path','..','--script','res://tools/prepare_cast_textures.gd')
 Run-Step 'node' @('build_cast.mjs','--prepare-edits')
 Run-Step $Godot @('--headless','--path','..','--script','res://tools/paint_cast_skins.gd')
 Run-Step 'node' @('build_cast.mjs')
} finally { Pop-Location }
