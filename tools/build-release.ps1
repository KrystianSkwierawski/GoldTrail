#requires -Version 5.1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $root 'GoldTrail.toc'
$manifest = Get-Content -LiteralPath $manifestPath
$versionLine = $manifest | Where-Object { $_ -match '^##\s*Version\s*:' } | Select-Object -First 1
if ($versionLine -notmatch '^##\s*Version\s*:\s*(\d+\.\d+\.\d+)\s*$') {
    throw 'GoldTrail.toc must define a numeric major.minor.patch version.'
}
$version = $Matches[1]

$addonFiles = @($manifest | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
if ($addonFiles.Count -eq 0) {
    throw 'GoldTrail.toc does not list any addon files.'
}
$packageFiles = @('GoldTrail.toc', 'Instructions.txt', 'LICENSE') + $addonFiles
foreach ($file in $packageFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) {
        throw "Missing release file: $file"
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dist = Join-Path $root 'dist'
[void][System.IO.Directory]::CreateDirectory($dist)
$zipPath = Join-Path $dist "GoldTrail-$version.zip"
$pendingPath = Join-Path $dist ("{0}.tmp" -f [Guid]::NewGuid())

try {
    $archive = [System.IO.Compression.ZipFile]::Open($pendingPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $packageFiles) {
            $entryName = 'GoldTrail/' + $file.Replace('\', '/')
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, (Join-Path $root $file), $entryName, [System.IO.Compression.CompressionLevel]::Optimal
            )
        }
    } finally {
        $archive.Dispose()
    }
    Move-Item -LiteralPath $pendingPath -Destination $zipPath -Force
} finally {
    if (Test-Path -LiteralPath $pendingPath) {
        Remove-Item -LiteralPath $pendingPath
    }
}

Write-Output $zipPath
