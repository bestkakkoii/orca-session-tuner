$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\session.ps1"
function Assert-Result($Ok,$Name) { if (!$Ok) { throw $Name }; "PASS $Name" }
function Assert-Failure($Action,$Reason) {
    try { & $Action } catch { Assert-Result ($_.Exception.Message -ceq $Reason) $Reason; return }
    throw "Expected $Reason"
}
$sid = 'self'
$script:current = @{model='a'; effort='low'}
$script:fence = 7
$script:writes = 0
function Invoke-TunerRpc($Method,$Fields) {
    if ($Method -eq 'setOption') {
        $e = $Fields.envelope
        if ($e.sessionId -ne $sid -or $e.expectedRuntimeFence -ne $script:fence -or
            $e.payloadFingerprint -notmatch '^[a-f0-9]{64}$') { throw 'envelope' }
        $script:writes++
        $script:current[$Fields.key] = $Fields.value
        return
    }
    if ($Fields.sessionId -ne $sid) { throw 'wrong session' }
    if ($Method -eq 'history') { return @{page=@{sessionId=$sid; fence=$script:fence}} }
    if ($Method -ne 'options') { throw 'unknown method' }
    @{current=$script:current; models=@(foreach ($m in 'a','b') {
        @{id=$m; efforts=@(@{value='low'},@{value='medium'})}
    })}
}
$o = Get-TunerOptions
Assert-Result ($o.models.Count -eq 2 -and $o.models.a.Count -eq 2) 'show'
$preview = Get-TunerPlan $o b $null
Assert-Result ($preview.effort -eq 'low' -and !$script:writes) 'preview'
$pair = Get-TunerPlan $o b medium
$r = Set-TunerPair $o.before $pair
Assert-Result ((Test-TunerPair $r $pair) -and $script:writes -eq 2) 'pair'
$s = Get-TunerPlan (Get-TunerOptions) $null low
$r = Set-TunerPair $r $s
$r = Set-TunerPair $r $s
Assert-Result ($script:writes -eq 3) 'single and no-op'
Assert-Failure { Get-TunerPlan $o unknown low } 'unsupported selection'
Assert-Failure { Get-TunerPlan $o a invalid } 'unsupported selection'
$script:fence = 0
Assert-Failure { Set-TunerPair $r $pair } 'session mismatch'
$old = $env:ORCA_STRUCTURED_SESSION
try {
    $env:ORCA_STRUCTURED_SESSION = ''
    Assert-Failure { Get-TunerSession } 'local chat required'
} finally { $env:ORCA_STRUCTURED_SESSION = $old }
function Get-TunerDispatch($Id) { @{creatorDispatchId='parent'; assigneeHandle='someone-else'; runId='r'} }
Assert-Failure { Assert-TunerWorker 'other' } 'not your active local worker'
