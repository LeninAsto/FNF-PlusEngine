param(
    [Parameter(Mandatory = $true)][string]$Executable,
    [Parameter(Mandatory = $true)][string]$ResourceEditor,
    [Parameter(Mandatory = $true)][string]$Version
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath $Executable -PathType Leaf)) { throw "Executable not found: $Executable" }
if (!(Test-Path -LiteralPath $ResourceEditor -PathType Leaf)) { throw "rcedit not found: $ResourceEditor" }
if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)(?:[.-].*)?$') {
    throw "Version must begin with three numeric components: $Version"
}
$parts = @($Matches[1], $Matches[2], $Matches[3])
foreach ($part in $parts) {
    if ([long]$part -gt 65535) { throw "Windows version component exceeds 65535: $part" }
}
$numericVersion = ($parts -join '.') + '.0'
$shortCommit = if ($env:GITHUB_SHA) { $env:GITHUB_SHA.Substring(0, [Math]::Min(7, $env:GITHUB_SHA.Length)) } else { 'local' }
$fields = @{
    CompanyName = 'LeninAsto'
    FileDescription = "Friday Night Funkin': Plus Engine"
    InternalName = 'PlusEngine'
    OriginalFilename = 'PlusEngine.exe'
    ProductName = "Friday Night Funkin': Plus Engine"
    LegalCopyright = 'Plus Engine contributors; see LICENSE and project notices'
    Comments = "Build: $Version; commit: $shortCommit"
}
$argsList = @($Executable, '--set-file-version', $numericVersion, '--set-product-version', $numericVersion)
foreach ($name in $fields.Keys) { $argsList += @('--set-version-string', $name, $fields[$name]) }
$argsList += @('--set-version-string', 'ProductVersion', $Version)
& $ResourceEditor @argsList
if ($LASTEXITCODE -ne 0) { throw "rcedit failed with exit code $LASTEXITCODE" }

$info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo((Resolve-Path -LiteralPath $Executable).Path)
foreach ($name in @('CompanyName', 'FileDescription', 'InternalName', 'OriginalFilename', 'ProductName', 'ProductVersion')) {
    $expected = if ($name -eq 'ProductVersion') { $Version } else { $fields[$name] }
    if ($info.$name -ne $expected) { throw "Metadata verification failed for ${name}: expected '$expected', got '$($info.$name)'" }
}
if ($info.FileVersion -ne $numericVersion) { throw "Unexpected file version: $($info.FileVersion)" }
$info | Format-List FileName, CompanyName, FileDescription, FileVersion, ProductName, ProductVersion, OriginalFilename, LegalCopyright, Comments
