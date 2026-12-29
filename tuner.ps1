# Use the newer engine when available. -CurrentHost also permits testing the fallback.
if ($PSVersionTable.PSVersion.Major -lt 7 -and $args -notcontains '-CurrentHost') {
    $seven = Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($seven) { & $seven.Source -NoProfile -File $PSCommandPath @args; exit $LASTEXITCODE }
}
& "$PSScriptRoot\command.ps1" @args
if (!$?) { exit 1 }; exit 0
