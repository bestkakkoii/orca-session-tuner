# Internal functions. Keep credentials and history out of command output.
function Get-TunerSession {
    $id = $env:ORCA_AGENT_SESSION_ID
    if ($env:ORCA_STRUCTURED_SESSION -ne '1' -or !$env:ORCA_AGENT_SESSION_SPAWN_TOKEN -or
        !$env:ORCA_USER_DATA_PATH -or $env:ORCA_PAIRING_CODE -or $env:ORCA_REMOTE_PAIRING -or
        ($env:ORCA_ENVIRONMENT -and $env:ORCA_ENVIRONMENT -ne 'local') -or
        $id -cnotmatch '^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$') { throw 'local chat required' }
    $id
}

function Invoke-TunerRpc($Method, $Fields) {
    $meta = [IO.File]::ReadAllText((Join-Path $env:ORCA_USER_DATA_PATH 'orca-runtime.json')) | ConvertFrom-Json
    $pipe = ($meta.transports | Where-Object kind -eq 'named-pipe' | Select-Object -First 1).endpoint
    if (!$pipe -or !$pipe.StartsWith('\\.\pipe\') -or !$meta.authToken) { throw 'local pipe required' }
    $rid = [guid]::NewGuid().ToString()
    $req = @{id=$rid; authToken=$meta.authToken; method="agentSession.$Method"
        orchestrationCompatibilityEvidence=@{agentSessionId=$sid}; params=$Fields}
    $stream = [IO.Pipes.NamedPipeClientStream]::new('.', $pipe.Substring(9), [IO.Pipes.PipeDirection]::InOut)
    try {
        $stream.Connect(10000)
        $bytes = [Text.Encoding]::UTF8.GetBytes(($req | ConvertTo-Json -Depth 12 -Compress) + [char]10)
        $stream.Write($bytes,0,$bytes.Length)
        $buf = [byte[]]::new(65536)
        $data = [IO.MemoryStream]::new()
        do {
            $n = $stream.Read($buf,0,$buf.Length)
            if (!$n -or $data.Length + $n -gt 16777216) { throw 'invalid reply' }
            $end = [Array]::IndexOf($buf,[byte]10,0,$n)
            if ($end -ge 0) { $n = $end }
            $data.Write($buf,0,$n)
        } while ($end -lt 0)
        $reply = [Text.Encoding]::UTF8.GetString($data.ToArray()) | ConvertFrom-Json
    } finally { $stream.Dispose() }
    if ($reply.id -cne $rid) { throw 'reply mismatch' }
    foreach ($obj in @($reply,$reply.result)) {
        if ($false -eq $obj.ok) {
            $code = $obj.refusal.code
            if (!$code) { $code = $obj.error.code }
            if ($code -cnotmatch '^[a-z_]{1,80}$') { $code = 'refused' }
            throw "Orca refused: $code"
        }
    }
    if (!$reply.result) { throw 'invalid reply' }
    $reply.result
}

function Get-TunerOptions {
    $o = Invoke-TunerRpc options @{sessionId=$sid}
    if (!$o.current.model -or !$o.models) { throw 'invalid reply' }
    $models = [ordered]@{}
    foreach ($m in $o.models) { $models[$m.id] = @($m.efforts | ForEach-Object { $_.value }) }
    [ordered]@{session=$sid; before=[ordered]@{model=$o.current.model; effort=$o.current.effort}; models=$models}
}

function Test-TunerPair($a,$b) {
    $a.model -ceq $b.model -and $a.effort -ceq $b.effort
}

function Get-TunerPlan($Options,$Model,$Effort) {
    if (!$Model -and !$Effort) { throw 'set needs model or effort' }
    if (!$Model) { $Model = $Options.before.model }
    if (!$Effort) { $Effort = $Options.before.effort }
    $levels = $Options.models[$Model]
    if ($Options.models.psbase.Keys -cnotcontains $Model -or
        ($levels -cnotcontains $Effort -and !($null -eq $Effort -and $levels.Count -eq 0))) {
        throw 'unsupported selection'
    }
    [ordered]@{model=$Model; effort=$Effort}
}

function Set-TunerPair($Before,$Target) {
    $page = (Invoke-TunerRpc history @{sessionId=$sid; direction='tail'; limit=1}).page
    if ($page.sessionId -cne $sid -or !($page.fence -gt 0)) { throw 'session mismatch' }
    foreach ($key in 'model','effort') {
        if ($Before.$key -ceq $Target.$key) { continue }
        $fields = [ordered]@{key=$key; value=$Target.$key}
        $body = [ordered]@{fields=$fields; method='agentSession.setOption'; sessionId=$sid}
        $raw = $body | ConvertTo-Json -Depth 5 -Compress
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($raw)) } finally { $sha.Dispose() }
        $op = "$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())-$([guid]::NewGuid().ToString('N'))"
        $fields.envelope = @{sessionId=$sid; clientOperationId=$op; expectedRuntimeFence=$page.fence
            payloadFingerprint=[BitConverter]::ToString($hash).Replace('-','').ToLowerInvariant()}
        $null = Invoke-TunerRpc setOption $fields
    }
    $after = (Get-TunerOptions).before
    if (!(Test-TunerPair $after $Target)) { throw 'readback differs' }
    $after
}

function Get-TunerDispatch($Id) {
    if ($Id -cnotmatch '^ctx_[0-9a-f]{12}$') { throw 'not your active local worker' }
    $raw = & orca orchestration worker-show --dispatch $Id --json --full 2>$null
    if ($LASTEXITCODE) { throw 'not your active local worker' }
    $d = ($raw | ConvertFrom-Json).result.dispatch
    if ($d.id -cne $Id -or $d.hostScope.kind -ne 'local' -or $d.status -ne 'dispatched' -or
        $d.capabilityRevokedAt -or !$d.assigneeHandle) { throw 'not your active local worker' }
    $d
}

function Assert-TunerWorker($Id) {
    $d = Get-TunerDispatch $Id
    if ($d.creatorDispatchId) {
        $parent = Get-TunerDispatch $d.creatorDispatchId
        $owner = $parent.assigneeHandle
        if ($parent.runId -ne $d.runId) { throw 'not your active local worker' }
    } else {
        $raw = & orca orchestration run-show --id $d.runId --json --full 2>$null
        if ($LASTEXITCODE) { throw 'not your active local worker' }
        $owner = ($raw | ConvertFrom-Json).result.run.coordinator_handle
    }
    if (!$owner -or $owner -cnotin @($env:ORCA_TERMINAL_HANDLE,"orca_session_id:$sid")) {
        throw 'not your active local worker'
    }
}
