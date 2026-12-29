param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
$zip = 'orca-session-tuner.zip'
if ($Source -match '^https://github\.com/[\w.-]+/orca-session-tuner/releases/(latest/download|download/v\d+\.\d+\.\d+)/?$') {
    $base = $Source.TrimEnd('/')
    $client = [Net.WebClient]::new()
    try {
        $sum = $client.DownloadString("$base/$zip.sha256")
        $bytes = $client.DownloadData("$base/$zip")
    } finally { $client.Dispose() }
} else {
    $base = (Resolve-Path -LiteralPath $Source).ProviderPath
    $sum = [IO.File]::ReadAllText((Join-Path $base "$zip.sha256"))
    $bytes = [IO.File]::ReadAllBytes((Join-Path $base $zip))
}
$sha = [Security.Cryptography.SHA256]::Create()
try { $digest = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant() }
finally { $sha.Dispose() }
if ($sum.Trim() -cne "$digest  $zip") { throw 'checksum mismatch' }
$files = @('SKILL.md','README_AI.md','tuner.ps1','command.ps1','session.ps1','install.ps1','LICENSE')
$archive = [IO.Compression.ZipArchive]::new([IO.MemoryStream]::new($bytes),[IO.Compression.ZipArchiveMode]::Read)
try {
    if ($archive.Entries.Count -ne $files.Count) { throw 'unexpected archive' }
    foreach ($name in $files) {
        $entry = $archive.GetEntry($name)
        if (!$entry -or $entry.Length -gt 1048576) { throw 'unexpected archive' }
    }
    if (Test-Path -LiteralPath $Destination) { throw 'destination exists' }
    $dir = New-Item -ItemType Directory -Path $Destination
    foreach ($name in $files) {
        $stream = $archive.GetEntry($name).Open()
        try {
            $output = [IO.File]::Open((Join-Path $dir.FullName $name),[IO.FileMode]::CreateNew)
            try { $stream.CopyTo($output) } finally { $output.Dispose() }
        } finally { $stream.Dispose() }
    }
    "SHA256 verified $digest"
    "Installed $($dir.FullName)"
} finally { $archive.Dispose() }
