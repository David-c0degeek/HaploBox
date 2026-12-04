param([switch]$Portable, [string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'src\HaploBoxDesk\HaploBoxDesk.csproj'
$output = if ($OutputDirectory) { [IO.Path]::GetFullPath($OutputDirectory) } else { Join-Path $PSScriptRoot 'dist' }
# One "Start <profile>.cmd" per profile in the shipped defaults. A name is used as a file name and
# on a batch line, so only letters, digits, space, dot, dash and underscore are allowed, and each word
# starts with a letter or digit (a leading dash would read as a command switch). Checked before publishing.
$defaults = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'settings.default.json') -Raw | ConvertFrom-Json
$profileNames = @($defaults.Profiles | ForEach-Object Name)
foreach ($profileName in $profileNames) {
    if ($profileName -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]*( [A-Za-z0-9][A-Za-z0-9._-]*)*$') { throw "Profile name '$profileName' cannot be a launcher file name." }
}
$arguments = @('publish', $project, '-c', 'Release', '-r', 'win-x64', '-o', $output, '--nologo', '-p:PublishSingleFile=true', '-p:IncludeNativeLibrariesForSelfExtract=true')
if ($Portable) {
    $arguments += @('--self-contained', 'true', '-p:EnableCompressionInSingleFile=true')
} else {
    $arguments += @('--self-contained', 'false')
}
& dotnet @arguments
if ($LASTEXITCODE -ne 0) { throw 'Publish failed.' }
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'README.md') -Destination $output
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Install shortcut.cmd'), (Join-Path $PSScriptRoot 'install-shortcut.ps1') -Destination $output
foreach ($profileName in $profileNames) {
    $argument = if ($profileName.Contains(' ')) { "`"$profileName`"" } else { $profileName }
    $lines = @('@echo off', 'cd /d "%~dp0"', "start `"`" `"%~dp0HaploBoxDesk.exe`" --profile $argument")
    [IO.File]::WriteAllLines((Join-Path $output "Start $profileName.cmd"), $lines, [Text.Encoding]::ASCII)
}
[IO.File]::WriteAllLines((Join-Path $output 'Settings.cmd'), @('@echo off', 'cd /d "%~dp0"', 'start "" "%~dp0HaploBoxDesk.exe" --settings'), [Text.Encoding]::ASCII)
[IO.File]::WriteAllLines((Join-Path $output 'Controls.cmd'), @('@echo off', 'cd /d "%~dp0"', 'start "" "%~dp0HaploBoxDesk.exe" --controls'), [Text.Encoding]::ASCII)
Write-Host "Built in $output"
