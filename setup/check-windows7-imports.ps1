[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BinDirectory,
    [Parameter(Mandatory = $true)][string]$Dumpbin
)

$ErrorActionPreference = 'Stop'
$bin = (Resolve-Path -LiteralPath $BinDirectory).Path
if (-not (Test-Path -LiteralPath $Dumpbin -PathType Leaf)) { throw "dumpbin not found: $Dumpbin" }
foreach ($required in @('PlusEngine.exe', 'lime.ndll')) {
    if (-not (Test-Path -LiteralPath (Join-Path $bin $required) -PathType Leaf)) { throw "Missing required binary: $required" }
}

$unsupported = @(
    'GetSystemTimePreciseAsFileTime',
    'SetProcessDpiAwarenessContext',
    'GetDpiForWindow',
    'GetDpiForSystem',
    'GetSystemMetricsForDpi',
    'AdjustWindowRectExForDpi',
    'GetSystemCpuSetInformation'
)
$rootBinaries = @(Get-ChildItem -LiteralPath $bin -File | Where-Object {
    $_.Name -eq 'PlusEngine.exe' -or $_.Extension -in @('.dll', '.ndll')
})
$pluginDir = Join-Path $bin 'plugins'
$plugins = @()
if (Test-Path -LiteralPath $pluginDir -PathType Container) {
    $plugins = @(Get-ChildItem -LiteralPath $pluginDir -Filter '*.dll' -File -Recurse)
}
$failed = $false
foreach ($file in @($rootBinaries + $plugins)) {
    $imports = @(& $Dumpbin /nologo /imports $file.FullName 2>&1)
    if ($LASTEXITCODE -ne 0) { throw "dumpbin failed for $($file.FullName): $($imports -join [Environment]::NewLine)" }
    foreach ($line in $imports) {
        if ($line -notmatch '^\s*[0-9A-Fa-f]+\s+([^\s]+)\s*$') { continue }
        $symbol = $Matches[1]
        if ($symbol -notin $unsupported) { continue }
        $relative = $file.FullName.Substring($bin.Length).TrimStart('\', '/')
        if ($file.DirectoryName -eq $bin) {
            Write-Host "ERROR: $relative imports $symbol, which is unavailable on Windows 7."
            $failed = $true
        } else {
            Write-Warning "Optional plugin $relative imports $symbol, which is unavailable on Windows 7."
        }
    }
}
if ($failed) { throw 'Windows 7 import check failed for a root binary.' }
Write-Host "Checked $($rootBinaries.Count) root binaries and $($plugins.Count) plugins for known post-Windows 7 imports."
Write-Host 'This partial import check does not replace runtime testing on Windows 7 SP1.'
