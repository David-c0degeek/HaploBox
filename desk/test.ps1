# Builds Release and runs the in-process integration suite.
# -Groups runs a comma-separated subset (for example 'settings,tracking-marker'); see SelfTest.cs.
param([string[]]$Groups)
$ErrorActionPreference = 'Stop'

# smoke-test.ps1 keeps a PowerShell copy of Desk's single-instance mutex name; both scripts rely
# on it to avoid touching a live session, so a rename must update both.
$programSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'src\HaploBoxDesk\Program.cs') -Raw
$smokeSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'smoke-test.ps1') -Raw
$instanceId = [regex]::Match($programSource, 'InstanceId = "([0-9A-Za-z]+)"').Groups[1].Value
$deskMutex = "Local\HaploBoxDesk.$instanceId"
if (-not $instanceId -or -not $programSource.Contains('InstanceMutexName = @"Local\HaploBoxDesk." + InstanceId') -or -not $smokeSource.Contains("'$deskMutex'")) {
    throw 'smoke-test.ps1 and Program.InstanceMutexName disagree on the single-instance mutex name.'
}
$existing = $null
if ([Threading.Mutex]::TryOpenExisting($deskMutex, [ref]$existing)) {
    $existing.Dispose()
    Write-Host "A live session holds $deskMutex; tests that need the desktop are skipped."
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
