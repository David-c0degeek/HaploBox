# Builds Release and runs Desk's in-process integration suite from its test exe (tests/HaploBoxDesk.Tests).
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

# Lint the scripts: PSScriptAnalyzer's default rules, except Write-Host, which these console
# scripts use to tell the person running them what happens.
$findings = @(Invoke-ScriptAnalyzer -Path $PSScriptRoot -Recurse -ExcludeRule PSAvoidUsingWriteHost)
if ($findings.Count -gt 0) {
    $findings | Format-Table -AutoSize RuleName, ScriptName, Line, Message | Out-String -Width 200 | Write-Host
    throw "PSScriptAnalyzer found $($findings.Count) issue(s) in the Desk scripts."
}

$product = Join-Path $PSScriptRoot 'src\HaploBoxDesk\HaploBoxDesk.csproj'
$tests = Join-Path $PSScriptRoot 'tests\HaploBoxDesk.Tests\HaploBoxDesk.Tests.csproj'
# Lint: formatting and code style (desk/.editorconfig); the analyzers run in the build and fail it on any finding.
foreach ($project in $product, $tests) {
    & dotnet format $project --verify-no-changes
    if ($LASTEXITCODE -ne 0) { throw "dotnet format found changes to make; run dotnet format on $project." }
}
# The test exe builds Desk with it; the suite runs against Desk's own assembly.
& dotnet build $tests -c Release --nologo
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
$binary = Join-Path $PSScriptRoot 'tests\HaploBoxDesk.Tests\bin\Release\net10.0-windows\HaploBoxDesk.Tests.exe'
# The fixtures group skips itself without the fixture; the test build must have it and Desk's defaults.
foreach ($file in 'fixtures\settings.json', 'settings.default.json') {
    if (-not (Test-Path -LiteralPath (Join-Path (Split-Path $binary) $file))) { throw "$file is missing from the test build output." }
}
$arguments = @()
if ($Groups) { $arguments += ($Groups -join ',') }
$process = if ($arguments) { Start-Process -FilePath $binary -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru }
           else { Start-Process -FilePath $binary -WindowStyle Hidden -Wait -PassThru }
Get-Content -LiteralPath (Join-Path (Split-Path $binary) 'self-test-results.txt')
if ($process.ExitCode -ne 0) { throw "Integration tests failed ($($process.ExitCode))." }
