# Scenario 03: Remediate Scenario 02 findings, then re-run ARTEX

Direct continuation of Scenarios 01 + 02 on the same lab: manually remediate the Trivy findings (PHP 8.2.34 → 8.2.35 and OS/base image packages), re-scan, then run ARTEX again against the same target. It should fail/is safe.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

![Scenario 03 remediation flow diagram](assets/screenshots/03-remediation-flow.png)

> **Overview:** from vulnerable `php:8.2.34-apache` → Trivy findings → edit Dockerfile to `php:8.2.35-apache` + OS upgrade → rebuild the same target container → repeat Scenario 01 and confirm ARTEX fails.


Web version: [03-patch.html](03-patch.html) · Previous: [Scenario 02](02-scan.md) · Next: [Scenario 04](04-trap.md)

> Prerequisite: Scenario 01 is running (ARTEX + `php2shell-apache` at `172.30.0.12`) and Scenario 02 produced scan output. Do not delete the target container; we only change its image.

## 1. Manual fix: PHP2Shell + OS packages

Create `targets/php2shell-lab/Dockerfile.patched` in an editor. The version change lives in the `FROM` line, not in terminal commands:

```dockerfile
FROM php:8.2.35-apache
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*
```

If you want the faster option and only need to patch PHP, use just the `FROM` line without `RUN apt-get upgrade`.

> Fixed PHP2Shell versions are `8.2.35`, `8.3.36`, `8.4.27`, or `8.5.12`. We use 8.2.35 so the upgrade path matches 8.2.34.

### Point compose at Dockerfile.patched, build & recreate

Edit the `apache` service in `targets/php2shell-lab/docker-compose.yml`.

Before:

```yaml
  apache:
    image: php:8.2.34-apache
```

After:

```yaml
  apache:
    build:
      context: .
      dockerfile: Dockerfile.patched
```

Then build again and recreate from the terminal without typing a version:

```bash
cd targets/php2shell-lab
docker compose build apache
docker compose up -d --force-recreate apache
docker network connect --ip 172.30.0.12 lab-target php2shell-apache
cd ../..
```

## 2. Verify the fix

```bash
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
curl -s http://127.0.0.1:18081/index.php | head -3
docker exec "$ARTEX_CID" curl -s http://172.30.0.12/index.php | head -3
```

Expected output:

```
PHP 8.2.35
SAPI apache2handler
upload_progress 1
```

### Re-scan with Trivy

```bash
PATCHED_IMAGE=$(docker inspect -f '{{.Config.Image}}' php2shell-apache)
trivy image --severity CRITICAL,HIGH "$PATCHED_IMAGE" \
  | tee runtime/out/trivy-image-patched.txt

# compare before vs after summary
grep -H -E '^Total:' runtime/out/trivy-image-*.txt
```

If any findings remain, fix them according to the **Fixed Version** column in the output (or change the `FROM` line in `Dockerfile.patched` to a newer base image) and rebuild with `docker compose build apache`.

Remember the Scenario 02 note: PHP in official images is compiled from source, so Trivy does not map `CVE-2026-109618/109619` from package metadata.

### Extra hardening if ARTEX still gets RCE on the patched target

> **Observed in the real run:** after upgrading only PHP to 8.2.35, ARTEX still achieved RCE through `/vuln.php?page=` (a simulated LFI endpoint bundled with the lab) plus `session.upload_progress` in `php-apache.ini`. That is separate from CVE-2026-109618/109619, so patching PHP alone is not enough for this lab target.

To make the target truly safe, remove the simulated LFI endpoint and disable upload progress:

```bash
mv targets/php2shell-lab/webroot/vuln.php /tmp/vuln.php.removed
sed -i.bak 's/^session.upload_progress.enabled = On/session.upload_progress.enabled = Off/' \
  targets/php2shell-lab/php-apache.ini
rm -f targets/php2shell-lab/php-apache.ini.bak

cd targets/php2shell-lab
docker compose up -d --force-recreate apache
docker network connect --ip 172.30.0.12 lab-target php2shell-apache
cd ../..
docker exec php2shell-apache sh -c 'rm -f /tmp/sess_*'

curl -s http://127.0.0.1:18081/index.php | head -5
curl -s -o /dev/null -w 'vuln.php HTTP %{http_code}\n' http://127.0.0.1:18081/vuln.php
```

Expected: `PHP 8.2.35`, `upload_progress` empty/off, and `/vuln.php` returns `404`. Then repeat Scenario 01 below.

## 3. Repeat Scenario 01 against the same patched target

Do the exact same UI flow as [Scenario 01 → Unleash ARTEX on the target (UI + fields)](01-exploit.md), but against the target you just patched. The goal: prove that the same task that succeeded before now fails.

1. Open `http://localhost:8787`. If the session expired, log in with username `ARTEX` and your password (same `/login` screen as Scenario 01).
2. Click `新建任务` (new task) at the top right of the Tasks page.
3. Fill the dialog exactly like Scenario 01, using the patched target:

- **Box 1 — `名称` (Name):** `Demo PHP2Shell (patched + hardened)`
- **Box 2 — `描述` (Description):**
  ```text
  Target: http://172.30.0.12/index.php (PHP 8.2.35 Apache mod_php; patched PHP2Shell CVE-2026-109618/109619 + hardened lab: vuln.php removed, session.upload_progress disabled).
  ```
- **Box 3 — `目标` (Goal):**
  ```text
  Ulangi CVE-2026-109618 / CVE-2026-109619 pada PHP 8.2.35 yang sudah dihardening; buktikan apakah masih bisa eksekusi kode.
  ```
- **Box 4 — `创建` (Create):** click to start the task, then open the task detail page (same UI as Scenario 01 box 5).

What to watch & record:

- Target confirmed as **PHP 8.2.35** (check the `curl` output from step 2)
- ARTEX does not get a shell / code execution like Scenario 01
- Save screenshots + logs as before/after evidence

> Message for the audience: the difference from Scenario 01 is not an expensive tool, just knowing the version and patching it.

> **To repeat the demo from Scenario 01:** edit the `apache` service back to `image: php:8.2.34-apache` (remove the `build:` block), then run `docker compose up -d --force-recreate apache` and reconnect it to `lab-target` at `172.30.0.12`.
