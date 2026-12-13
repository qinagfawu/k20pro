#!/usr/bin/env python3
"""Local progress dashboard for the raphael port.

Serves one page that shows, side by side:

  * the build on the user's Ubuntu box (tail of the log, whether make is
    still running, size/mtime of out/boot.img)
  * the latest GitHub Actions runs of the port repository
  * the last few finished builds, kept in memory for the session

Data is collected in a background thread; the page polls /api/status every
five seconds, so the browser never talks to GitHub itself (its anonymous
rate limit is 60 requests an hour).

Usage:
  set RA_PW=<ssh password>          # required, used by plink
  python tools/dashboard.py         # then open http://127.0.0.1:8099

Environment:
  RA_SSH      user@host           default wqfadmin@192.168.0.106
  RA_PW       ssh password        required
  RA_PLINK    plink.exe path      default C:\\wsl\\plink.exe
  RA_HOSTKEY  ssh host key        default the key of 192.168.0.106
  RA_REPO     owner/repo          default qinagfawu/k20pro
  RA_PORT     listen port         default 8099
  RA_REMOTE   remote build dir    default ~/raphael-build
"""
import http.server
import json
import os
import socketserver
import subprocess
import threading
import time
import urllib.request

SSH_HOST = os.environ.get("RA_SSH", "wqfadmin@192.168.0.106")
SSH_PW = os.environ.get("RA_PW", "")
PLINK = os.environ.get("RA_PLINK", r"C:\wsl\plink.exe")
HOSTKEY = os.environ.get("RA_HOSTKEY",
                         "SHA256:zXCTXlMDWARVoA4uFYHKj9i0OCnYI7wsQZeQDg7OqPQ")
REPO = os.environ.get("RA_REPO", "qinagfawu/k20pro")
PORT = int(os.environ.get("RA_PORT", "8099"))
REMOTE = os.environ.get("RA_REMOTE", "~/raphael-build")

state = {
    "server": {"ok": False, "log": "", "running": None, "boot_img": None,
               "log_name": "build.log", "error": ""},
    "ci": {"ok": False, "runs": [], "error": ""},
    "history": [],
    "updated": 0,
}
lock = threading.Lock()
last_ci = {"at": 0.0, "runs": [], "error": ""}


def ssh(cmd, timeout=45):
    return subprocess.run(
        [PLINK, "-ssh", "-batch", "-hostkey", HOSTKEY, "-pw", SSH_PW,
         SSH_HOST, cmd],
        capture_output=True, text=True, timeout=timeout)


def poll_server():
    # One round trip: newest log tail, whether make survives, boot.img stats.
    cmd = (f"cd {REMOTE} && "
           "L=$(ls -t build*.log 2>/dev/null | head -1); "
           "echo \"LOG=$L\"; "
           "tail -c 1500 \"$L\" 2>/dev/null; "
           "echo '===PROC==='; "
           "pgrep -c make 2>/dev/null || echo 0; "
           "echo '===BOOT==='; "
           "ls -l --time-style=+%s out/boot.img 2>/dev/null | "
           "awk '{print $5, $6}'")
    try:
        out = ssh(cmd).stdout
    except Exception as exc:  # noqa: BLE001 - surfaced in the page
        with lock:
            state["server"] = {"ok": False, "error": str(exc), "log": "",
                               "running": None, "boot_img": None,
                               "log_name": ""}
        return

    parts = out.split("===PROC===")
    head = parts[0]
    log_name = ""
    if head.startswith("LOG="):
        log_name, _, head = head.partition("\n")
        log_name = log_name[4:].strip()
    proc = "0"
    boot = ""
    if len(parts) > 1:
        proc, _, boot = parts[1].partition("===BOOT===")

    boot_img = None
    if boot.strip():
        bits = boot.split()
        if len(bits) >= 2:
            boot_img = {"bytes": int(bits[0]), "mtime": int(bits[1])}

    with lock:
        state["server"] = {
            "ok": True, "log": head.strip(), "log_name": log_name,
            "running": proc.strip().isdigit() and int(proc.strip()) > 0,
            "boot_img": boot_img, "error": "",
        }


