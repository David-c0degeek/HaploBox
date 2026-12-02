<#
.SYNOPSIS
Adds HaploBox Desk to Start and the desktop, ready to pin to the taskbar.
Renames old WoWWindowKit shortcuts to "WoWWindowKit (old)" so the old app stays reachable
until you have switched; delete them when you no longer need them.
.DESCRIPTION
Run again after moving the application. Shortcuts launch the executable directly
and keep the last selected profile. No administrator access is needed.
#>
param(
    [switch]$NoDesktop,
    [switch]$Remove
)
$ErrorActionPreference = 'Stop'

$places = @([Environment]::GetFolderPath('Programs'))
if (-not $NoDesktop) { $places += [Environment]::GetFolderPath('Desktop') }
$name = 'HaploBox Desk.lnk'
$oldName = 'WoWWindowKit.lnk'
$keptName = 'WoWWindowKit (old).lnk'

if ($Remove) {
    foreach ($place in $places) {
        $path = Join-Path $place $name
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path
            Write-Host "Removed $path"
        }
    }
    return
}

$appRoot = $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $appRoot 'HaploBoxDesk.exe'))) {
    $appRoot = Join-Path $PSScriptRoot 'dist'
}
$exe = Join-Path $appRoot 'HaploBoxDesk.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
    throw 'Build the application first with .\build.ps1 -Portable, then run Install shortcut.cmd again.'
}

$shell = New-Object -ComObject WScript.Shell
foreach ($place in $places) {
    $path = Join-Path $place $name
    $shortcut = $shell.CreateShortcut($path)
    $shortcut.TargetPath = $exe
    $shortcut.Arguments = '--controls'
    $shortcut.WorkingDirectory = $appRoot
    $shortcut.IconLocation = "$exe,0"
    $shortcut.Description = 'Open HaploBox Desk controls using the last selected profile.'
    $shortcut.Save()
    Write-Host "Created $path"
}
Write-Host ''
foreach ($place in $places) {
    $old = Join-Path $place $oldName
    $kept = Join-Path $place $keptName
    if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $kept)) {
        Rename-Item -LiteralPath $old -NewName $keptName
        Write-Host "Renamed $old to $keptName"
    }
}
Write-Host ''
Write-Host 'To pin it: find HaploBox Desk in Start, right-click it, then choose Pin to taskbar.'
Write-Host 'If WoWWindowKit is pinned to the taskbar, unpin it: that pin still starts the old app.'
Write-Host 'The desktop shortcut also works (look under Show more options if needed).'
