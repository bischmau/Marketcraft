[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $Destination = 'D:\Games\WOW\World of Warcraft\_forever_\Interface\AddOns\Marketcraft'
)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot 'Marketcraft')).ProviderPath
$target = (Resolve-Path -LiteralPath $Destination).ProviderPath

if ($source -eq $target) {
    throw 'The source and destination must be different folders.'
}

$sourceToc = Join-Path $source 'Marketcraft.toc'
$targetToc = Join-Path $target 'Marketcraft.toc'
if (!(Test-Path -LiteralPath $targetToc -PathType Leaf)) {
    throw "No existing Marketcraft installation found at: $target"
}

$versionPattern = '^## Version:\s*(\S+)'
$sourceVersion = (Select-String -LiteralPath $sourceToc -Pattern $versionPattern).Matches[0].Groups[1].Value
$targetVersion = (Select-String -LiteralPath $targetToc -Pattern $versionPattern).Matches[0].Groups[1].Value

$sourceFiles = @{}
$changes = foreach ($file in (Get-ChildItem -LiteralPath $source -Recurse -File)) {
    $relativePath = $file.FullName.Substring($source.Length + 1)
    $sourceFiles[$relativePath] = $true
    $targetFile = Join-Path $target $relativePath
    $sourceHash = (Get-FileHash -LiteralPath $file.FullName).Hash
    if (!(Test-Path -LiteralPath $targetFile -PathType Leaf) -or
        (Get-FileHash -LiteralPath $targetFile).Hash -ne $sourceHash) {
        [pscustomobject]@{
            RelativePath = $relativePath
            Source = $file.FullName
            Target = $targetFile
            Hash = $sourceHash
        }
    }
}

Write-Host "Marketcraft: $targetVersion -> $sourceVersion"
foreach ($file in (Get-ChildItem -LiteralPath $target -Recurse -File)) {
    $relativePath = $file.FullName.Substring($target.Length + 1)
    if (!$sourceFiles.ContainsKey($relativePath)) {
        Write-Host "Local file retained: $relativePath"
    }
}
if (!$changes) {
    Write-Host 'The installation already matches the checkout.'
    return
}

# Publish the new version after the other files have been verified.
$changes = @($changes | Sort-Object { $_.RelativePath -eq 'Marketcraft.toc' })
Write-Host "Files to update ($($changes.Count)):"
$changes.RelativePath | ForEach-Object { Write-Host "  $_" }
if ($PSCmdlet.ShouldProcess($target, "Install Marketcraft $sourceVersion")) {
    foreach ($change in $changes) {
        $parent = Split-Path -Parent $change.Target
        [void] [IO.Directory]::CreateDirectory($parent)
        Copy-Item -LiteralPath $change.Source -Destination $change.Target -Force
        if ((Get-FileHash -LiteralPath $change.Target).Hash -ne $change.Hash) {
            throw "Hash mismatch: $($change.RelativePath)"
        }
    }
    Write-Host "Marketcraft $sourceVersion installed and verified. Use /reload if WoW is running."
}
