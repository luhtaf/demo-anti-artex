# php2shell-lab-patched (Scenario 03 target)

Dedicated target for **Scenario 03 (manual fix / retest)** so lab1 (vulnerable) and lab3 (patched) do not share mutable files.

- **Image/Dockerfile:** `Dockerfile` uses `FROM php:8.2.35-apache` + `apt-get update && apt-get upgrade`.
- **Hardening:** `php-apache.ini` sets `session.upload_progress.enabled = Off` (and `cleanup = On`); `webroot/` contains no `vuln.php` (simulated LFI endpoint removed).
- **Compose:** `docker-compose.yml`, service `apache`, container `php2shell-patched`, host port `127.0.0.1:18082 -> 80`.
- **Lab network IP:** attach with `docker network connect --ip 172.30.0.15 lab-target php2shell-patched`.
- **ARTEX target URL:** `http://172.30.0.15/index.php`.

Start:

```bash
docker compose -f targets/php2shell-lab-patched/docker-compose.yml up -d --build
docker network connect --ip 172.30.0.15 lab-target php2shell-patched
curl -s http://127.0.0.1:18082/index.php | head -5
# expected: PHP 8.2.35 / SAPI apache2handler / upload_progress (empty) / OK
```

This target was validated in the executed run (task `Demo PHP2Shell (patched + hardened)` → 0 findings, no webshells).
