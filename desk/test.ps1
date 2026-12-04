# Builds Release and runs the in-process integration suite.
# -Groups runs a comma-separated subset (for example 'settings,tracking-marker'); see SelfTest.cs.
param([string[]]$Groups)
$ErrorActionPreference = 'Stop'

# smoke-test.ps1 keeps PowerShell copies of the single-instance mutex names (Desk's own and the
# old WoWWindowKit name Desk holds as a lease); both scripts rely on them to avoid touching a live
# session, so a rename must update both.
$programSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'src\HaploBoxDesk\Program.cs') -Raw
$legacySource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'src\HaploBoxDesk\LegacyApp.cs') -Raw
$smokeSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'smoke-test.ps1') -Raw
$instanceId = [regex]::Match($programSource, 'InstanceId = "([0-9A-Za-z]+)"').Groups[1].Value
$deskMutex = "Local\HaploBoxDesk.$instanceId"
$legacyMutex = [regex]::Match($legacySource, 'MutexName = @"([^"]+)"').Groups[1].Value
if (-not $instanceId -or -not $programSource.Contains('InstanceMutexName = @"Local\HaploBoxDesk." + InstanceId') -or -not $legacyMutex -or -not $smokeSource.Contains("'$deskMutex'") -or -not $smokeSource.Contains("'$legacyMutex'")) {
    throw 'smoke-test.ps1, Program.InstanceMutexName and LegacyApp.MutexName disagree on the single-instance mutex names.'
}
foreach ($name in @($deskMutex, $legacyMutex)) {
    $existing = $null
    if ([Threading.Mutex]::TryOpenExisting($name, [ref]$existing)) {
        $existing.Dispose()
        Write-Host "A live session holds $name; tests that need the desktop are skipped."
    }
}

$project = Join-Path $PSScriptRoot 'src\HaploBoxDesk\HaploBoxDesk.csproj'
# Lint: formatting and code style (desk/.editorconfig); the analyzers run in the build and fail it on any finding.
& dotnet format $project --verify-no-changes
if ($LASTEXITCODE -ne 0) { throw 'dotnet format found changes to make; run dotnet format on the project.' }
& dotnet build $project -c Release --nologo
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
$binary = Join-Path $PSScriptRoot 'src\HaploBoxDesk\bin\Release\net10.0-windows\HaploBoxDesk.exe'
# The fixtures group skips itself without the fixture (a published exe); a build must have it.
if (-not (Test-Path -LiteralPath (Join-Path (Split-Path $binary) 'fixtures\settings.json'))) { throw 'The settings fixture is missing from the build output.' }
$arguments = @('--self-test')
if ($Groups) { $arguments += ($Groups -join ',') }
$process = Start-Process -FilePath $binary -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
Get-Content -LiteralPath (Join-Path (Split-Path $binary) 'self-test-results.txt')
if ($process.ExitCode -ne 0) { throw "Integration tests failed ($($process.ExitCode))." }
