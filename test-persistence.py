"""Integration check for a compiled todo binary against a disposable PostgreSQL DB.

TEST_DATABASE_URL must refer to an empty, disposable test database. The script
creates test rows and leaves them there. Never point it at real user data.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else "./todo").resolve())
url = os.environ["TEST_DATABASE_URL"]
port = os.environ.get("TEST_PORT", "18091")
env = dict(os.environ, DATABASE_URL=url, PORT=port, RENDER="true")

def request(path, payload=None):
    req = urllib.request.Request(
        f"http://127.0.0.1:{port}{path}",
        data=json.dumps(payload).encode() if payload is not None else None,
        headers={"Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as res:
            return res.status, res.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()

def start():
    proc = subprocess.Popen([binary], env=env)
    for _ in range(100):
        if proc.poll() is not None:
            raise RuntimeError("app exited during startup")
        try:
            if request("/")[0] == 200:
                return proc
        except OSError:
            pass
        time.sleep(.2)
    proc.terminate()
    proc.wait(timeout=10)
    raise RuntimeError("app did not become ready")

def stop(proc):
    proc.terminate()
    proc.wait(timeout=10)

proc = start()
try:
    status, body = request("/todos")
    assert status == 200 and json.loads(body) == [], "Use an empty test DB"
    title = "Restart verification 'quotes' 😄; DROP TABLE todos;"
    status, body = request("/todos", {"title": title})
    made = json.loads(body)
    assert status == 201 and made["title"] == title
    assert request("/todos", {"title": "  "})[0] == 400
    assert json.loads(request("/todos")[1]) == [made]
finally:
    stop(proc)

proc = start()
try:
    assert json.loads(request("/todos")[1]) == [made]
    status, body = request("/todos", {"title": "After restart"})
    second = json.loads(body)
    assert status == 201 and second["id"] > made["id"]
    print("PASS: valid and invalid POST, literal title, persisted row and monotonic IDs after restart")
finally:
    stop(proc)

bad_env = dict(env)
bad_env.pop("DATABASE_URL")
assert subprocess.run([binary], env=bad_env, timeout=10, capture_output=True).returncode != 0
print("PASS: missing DATABASE_URL on Render fails closed")
