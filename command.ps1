param(
    [ValidateSet('show','set','request','finish','help')][string]$Command='help',
    [string]$Model, [string]$Effort, [string]$Worker,
    [ValidateSet('keep','done')][string]$Mode='keep',
    [Alias('dry-run')][switch]$DryRun, [switch]$CurrentHost
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\session.ps1"
$locked = $false
try {
    if ($Command -eq 'help') {
        'show | set [-Model ID] [-Effort LEVEL] [-Mode keep|done] [-DryRun] | request -Worker DISPATCH [-Model ID] [-Effort LEVEL] [-Mode keep|done] | finish'
        return
    }
    $sid = Get-TunerSession
    if ($Command -eq 'request') {
        Assert-TunerWorker $Worker
        if ($DryRun -or (!$Model -and !$Effort)) { throw 'invalid arguments' }
        $line = ".\tuner.ps1 set -Mode $Mode"
        foreach ($name in 'Model','Effort') {
            $value = Get-Variable -Name $name -ValueOnly
            if (!$value) { continue }
            if ($value -cnotmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}$') { throw 'invalid arguments' }
            $line += " -$name $value"
        }
        $msg = "Authorized tuning request for dispatch $Worker. Check your own show. Preview $line -DryRun then run $line if authorized. Report saved settings via ask and end turn. When the assigned work ends run .\tuner.ps1 finish before worker_done and end turn for verification."
        & orca orchestration send --from "orca_session_id:$sid" --to "dispatch:$Worker" --type question --subject 'Session tuning request' --body $msg
        if ($LASTEXITCODE) { throw 'request refused' }
        return
    }
    if ($Worker -or ($Command -ne 'set' -and ($Model -or $Effort -or $DryRun -or $PSBoundParameters.ContainsKey('Mode')))) {
        throw 'invalid arguments'
    }
    if ($Command -eq 'show') { Get-TunerOptions | ConvertTo-Json -Compress -Depth 6; return }
    $mutex = [Threading.Mutex]::new($false,"Local\orca-session-tuner-$sid")
    $locked = $mutex.WaitOne(0)
    if (!$locked) { throw 'session busy' }
    $options = Get-TunerOptions
    $state = $null
    $path = $null
    if ($env:ORCA_CHAT_SCRATCH_DIR -and (Test-Path -LiteralPath $env:ORCA_CHAT_SCRATCH_DIR -PathType Container)) {
        $path = Join-Path $env:ORCA_CHAT_SCRATCH_DIR "orca-session-tuner-$sid.json"
        if (Test-Path -LiteralPath $path) {
            if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'invalid state' }
            $state = [IO.File]::ReadAllText($path) | ConvertFrom-Json
            if ($state.session -cne $sid) { throw 'invalid state' }
        }
    }
    $out = [ordered]@{session=$sid; before=$options.before}
    if ($Command -eq 'finish') {
        if (!$state -or $state.phase -notin 'active','notify') { throw 'no active task' }
        $expected = $state.target
        if ($state.mode -eq 'done') { $expected = $state.before }
        if ($state.phase -eq 'active') {
            if (!(Test-TunerPair $options.before $state.target)) { throw 'settings changed' }
            $plan = Get-TunerPlan $options $expected.model $expected.effort
            if (!(Test-TunerPair $plan $expected)) { throw 'unsupported selection' }
            if (!(Test-TunerPair $options.before $plan)) { $null = Set-TunerPair $options.before $plan }
            $state.phase = 'notify'
            [IO.File]::WriteAllText($path,($state | ConvertTo-Json -Depth 5))
        } elseif (!(Test-TunerPair $options.before $expected)) { throw 'settings changed' }
        $text = "Task finished. Mode $($state.mode). Session $sid saved $($expected.model) effort $($expected.effort). Please resume for admission verification."
        & orca orchestration ask --from "orca_session_id:$sid" --question $text
        if ($LASTEXITCODE) { throw 'notice failed' }
        $state.phase = 'closed'
        [IO.File]::WriteAllText($path,($state | ConvertTo-Json -Depth 5))
        return
    }
    $target = Get-TunerPlan $options $Model $Effort
    if ($DryRun) { $out.planned = $target }
    else {
        if ($state -and $state.phase -in 'active','notify') { throw 'task pending' }
        $tracked = $PSBoundParameters.ContainsKey('Mode')
        if ($tracked) {
            if (!$path) { throw 'scratch required' }
            if ($Mode -eq 'done' -and !$options.before.effort -and $target.effort) { throw 'cannot restore null effort' }
            $state = @{session=$sid; before=$options.before; target=$target; mode=$Mode; phase='pending'}
            [IO.File]::WriteAllText($path,($state | ConvertTo-Json -Depth 5))
        }
        $out.after = Set-TunerPair $options.before $target
        if ($tracked) {
            $state.phase = 'active'
            [IO.File]::WriteAllText($path,($state | ConvertTo-Json -Depth 5))
        }
    }
    $out | ConvertTo-Json -Depth 5 -Compress
} catch {
    if ($_.Exception -is [Management.Automation.RuntimeException] -and $_.FullyQualifiedErrorId -eq $_.Exception.Message) {
        [Console]::Error.WriteLine($_.Exception.Message)
    } else { [Console]::Error.WriteLine($_.Exception.GetType().Name) }
    exit 1
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
}
