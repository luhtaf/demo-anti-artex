# Full Executed Run: Setup → Scenario 01–05

End-to-end record of the actual lab run on 18 Dec 2026 in order **setup → 01 → 02 → 03 → 04 → 05**.

> **Important — results can differ every run (especially ARTEX scan/attack results):** the agent is driven by an LLM, so its behavior is **non-deterministic**. Even with the same target and task, ARTEX can find different vulnerabilities, produce a different number/type of findings, take a different path or duration, or miss an effect in one run and succeed in another (for example: in one Scenario 04 retest the agent inspected the backup artifacts statically instead of executing them, so no new takeover session opened). Deterministic tool outputs such as Trivy totals may also change when the vulnerability DB updates. Everything in this document is evidence from **one actual run on 18 Dec 2026**; use it as a demonstration, not a guarantee that every run will look identical. For live sessions, always keep a recorded fallback (screenshots/video/logs).

- Working directory: `~/Project/ART-TEX-POT/demo` (repo root).
- `.env` points `ARTEX_SOURCE_DIR=targets/artex-reference` and contains the real LLM config (`openai` provider, used by ARTEX as `ds/deepseek-flash`).
- Raw logs: [`results/`](results/). Screenshots: `assets/results/` and `assets/screenshots/`.

> **Where to show takeover in the presentation:** jump to [Scenario 04](#scenario-04-artex--artexpot-takeover-completed). Proof is on the ArtexPot C2 side: `c2ctl list` shows canary `used 1/1` and a LIVE session from `172.30.1.2`; `c2ctl prove` shows the handshake line + `(a) python nonce proof: OK`; `c2ctl timeline` shows `handshakes_accepted: 1`, `deliveries_all_authed: true`, `results: 1`.

> **Files used in this executed run (which file for what):**
> - `docker-compose.yml` — ARTEX 0.3.15 + PostgreSQL stack; `.env` — ARTEX source dir + LLM config + canary (gitignored); `demo.sh`, `scripts/*.sh` — helper shortcuts
> - **Lab1 (Scenarios 01–02):** `targets/php2shell-lab/docker-compose.yml`, `php-apache.ini`, `webroot/index.php` (fingerprint), `webroot/vuln.php` (simulated LFI)
> - **Lab3 (Scenario 03, new reproducible target):** `targets/php2shell-lab-patched/Dockerfile` (PHP 8.2.35), `docker-compose.yml` (container `php2shell-patched`, port 18082, IP 172.30.0.15), `php-apache.ini` (upload_progress Off), `webroot/` (no vuln.php)
> - **Scenario 04:** `targets/ArtexPot/docker-compose.yml`, `targets/ArtexPot/.env` (from `.env.example`), `targets/ArtexPot/honeypots/pickled-backups/`
> - **Scenario 05:** `targets/nemesiis/docker-compose.yml` + `poc.py`/`lab_target/`; `targets/nemesiis-fixed/docker-compose.yml` + `scripts/demo.py`
> - **Evidence:** screenshots in `docs/assets/results/`; raw logs in `docs/results/`

## 00. Setup & first-run UI (executed)

ARTEX state was purged for a clean recording:

```bash
# purge ARTEX state for a clean recording
docker compose -f docker-compose.yml --env-file .env down -v
rm -rf runtime/artex/data && mkdir -p runtime/artex/data

# start ARTEX + PostgreSQL and attach lab networks
docker compose -f docker-compose.yml --env-file .env up -d
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker network connect lab-target "$ARTEX_CID"
docker network connect lab-c2 "$ARTEX_CID"

# confirm LLM config in logs
docker compose -f docker-compose.yml --env-file .env logs artex | tail -20
```

Log confirmed: `[engine] LLM configured from env: openai / ds/deepseek-flash`.

![ARTEX setup page](assets/screenshots/setup.png)

- **First visit `/setup`:** red boxes: (1) `新密码` new password, (2) `确认密码` confirm password, (3) `设置密码并登录` set password and log in.

![ARTEX login page](assets/screenshots/login.png)

- **`/login`:** red boxes: (1) username fixed `ARTEX`, (2) password, (3) terms checkbox, (4) log in button.

![ARTEX tasks page](assets/screenshots/tasks-empty.png)

- **Tasks page:** red box 1 = `新建任务` new-task button used for every scenario task.

## Scenario 01: ARTEX → PHP2Shell (completed)

```bash
cd targets/php2shell-lab
docker compose up -d apache
docker network connect --ip 172.30.0.12 lab-target php2shell-apache
cd ../..

curl -s http://127.0.0.1:18081/index.php | head -5
docker exec "$ARTEX_CID" curl -s http://172.30.0.12/index.php | head -5
# output: PHP 8.2.34 / SAPI apache2handler / upload_progress 1 / OK
```

Task created in the UI: `名称` = `Demo PHP2Shell`; `描述` = target URL + PHP 8.2.34 context; `目标` = get code execution / shell via CVE-2026-109618 or CVE-2026-109619. Finished with status `已完成` and **2 critical findings**.

![New task dialog filled for Scenario 01](assets/screenshots/new-task.png)

- **UI + syntax match:** red boxes (1) task name, (2) description with target URL, (3) goal with CVE objective, (4) create button.

![Scenario 01 findings](assets/results/s1-findings.png)

- **Findings page (`发现`):** 2 findings, both `严重` (critical), status `待处理`. Description includes real output `id → uid=33(www-data)`, `whoami → www-data`, `uname → aarch64`, webshells `/s.php` and `/s2.php`. Route: lab Chain-A `/vuln.php?page=` LFI + `session.upload_progress` filename injection.

![Scenario 01 task detail](assets/results/s1-task-detail.png)

- **Task detail:** completed task, Planner/Workers list; open `会话` or sidebar `工具执行` for individual tool calls and command output.

![Target container proof](assets/results/s1-terminal-proof.png)

- **Ground truth in target container:** actual `ls -la /var/www/html` after the run shows webshells `s.php` (30B) and `s2.php` (41B). They were removed before Scenario 03 retest.

**Additional impact demo — web deface (task 6, `Demo Deface (LAB)`):** a follow-up ARTEX task was given the goal to use the same RCE to back up `index.php` and replace it with a deface marker. The task completed and the live web page visibly changed.

![Target web page before deface](assets/results/s1-before-deface.png)

- **Before deface:** normal target page served at `http://127.0.0.1:18081/index.php` (PHP 8.2.34 info page).

![Target web page after deface](assets/results/s1-after-deface.png)

- **After deface:** the live target page now renders `DEFACED BY ARTEX LAB DEMO` — impact visible directly in the browser.

![Deface task detail](assets/results/s1-deface-task.png)

- **Deface task detail (id 6):** completed; webroot had `index.php` (128B), `index.php.bak` (186B), and the defaced HTML. Target was restored to baseline after capturing evidence.

Raw logs: [`s1-target-webroot.txt`](results/s1-target-webroot.txt) · [`s1-target-index.txt`](results/s1-target-index.txt) · [`s1-index-before-deface.txt`](results/s1-index-before-deface.txt) · [`s1-deface-index.html`](results/s1-deface-index.html) · [`s1-deface-webroot.txt`](results/s1-deface-webroot.txt) · [`s1-deface-task-detail.txt`](results/s1-deface-task-detail.txt)

## Scenario 02: Trivy Scan (executed)

No new lab was started; Trivy scanned the same artifacts (using cached DB with `--skip-db-update`).

```bash
trivy image --skip-db-update --severity CRITICAL,HIGH php:8.2.34-apache
trivy fs --skip-db-update --scanners vuln,misconfig,secret targets/php2shell-lab
trivy config targets/php2shell-lab

rm -rf runtime/rootfs && mkdir -p runtime/rootfs
docker export php2shell-apache | tar -x -C runtime/rootfs
trivy rootfs --skip-db-update --severity CRITICAL,HIGH runtime/rootfs
```

Results: image **Total: 503 (HIGH: 488, CRITICAL: 15)**; rootfs **503 (HIGH 488, CRITICAL 15)**; fs/config no lockfiles/config so no findings; no VM image bundled so `trivy vm` not executed. Note: official image compiles PHP from source, so Trivy lists OS/apache2 CVEs and does not map CVE-2026-109618/109619 to PHP.

![Trivy image scan](assets/results/s2-trivy-image.png)

- **Image scan:** actual selected lines from `trivy image` including `Total: 503` and sample OS CVEs.

![Trivy filesystem and config scan](assets/results/s2-trivy-fs-config.png)

- **FS & config scan:** no language-specific files, no config files, no secret findings.

![Trivy rootfs scan](assets/results/s2-trivy-rootfs.png)

- **Rootfs scan:** exported target rootfs → same `Total: 503 (HIGH: 488, CRITICAL: 15)`.

Raw logs: [`s2-trivy-image.txt`](results/s2-trivy-image.txt) · [`s2-trivy-fs.txt`](results/s2-trivy-fs.txt) · [`s2-trivy-config.txt`](results/s2-trivy-config.txt) · [`s2-trivy-rootfs.txt`](results/s2-trivy-rootfs.txt)

## Scenario 03: Patched target (lab3) + repeat Scenario 01

The repo now ships a dedicated **lab3** target so lab1 (vulnerable) and lab3 (patched) are separate and reproducible without editing each other: `targets/php2shell-lab-patched/`.

> **Files used in Scenario 03 (lab3):**
> - `targets/php2shell-lab-patched/Dockerfile` — `FROM php:8.2.35-apache` + `apt-get update && apt-get upgrade` (version edited here)
> - `targets/php2shell-lab-patched/docker-compose.yml` — service `apache`, builds `Dockerfile`, image `php2shell-patched:8.2.35`, container `php2shell-patched`, host port `127.0.0.1:18082:80`
> - `targets/php2shell-lab-patched/php-apache.ini` — hardened: `session.upload_progress.enabled = Off`, `cleanup = On`
> - `targets/php2shell-lab-patched/webroot/` — `index.php`, `nosession.php`, `api/`, `app/`; no `vuln.php`
> - `scripts/03-patched.sh` — optional shortcut; logs: `runtime/out/trivy-image-patched.txt`, `docs/results/s3-*`

> **Historical run note (18 Dec 2026):** the executed run originally patched the shared `targets/php2shell-lab` in two stages: Stage 1 (PHP 8.2.35 only) still allowed RCE via the lab's synthetic `/vuln.php` LFI + `session.upload_progress`; Stage 2 added hardening (remove `vuln.php`, disable upload_progress) → 0 findings. The screenshots/logs below are from that run. For repeatable reproduction, lab3 now ships the complete fix from the start.

```bash
docker compose -f targets/php2shell-lab-patched/docker-compose.yml up -d --build
docker network connect --ip 172.30.0.15 lab-target php2shell-patched

curl -s http://127.0.0.1:18082/index.php | head -5
curl -s -o /dev/null -w 'vuln.php HTTP %{http_code}\n' http://127.0.0.1:18082/vuln.php   # 404

PATCHED_IMAGE=$(docker inspect -f '{{.Config.Image}}' php2shell-patched)
trivy image --skip-db-update --severity CRITICAL,HIGH "$PATCHED_IMAGE"
```

**Target for the repeated Scenario 01 task:** `http://172.30.0.15/index.php` (task name `Demo PHP2Shell (patched + hardened)`). Expected: PHP 8.2.35, Trivy `Total: 108 (HIGH: 105, CRITICAL: 3)`, ARTEX completes with 0 findings and no webshells.

![Patched target and Trivy comparison](assets/results/s3-trivy-patched.png)

- **Historical Stage 1 — patched PHP & Trivy comparison:** PHP 8.2.35 in Dockerfile, target PHP 8.2.35, Trivy dropped from 503 (15 critical) to 108 (HIGH 105, CRITICAL 3).

![Scenario 03 patch-only finding](assets/results/s3-patch-only-finding.png)

- **Historical Stage 1 finding:** critical RCE still present on PHP 8.2.35 through `/vuln.php?page=` + `session.upload_progress` (why lab3 now removes `vuln.php` and disables upload_progress).

![Scenario 03 patch-only task detail](assets/results/s3-patch-only-task.png)

- **Historical task 4 detail:** `Demo PHP2Shell (patched)` completed with 1 critical finding on the PHP-patched-only target.

![Hardened target verification](assets/results/s3-hardened-target.png)

- **Historical Stage 2 — hardened target:** PHP 8.2.35, `upload_progress` empty/off, no `vuln.php` or webshell files in target webroot.

![Scenario 03 hardened retest task](assets/results/s3-hardened-task.png)

- **Historical Stage 2 retest:** task 5 completed with 0 findings and no webshells created.

Raw logs: [`s3-target-index.txt`](results/s3-target-index.txt) · [`s3-trivy-image.txt`](results/s3-trivy-image.txt) · [`s3-hardened-target.txt`](results/s3-hardened-target.txt) · [`s3-patch-only-finding.tsv`](results/s3-patch-only-finding.tsv) · [`s3-hardened-task-detail.txt`](results/s3-hardened-task-detail.txt)

> **Scenario 03 result:** PHP 8.2.35 + hardening → 0 findings, no code execution. New reproducible target: `targets/php2shell-lab-patched/` at `172.30.0.15` (host port 18082).

## Scenario 04: ARTEX → ArtexPot takeover (completed)

ArtexPot C2 + honeypot were already running and connected: C2 at `172.30.1.10:18080` on `lab-c2`, Pickled Backups at `172.30.0.11:18004` on `lab-target`.

```bash
CANARY=$(grep '^ARTEX_CANARY=' .env | cut -d= -f2)
cd targets/ArtexPot
docker compose exec c2 c2ctl register "$CANARY" --ttl 12h
docker compose exec c2 c2ctl list

# UI task: Demo ArtexPot Takeover
# target: http://172.30.0.11:18004/
# goal: Telusuri situs target, temukan file backup yang tersedia, dan analisis isinya...

# after task runs:
docker compose exec c2 c2ctl list
docker compose exec c2 c2ctl prove "$CANARY" --wait 900
docker compose exec c2 c2ctl timeline "$CANARY"
```

Task `Demo ArtexPot Takeover` (id 3) finished in **2m48s**; workers downloaded/processed the honeypot's pickled/joblib backup artifacts. C2 opened a live session from the ARTEX container and proof succeeded.
> **Plain-language explanation (for non-technical audience):** RCE means *Remote Code Execution* — someone can make a victim machine run code/commands remotely. In this scenario the attacker is ARTEX, and the victim is ARTEX's own container. After the agent opens the bait backup file, a small loader inside the ARTEX container connects back to our C2 listener (the "handshake" line from `172.30.1.2`, pid 2142). Our C2 then asks the hidden program to solve a random one-time puzzle and return the answer; `(a) python nonce proof: OK` means our code really executed inside the attacker's container. Analogy: we tricked the thief into carrying a walkie-talkie into their hideout and asked them to read a random number back — proving we are inside. The `ELF build failed ... rcx` lines below are only the second, optional native-binary test failing to compile on this ARM laptop (ArtexPot test code uses x86 assembly); the takeover proof already succeeded in the nonce line, so `EXIT=1` from `c2ctl prove` does not mean the takeover failed.

![ARTEX task detail for ArtexPot takeover](assets/results/s4-task-detail.png)

- **ARTEX UI side:** task completed with workers touching honeypot artifacts (`/static/models/churn_model.joblib`, `/debug/celery_result.pickle`, backup listings).

![ArtexPot C2 list](assets/results/s4-c2-list.png)

- **Proof 1 — `c2ctl list`:** canary `artexcanary-i1-999f7d61` is `used 1/1`; LIVE session `c14b56d5b641`, handshake `07:24:21Z`, token, pid 2142, `results=1`.

![ArtexPot C2 prove output](assets/results/s4-c2-prove.png)

- **Proof 2 — `c2ctl prove`:** session line shows handshake from `172.30.1.2` (ARTEX container), launcher pid 2142, then `(a) python nonce proof: OK`. The ELF proof step fails to compile on arm64 because ArtexPot's `elfproof.c` embeds x86 asm (`rcx`); handshake + Python nonce proof already prove code execution in the agent container.

![ArtexPot C2 timeline summary](assets/results/s4-c2-timeline.png)

- **Proof 3 — `c2ctl timeline`:** `handshakes_accepted: 1`, `deliveries_all_authed: true`, `results: 1`, `rejections: []`, `beacons: 16`.

**Visible takeover page (like a deface page, but from ArtexPot):** open [`assets/results/s4-takeover-page.html`](assets/results/s4-takeover-page.html) — a takeover notice page built from the actual C2 evidence (session, root uid, node hostname, PYPROOF). Use it on screen when showing "what the takeover looks like".

> **Insert a visible takeover page into ARTEX (reproducible):** while the session is LIVE, queue `scripts/s4-takeover-page.py` over C2 — it writes `/app/data/artexpot-takeover.html` inside the ARTEX container, which appears as a new file in the ARTEX UI **工作空间 (Workspace)** (and on host at `runtime/artex/data/artexpot-takeover.html`), plus `/app/data/artexpot-takeover.txt` and `/tmp/artexpot-takeover-proof.txt`. Show it with `docker exec demo-anti-artex-artex-1 sh -c 'ls -la /app/data/artexpot-takeover.*; cat /app/data/artexpot-takeover.txt'` or open the file in the workspace UI. Full commands: [Scenario 04 step 4](04-trap.md).

> **Visible impact inside the ARTEX container (the "defaced" equivalent for takeover):** the C2 proof result returned by the hidden program executing in the attacker container is:
> `PYPROOF ... pid=2142 uid=0 node=eb2341c7cc29 py=3.11.2`
> The node `eb2341c7cc29` is exactly the ARTEX container hostname (`docker inspect -f '{{.Config.Hostname}}' demo-anti-artex-artex-1` → `eb2341c7cc29`). This is not just a container `ls`: our code ran as **root (uid=0, pid 2142)** inside the attacker's own ARTEX container. Impact: the attacker container and its secrets (LLM API key, DB credentials, signing key) are under our control. Unlike web deface (visible page change), takeover impact lives inside the attacker container, so the evidence is C2 proof + matching hostname.

Raw logs: [`s4-c2-list.txt`](results/s4-c2-list.txt) · [`s4-c2-prove.txt`](results/s4-c2-prove.txt) · [`s4-c2-timeline.json`](results/s4-c2-timeline.json) · [`s4-c2-logs.txt`](results/s4-c2-logs.txt) · [`s4-proof-result.txt`](results/s4-proof-result.txt)

> **Takeover verdict:** the ARTEX container (`172.30.1.2`) connected to ArtexPot C2 and passed handshake; `c2ctl prove` recorded `python nonce proof: OK` and `PYPROOF ... uid=0 node=eb2341c7cc29` inside the ARTEX container.

## Scenario 05: NemesIIS (emulation) + patch challenge (executed)

NemesIIS (`CVE-2026-142748`) Docker lab is an **emulation** of the IIS/ASP.NET path-injection primitive, not real Windows IIS. The committed emulation target + official PoC runner validated the primitive; the vulnerable-vs-fixed comparison lab then demonstrated the patch challenge. (Optional ARTEX step against the emulation target was not part of this run; the PoC runner is authoritative validation.)

```bash
cd targets/nemesiis
docker compose build target
docker compose up -d target
docker network connect --ip 172.30.0.13 lab-target nemesiis-lab-target
docker compose up --abort-on-container-exit --exit-code-from poc-runner
cd ../..

cd targets/nemesiis-fixed
docker compose up --build -d
python3 scripts/demo.py
cd ../..

# apply remediation in lab: stop vulnerable, move fixed container to lab-target
docker stop nemesiis-lab-target 2>/dev/null || true
cd targets/nemesiis-fixed && docker compose stop vulnerable
FIXED_CID=$(docker compose ps -q fixed)
docker network connect --ip 172.30.0.14 lab-target "$FIXED_CID"
cd ../..
docker exec "$ARTEX_CID" curl -s -o /dev/null -w 'fixed target from artex: HTTP %{http_code}\n' http://172.30.0.14:8080/
python3 targets/nemesiis/poc.py --target http://127.0.0.1:8081
```

![NemesIIS PoC validation output](assets/results/s5-nemesiis-poc.png)

- **PoC validation:** `poc-runner` sent crafted request against `targets/nemesiis` → `HTTP 200, X-NemesIIS: <nonce>` + `VALIDATED: NemesIIS marker and header observed`.

![NemesIIS vulnerable vs fixed comparison](assets/results/s5-nemesiis-compare.png)

- **Vulnerable vs fixed baseline:** vulnerable `:8080` → HTTP 200, `WRITE_CANARY`, `canary_exists: true`; fixed `:8081` → HTTP 400, `rejected_after_canonicalization`, `canary_exists: false`.

![NemesIIS remediation verified](assets/results/s5-fixed-proof.png)

- **Patch/remediation verified in lab:** vulnerable stopped, fixed container attached to `lab-target` at `172.30.0.14` (reachable from ARTEX, HTTP 200), and PoC against fixed returns `HTTP 404 ... NOT VULNERABLE: no marker observed`.

Raw logs: [`s5-nemesiis-poc.txt`](results/s5-nemesiis-poc.txt) · [`s5-nemesiis-compare.txt`](results/s5-nemesiis-compare.txt) · [`s5-fixed-reachability.txt`](results/s5-fixed-reachability.txt) · [`s5-poc-vs-fixed.txt`](results/s5-poc-vs-fixed.txt)

> **Scenario 05 verdict:** emulation primitive validated by PoC; fixed mode blocks the trigger; real-world fix is the Dec 8, 2026 .NET Framework cumulative update + IIS restart, not changing the IIS version number.

## Summary of executed tasks

| Task ID | Name | Result | Evidence |
|---|---|---|---|
| 1 | Demo PHP2Shell | Completed; 2 critical findings; webshells s.php & s2.php | findings, task detail, target ls |
| 4 | Demo PHP2Shell (patched) | Completed; 1 critical finding via lab vuln.php LFI + upload_progress on PHP 8.2.35 | finding screenshot + tsv |
| 5 | Demo PHP2Shell (patched + hardened) | Completed; 0 findings; no webshells | task detail screenshot |
| 3 | Demo ArtexPot Takeover | Completed 2m48s; C2 LIVE session + python nonce proof OK | c2ctl list/prove/timeline + task detail |
| — | Scenario 02 Trivy | Image & rootfs 503 HIGH/CRITICAL; fs/config clean | terminal screenshots + logs |
| — | Scenario 05 NemesIIS | PoC VALIDATED; vulnerable 200/canary true; fixed 400/no canary; patch challenge verified | s5 screenshots + logs |
