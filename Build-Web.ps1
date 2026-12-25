param([Parameter(Mandatory=$true)][string]$Godot,[switch]$ExportWeb,[string]$Python='python')
$ErrorActionPreference='Stop'
$arguments=@('-B',(Join-Path $PSScriptRoot 'tools/verify_project.py'),'release','--godot',$Godot)
if($ExportWeb){$arguments+='--export-web'}
& $Python @arguments
if($LASTEXITCODE -ne 0){throw 'Verification failed; no release was published.'}
