param([string]$OutputDirectory = '.')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
$files = 'SKILL.md','README_AI.md','tuner.ps1','command.ps1','session.ps1','install.ps1','LICENSE'
$zip = 'orca-session-tuner.zip'
$path = Join-Path (Resolve-Path $OutputDirectory).ProviderPath $zip
$file = [IO.File]::Open($path,[IO.FileMode]::CreateNew)
try {
    $archive = [IO.Compression.ZipArchive]::new($file,[IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $files) {
            $entry = $archive.CreateEntry($name)
            $entry.LastWriteTime = [DateTimeOffset]::Parse('2000-01-01T00:00:00Z')
            $stream = $entry.Open()
            try {
                $data = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $name))
                $stream.Write($data,0,$data.Length)
            } finally { $stream.Dispose() }
        }
    } finally { $archive.Dispose() }
} finally { $file.Dispose() }
$hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$path.sha256","$hash  $zip")
$hash
