"""Orca local chat options. Python 3.11+, Windows."""
import argparse
import hashlib
import json
import os
import re
import sys
import time
import uuid
from pathlib import Path


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def connect():
    env = os.environ
    sid = env.get("ORCA_AGENT_SESSION_ID", "")
    require(env.get("ORCA_STRUCTURED_SESSION") == "1" and str(uuid.UUID(sid)) == sid
            and env.get("ORCA_AGENT_SESSION_SPAWN_TOKEN")
            and not any(env.get(k) for k in ("ORCA_PAIRING_CODE", "ORCA_REMOTE_PAIRING"))
            and env.get("ORCA_ENVIRONMENT", "") in ("", "local"), "local chat required")
    meta = json.loads((Path(env["ORCA_USER_DATA_PATH"]) / "orca-runtime.json").read_bytes())
    pipe = next(t["endpoint"] for t in meta["transports"] if t["kind"] == "named-pipe")
    require(pipe.startswith("\\\\.\\pipe\\"), "local pipe required")

    def call(method, **params):
        rid = str(uuid.uuid4())
        req = dict(id=rid, authToken=meta["authToken"], method="agentSession." + method,
                   orchestrationCompatibilityEvidence={"agentSessionId": sid}, params=params)
        with open(pipe, "r+b", buffering=0) as stream:
            data = json.dumps(req).encode() + b"\n"
            require(stream.write(data) == len(data), "short write")
            buf = bytearray()
            while b"\n" not in buf:
                block = stream.read(65536)
                require(block and len(buf) < 16777216, "invalid reply")
                buf.extend(block)
        reply = json.loads(buf.split(b"\n", 1)[0])
        require(reply["id"] == rid, "reply mismatch")
        for obj in (reply, reply.get("result", {})):
            if obj.get("ok") is False:
                code = obj.get("refusal", obj.get("error", {})).get("code", "refused")
                raise ValueError(code if re.fullmatch("[a-z_]{1,80}", code) else "refused")
        return reply["result"]
    return sid, call


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["show", "set"])
    parser.add_argument("--model")
    parser.add_argument("--effort")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    require((args.command == "set") == bool(args.model or args.effort), "set needs model or effort")
    sid, call = connect()

    def read():
        opts = call("options", sessionId=sid)
        return ({k: opts["current"].get(k) for k in ("model", "effort")},
                {m["id"]: [e["value"] for e in m["efforts"]] for m in opts["models"]})

    before, models = read()
    result = dict(session=sid, before=before)
    if args.command == "show":
        print(json.dumps(dict(result, models=models)))
        return
    target = dict(model=args.model or before["model"], effort=args.effort or before["effort"])
    require(target["model"] in models and (target["effort"] in models[target["model"]]
            or (target["effort"] is None and not models[target["model"]])), "unsupported selection")
    if args.dry_run:
        print(json.dumps(dict(result, planned=target)))
        return
    page = call("history", sessionId=sid, direction="tail", limit=1)["page"]
    require(page["sessionId"] == sid and page["fence"] > 0, "session mismatch")
    for key, value in target.items():
        if before[key] == value:
            continue
        fields = dict(key=key, value=value)
        body = dict(method="agentSession.setOption", sessionId=sid, fields=fields)
        raw = json.dumps(body, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
        operation = f"{time.time_ns() // 1000000}-{uuid.uuid4().hex}"
        envelope = dict(sessionId=sid, clientOperationId=operation,
                        expectedRuntimeFence=page["fence"],
                        payloadFingerprint=hashlib.sha256(raw.encode()).hexdigest())
        call("setOption", envelope=envelope, **fields)
    after, _ = read()
    print(json.dumps(dict(result, after=after)))
    require(after == target, "readback differs")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        why = str(exc) if type(exc) is ValueError else type(exc).__name__
        sys.exit(f"{why}. Stop. Check show for partial changes.")
