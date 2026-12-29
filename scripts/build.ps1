# Windows entry point for the shared Python ZIP builder.
param([string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$builderArgs = @((Join-Path $PSScriptRoot 'build.py'))
if ($OutputDirectory) { $builderArgs += @('--output-dir', $OutputDirectory) }
& python @builderArgs
exit $LASTEXITCODE
