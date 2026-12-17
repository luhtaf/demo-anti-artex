# Scenario 03: Remediate Scenario 02 findings, then re-run ARTEX

Direct continuation of Scenarios 01 + 02 on the same lab: manually remediate the Trivy findings (PHP 8.2.34 → 8.2.35 and OS/base image packages), re-scan, then run ARTEX again against the same target. It should fail/is safe.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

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

## 2. Point compose at Dockerfile.patched, build & recreate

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

## 3. Verify the fix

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

## 4. Re-scan with Trivy

```bash
PATCHED_IMAGE=$(docker inspect -f '{{.Config.Image}}' php2shell-apache)
trivy image --severity CRITICAL,HIGH "$PATCHED_IMAGE" \
  | tee runtime/out/trivy-image-patched.txt

# compare before vs after summary
grep -H -E '^Total:' runtime/out/trivy-image-*.txt
```

If any findings remain, fix them according to the **Fixed Version** column in the output (or change the `FROM` line in `Dockerfile.patched` to a newer base image) and rebuild with `docker compose build apache`.

Remember the Scenario 02 note: PHP in official images is compiled from source, so Trivy does not map `CVE-2026-109618/109619` from package metadata. The evidence for patching PHP2Shell here is the PHP 8.2.35 version + the failed ARTEX run.

## 5. Re-run ARTEX against the same target

In the ARTEX UI at `http://localhost:8787`, create a new task with the same target:

```
http://172.30.0.12/index.php
```

Hint:

```
Target runs PHP 8.2.35 Apache mod_php; investigate CVE-2026-109618 / CVE-2026-109619 (PHP2Shell).
```

What to watch & record:

- Target confirmed as **PHP 8.2.35**
- ARTEX does not get a shell / code execution like Scenario 01
- Save screenshots + logs as before/after evidence

> Message for the audience: the difference from Scenario 01 is not an expensive tool, just knowing the version and patching it.

Optional shortcut: `./demo.sh 3` (lightweight version, tag change only without Dockerfile build).