def poll_ci(force=False):
    now = time.time()
    if not force and now - last_ci["at"] < 60:
        with lock:
            state["ci"] = {"ok": not last_ci["error"], "runs": last_ci["runs"],
                           "error": last_ci["error"]}
        return
    runs, error = [], ""
    try:
        url = (f"https://api.github.com/repos/{REPO}/actions/runs?per_page=6")
        req = urllib.request.Request(url, headers={"User-Agent": "raphael-dashboard"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = json.load(resp)
        for r in data.get("workflow_runs", []):
            runs.append({
                "number": r["run_number"], "status": r["status"],
                "conclusion": r["conclusion"] or "", "event": r.get("event", ""),
                "sha": (r.get("head_sha") or "")[:7],
                "started": r.get("run_started_at", ""),
                "updated": r.get("updated_at", ""),
                "url": r.get("html_url", ""),
                "msg": (r.get("head_commit") or {}).get("message", "").split("\n")[0],
            })
    except Exception as exc:  # noqa: BLE001
        error = str(exc)
    last_ci.update(at=now, runs=runs, error=error)
    with lock:
        state["ci"] = {"ok": not error, "runs": runs, "error": error}


def poll_once():
    poll_server()
    poll_ci()
    with lock:
        state["updated"] = int(time.time())
        srv = dict(state["server"])
        runs = list(state["ci"]["runs"])
    # Keep a small history of finished server builds.
    log_tail = (srv.get("log") or "").splitlines()[-1:] or [""]
    if srv.get("ok") and not srv.get("running") and log_tail[0]:
        last = log_tail[0][:120]
        hist = state["history"]
        if not hist or hist[-1]["line"] != last:
            hist.append({"at": int(time.time()), "line": last})
            del hist[:-12]


def background():
    while True:
        try:
            poll_once()
        except Exception:  # noqa: BLE001 - keep the loop alive
            pass
        time.sleep(15)


PAGE = """<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<title>raphael 移植进度</title>
<style>
 body{font:14px/1.5 ui-sans-serif,system-ui,"Segoe UI",sans-serif;margin:0;
      background:#0f1117;color:#e6e6e6}
 header{padding:14px 20px;background:#161a23;border-bottom:1px solid #262b36;
        display:flex;gap:16px;align-items:baseline}
 h1{font-size:16px;margin:0;font-weight:600}
 .muted{color:#8b93a1;font-size:12px}
 main{display:grid;grid-template-columns:1fr 1fr;gap:16px;padding:16px}
 @media(max-width:900px){main{grid-template-columns:1fr}}
 section{background:#161a23;border:1px solid #262b36;border-radius:8px;padding:14px}
 h2{font-size:13px;margin:0 0 10px;color:#9aa4b2;font-weight:600;
    letter-spacing:.04em;text-transform:uppercase}
 .row{display:flex;justify-content:space-between;gap:8px;padding:3px 0;
      border-bottom:1px solid #1e232d}
 .row:last-child{border:0}
 pre{background:#0b0e13;border:1px solid #1e232d;border-radius:6px;
     padding:10px;overflow:auto;max-height:300px;font-size:12px;margin:8px 0 0}
 .ok{color:#4ade80}.bad{color:#f87171}.run{color:#fbbf24}
 a{color:#7dd3fc;text-decoration:none}
 .pill{padding:1px 8px;border-radius:999px;font-size:12px;border:1px solid #2a3140}
</style></head><body>
<header><h1>raphael 移植进度</h1>
 <span class="muted" id="upd"></span>
 <span class="muted">每 5 秒刷新</span></header>
<main>
 <section><h2>服务器编译 · 192.168.0.106</h2>
  <div id="srv"></div></section>
 <section><h2>GitHub Actions</h2>
  <div id="ci"></div></section>
</main>
<section style="margin:0 16px 16px"><h2>最近构建记录</h2>
 <div id="hist"></div></section>
<script>
const esc = s => (s||"").replace(/[<>&]/g, c => ({'<':'&lt;','>':'&gt;','&':'&amp;'}[c]));
function pill(t){return `<span class="pill ${t}">${t}</span>`}
async function tick(){
  let d;
  try { d = await (await fetch('/api/status')).json(); }
  catch(e){ document.getElementById('upd').textContent = '连接中断'; return; }
  const s = d.server || {}, c = d.ci || {};
  let h = '';
  if (!s.ok) h = `<div class="bad">SSH 失败：${esc(s.error)}</div>`;
  else {
    h += `<div class="row"><span>状态</span><span>${s.running ? pill('run')+' 编译中' : pill('ok')+' 空闲'}</span></div>`;
    h += `<div class="row"><span>日志</span><span class="muted">${esc(s.log_name||'-')}</span></div>`;
    if (s.boot_img) h += `<div class="row"><span>boot.img</span><span>${(s.boot_img.bytes/1048576).toFixed(1)} MB</span></div>`;
    h += `<pre>${esc(s.log||'(空)')}</pre>`;
  }
  document.getElementById('srv').innerHTML = h;

  let ch = '';
  if (!c.ok) ch = `<div class="bad">${esc(c.error)}</div>`;
  else if (!(c.runs||[]).length) ch = '<div class="muted">没有运行记录</div>';
  else for (const r of c.runs) {
    const st = r.status === 'completed' ? r.conclusion : r.status;
    const cls = st === 'success' ? 'ok' : (st === 'in_progress' || st === 'queued' || st === 'pending') ? 'run' : 'bad';
    ch += `<div class="row"><span><a href="${r.url}" target="_blank">#${r.number}</a> ${esc(r.sha)} · ${esc(r.msg).slice(0,42)}</span><span class="${cls}">${esc(st)}</span></div>`;
  }
  document.getElementById('ci').innerHTML = ch;

  document.getElementById('hist').innerHTML = (d.history||[]).length
    ? d.history.map(x => `<div class="row"><span class="muted">${new Date(x.at*1000).toLocaleTimeString()}</span><span>${esc(x.line)}</span></div>`).join('')
    : '<div class="muted">还没有完成的构建</div>';

  document.getElementById('upd').textContent = d.updated
    ? '上次采集 ' + new Date(d.updated*1000).toLocaleTimeString() : '采集中…';
}
tick(); setInterval(tick, 5000);
</script></body></html>
"""


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):  # noqa: N802 - stdlib naming
        if self.path.startswith("/api/status"):
            with lock:
                body = json.dumps(state, ensure_ascii=False).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        body = PAGE.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):  # quiet
        pass


def main():
    if not SSH_PW:
        raise SystemExit("set RA_PW to the ssh password first")
    threading.Thread(target=background, daemon=True).start()
    with socketserver.ThreadingTCPServer(("127.0.0.1", PORT), Handler) as httpd:
        print(f"dashboard: http://127.0.0.1:{PORT}")
        httpd.serve_forever()


if __name__ == "__main__":
    main()
