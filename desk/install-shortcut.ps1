<#
.SYNOPSIS
Adds HaploBox Desk to Start and the desktop, ready to pin to the taskbar.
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

# Run from the install folder, or from the repository's desk folder: then the usual install
# folder (see README, Quick start) or a local dist build is used.
$installed = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'HaploBox Desk'
$appRoot = @($PSScriptRoot, $installed, (Join-Path $PSScriptRoot 'dist')) |
    Where-Object { Test-Path -LiteralPath (Join-Path $_ 'HaploBoxDesk.exe') -PathType Leaf } | Select-Object -First 1
if (-not $appRoot) {
    throw "HaploBoxDesk.exe was not found. Build it first: .\build.ps1 -Portable -OutputDirectory `"$installed`", then run Install shortcut.cmd again."
}
$exe = Join-Path $appRoot 'HaploBoxDesk.exe'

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
Write-Host 'To pin it: find HaploBox Desk in Start, right-click it, then choose Pin to taskbar.'
Write-Host 'The desktop shortcut also works (look under Show more options if needed).'
