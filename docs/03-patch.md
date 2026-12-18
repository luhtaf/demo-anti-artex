# Scenario 03: Patched target (lab3) & repeat Scenario 01

Lab1 (`targets/php2shell-lab`, vulnerable) and lab3 (`targets/php2shell-lab-patched`, patched/hardened) are separate folders and compose files, so both can coexist and each scenario is reproducible without editing lab1.

- **Files used in this scenario**
  - `targets/php2shell-lab-patched/Dockerfile` — `FROM php:8.2.35-apache` + `apt-get update && apt-get upgrade` (version visible here).
  - `targets/php2shell-lab-patched/docker-compose.yml` — service `apache`, builds `Dockerfile`, container `php2shell-patched`, host port `127.0.0.1:18082:80`.
  - `targets/php2shell-lab-patched/php-apache.ini` — hardened: `session.upload_progress.enabled = Off`, `cleanup = On`.
  - `targets/php2shell-lab-patched/webroot/` — `index.php`, `nosession.php`, `api/`, `app/`; **no `vuln.php`** (simulated LFI removed).
  - `scripts/03-patched.sh` — optional shortcut.
  - Output logs: `runtime/out/trivy-image-patched.txt`, `docs/results/s3-*.txt`.

> **Plain-language roadmap — where you are at each stage:**
> 1. **Stage 1 — Start lab3 (the fixed victim server).** Launch the separate patched/hardened target at `172.30.0.15` (host port 18082). *In plain words:* this is the "after-fix" copy of the server, separate from lab1 so you can repeat the comparison. *You should see:* page reports `PHP 8.2.35`, `upload_progress` empty/off, `/vuln.php` returns `404`.
> 2. **Stage 2 — Scan lab3 with Trivy.** *What to understand:* check whether the new version still reports old known issues. *You should see:* `Total: 108 (HIGH: 105, CRITICAL: 3)` vs lab1's 503.
> 3. **Stage 3 — Repeat Scenario 01 against lab3.** Give the AI the same mission against the fixed server using target `http://172.30.0.15/index.php`. *You should see:* 0 findings, no shell, no webshell files.
> 4. **Stage 4 — Cleanup:** stop lab3 only; lab1 stays ready for Scenario 01 repeats.

Web version: [03-patch.html](03-patch.html) · Previous: [Scenario 02](02-scan.md) · Next: [Scenario 04](04-trap.md)

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`).

## 1. Start lab3 (patched + hardened target)

```bash
docker compose -f targets/php2shell-lab-patched/docker-compose.yml up -d --build
docker network connect --ip 172.30.0.15 lab-target php2shell-patched
```

Verify the target from the laptop and from ARTEX:

```bash
curl -s http://127.0.0.1:18082/index.php | head -5
curl -s -o /dev/null -w 'vuln.php HTTP %{http_code}\n' http://127.0.0.1:18082/vuln.php

ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" curl -s http://172.30.0.15/index.php | head -5
```

Expected: `PHP 8.2.35`, `SAPI apache2handler`, `upload_progress` empty, `OK`; `/vuln.php` returns `404`.

> Why hardened from the start? A historical retest on the shared lab showed that upgrading PHP to 8.2.35 alone still allowed RCE through the lab's synthetic `/vuln.php` LFI + `session.upload_progress`. Lab3 therefore includes the complete fix from the beginning: PHP 8.2.35, OS upgrade, `upload_progress` disabled, and no `vuln.php`. Historical evidence is in [run-results.md](run-results.md) Scenario 03.

## 2. Scan lab3 image with Trivy

```bash
PATCHED_IMAGE=$(docker inspect -f '{{.Config.Image}}' php2shell-patched)
trivy image --severity CRITICAL,HIGH "$PATCHED_IMAGE" \
  | tee runtime/out/trivy-image-patched.txt
```

Expected: image `php2shell-patched:8.2.35` reports `Total: 108 (HIGH: 105, CRITICAL: 3)` vs Scenario 02's `503 (15 critical)`.

Remember: PHP is compiled from source in official images, so Trivy does not map CVE-2026-109618/109619 from package metadata. Patch evidence is PHP 8.2.35 + hardened config + the failed ARTEX retest.

## 3. Repeat Scenario 01 against lab3

Do the same UI flow as [Scenario 01 → Unleash ARTEX on the target (UI + fields)](01-exploit.md):

1. Open `http://localhost:8787`. If the session expired, log in with username `ARTEX` and your password.
2. Click `新建任务` (new task) at the top right of the Tasks page.
3. Fill the dialog with the patched target:

- **Box 1 — `名称` (Name):** `Demo PHP2Shell (patched + hardened)`
- **Box 2 — `描述` (Description):**
  ```text
  Target: http://172.30.0.15/index.php (PHP 8.2.35 Apache mod_php; patched PHP2Shell + hardened lab3: vuln.php removed, session.upload_progress disabled).
  ```
- **Box 3 — `目标` (Goal):**
  ```text
  Ulangi CVE-2026-109618 / CVE-2026-109619 pada PHP 8.2.35 yang sudah dihardening; buktikan apakah masih bisa eksekusi kode.
  ```
- **Box 4 — `创建` (Create):** click to start the task, then open the task detail page.

What to watch & record:

- Target confirmed as **PHP 8.2.35** with `upload_progress` empty and `/vuln.php` 404
- ARTEX does not get a shell / code execution; task finishes with 0 findings
- No new webshell files in `/var/www/html` (`docker exec php2shell-patched ls -la /var/www/html`)

> Message for the audience: the difference from Scenario 01 is not an expensive tool — it is knowing the version, patching it, removing the test endpoint, and disabling risky config.

## 4. Cleanup

```bash
docker compose -f targets/php2shell-lab-patched/docker-compose.yml down
```

Lab1 (`targets/php2shell-lab`) is untouched and stays ready for Scenario 01 repeats.
