#!/usr/bin/env python3
"""Thin file-bridge client for testing the Mine-imator MCP bridge.

Usage: bridge_client.py <bridge_dir> '<json command without id>' [timeout_s]
Writes command_<id>.json (tmp + rename), waits for result_<id>.json,
prints it, deletes the result. Exit 0 if ok:true, 1 if ok:false, 2 timeout.
"""
import json
import os
import sys
import time
import uuid


def send(bridge_dir, command, timeout=30.0):
    cid = "t" + uuid.uuid4().hex[:12]
    command = dict(command)
    command["id"] = cid
    os.makedirs(bridge_dir, exist_ok=True)
    tmp = os.path.join(bridge_dir, f"command_{cid}.json.tmp")
    dst = os.path.join(bridge_dir, f"command_{cid}.json")
    with open(tmp, "w") as f:
        json.dump(command, f)
    os.rename(tmp, dst)
    result_path = os.path.join(bridge_dir, f"result_{cid}.json")
    deadline = time.time() + timeout
    while time.time() < deadline:
        if os.path.exists(result_path):
            # result may still be flushing; retry parse briefly
            for _ in range(20):
                try:
                    with open(result_path) as f:
                        result = json.load(f)
                    break
                except (json.JSONDecodeError, OSError):
                    time.sleep(0.1)
            else:
                raise RuntimeError(f"unparseable result file {result_path}")
            os.unlink(result_path)
            return result
        time.sleep(0.2)
    raise TimeoutError(f"no result for {command.get('type')} within {timeout}s")


if __name__ == "__main__":
    bridge_dir = sys.argv[1]
    command = json.loads(sys.argv[2])
    timeout = float(sys.argv[3]) if len(sys.argv) > 3 else 30.0
    try:
        result = send(bridge_dir, command, timeout)
    except TimeoutError as e:
        print(json.dumps({"ok": False, "message": str(e), "timeout": True}))
        sys.exit(2)
    print(json.dumps(result, indent=1))
    sys.exit(0 if result.get("ok") else 1)
