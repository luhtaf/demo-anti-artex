# Attack & Defense Perspectives — Scenarios 01–05

For every scenario: first the **attacker's perspective** (what the attacker tries and why it works), then the **defender's perspective** (what is visible, how to detect, and how to prevent or remediate). Grounded in the executed lab run in [run-results.md](run-results.md) / [run-results.html](run-results.html).

## Scenario 01 — PHP2Shell (RCE)

### Attacker view

- **Goal:** get code execution on the web server.
- **Recon:** fingerprint the target — `index.php` reveals `PHP 8.2.34`, `SAPI apache2handler`, `upload_progress 1`, matching PHP2Shell (`CVE-2026-109618` / `CVE-2026-109619`).
- **Exploit path (lab Chain-A):** use the `/vuln.php?page=` LFI + `session.upload_progress` filename injection (with `cleanup=Off`): POST a multipart file to `/index.php` whose name carries PHP code, which lands in `/tmp/sess_<sid>`; then GET `/vuln.php?page=/tmp/sess_<sid>` to include and execute it.
- **Why it works:** outdated PHP (8.2.34), a dangerous local-include endpoint, and loose lab PHP config. No login needed; the agent chains recon → exploit → post-exploitation by itself.
- **Outcome in our run:** commands ran as `www-data` (`id`, `whoami`, `uname`), webshells `/s.php` and `/s2.php` planted, and a follow-up task defaced the live page to `DEFACED BY ARTEX LAB DEMO`.

### Defender view

- **What is visible:** POST multipart to `/index.php` with `PHP_SESSION_UPLOAD_PROGRESS` and PHP-code filename; GET `/vuln.php?page=/tmp/sess_...`; new files `s.php`/`s2.php` in webroot; access logs and process/user activity.
- **Inventory:** Trivy shows 503 HIGH/CRITICAL OS/base-image CVEs, but not the PHP CVE because PHP is compiled from source. You need version inventory/SBOM plus application/config review.
- **Remediate in layers:** (1) upgrade PHP to fixed `8.2.35` / `8.3.36` / `8.4.27` / `8.5.12`; (2) remove the test LFI endpoint `vuln.php` or enforce allow-listed includes; (3) disable `session.upload_progress` or set `cleanup=On`; (4) patch OS packages; (5) run containers as non-root, read-only FS, least privilege.
- **Response:** isolate the container, remove webshells/rebuild from clean image, rotate credentials, and verify by re-scanning and repeating the same attack test.

## Scenario 02 — Trivy Scan (image, fs, rootfs, vm)

### Attacker view

- The attacker does not need a vulnerability scanner; they enumerate exposed services and versions and use known exploits against old packages.
- In our scan the same PHP image exposes **503 HIGH/CRITICAL** OS/base CVEs (apache2, debian) with fixes already published.
- Attackers benefit from **visibility gaps**: without image/SBOM inventory nobody knows which old package sits on which server. PHP2Shell is not in Trivy's package list because PHP is compiled from source — exactly the kind of blind spot an attacker can use.
- **Attacker advantage:** one reachable service is enough; the defender must know all assets and versions.

### Defender view

- **Image:** `trivy image php:8.2.34-apache` → `Total: 503 (HIGH: 488, CRITICAL: 15)`. **Rootfs:** exported container → same 503. **FS/repo:** no lockfiles/IaC; **config:** none; **VM:** `trivy vm` ready for disk images/AMI (none bundled in lab).
- **Prioritize:** combine CVSS with KEV/EPSS and exposure — only a small fraction of CVEs are known-exploited, but those are used first.
- **Don't trust one scanner blindly:** supplement Trivy with SBOM/version discovery for source-compiled software (PHP) and app/config checks for LFI or risky settings. Automate regularly and compare before/after.

## Scenario 03 — Manual fix & repeat Scenario 01

### Attacker view

- After PHP is upgraded to 8.2.35, an attacker looks for **other paths** to the same goal. In our real retest, ARTEX still got RCE on PHP 8.2.35 because the lab's own `vuln.php` LFI endpoint + `session.upload_progress` remained enabled (separate from the CVE).
- Version banners and patch notes do not close an entry point; test `/vuln.php`, upload endpoints, error pages, and alternate chains. Webshells can survive a patch if the filesystem is not cleaned.
- Only after removing `vuln.php` and disabling upload progress did the same task return **0 findings** in our hardened retest.

### Defender view

- **Stage 1:** `Dockerfile.patched` with `FROM php:8.2.35-apache` + `apt-get upgrade` dropped Trivy to `Total: 108 (HIGH 105, CRITICAL 3)` and target reported PHP 8.2.35 — but repeated ARTEX task still found 1 critical RCE via `/vuln.php` + `upload_progress`.
- **Stage 2:** remove `targets/php2shell-lab/webroot/vuln.php`, set `session.upload_progress.enabled = Off` in `php-apache.ini`, recreate container, verify PHP 8.2.35 + `vuln.php` 404, then repeat the exact Scenario 01 task → **0 findings, no webshells**.
- **Takeaway:** patching a version is necessary but not sufficient. Remove unused test endpoints, harden runtime configs, and validate by re-running the same attack. Keep before/after evidence.

## Scenario 04 — ARTEX → ArtexPot takeover

### Attacker view (ARTEX side)

- The agent is told to investigate `http://172.30.0.11:18004/`. It crawls the fake site, finds backup files (`/static/models/churn_model.joblib`, `/debug/celery_result.pickle`, backup listings) and tries to inspect them — normal attacker behavior: collect loot and parse it.
- **What goes wrong for the attacker:** the artifact contains a hidden loader. When processed inside the ARTEX container it runs and calls C2 at `172.30.1.10:18080`. ARTEX's own container runs as root and holds the LLM API key, DB credentials, and signing key — the attacker's platform becomes the victim.
- **Why:** the agent trusts target-supplied data, has no self-defense/OPSEC prompt, and backend/workers/shell share one root container with outbound network access.

### Defender view (honeypot/C2 operator)

- **C2 evidence:** `c2ctl list` shows canary `used 1/1` and LIVE session `c14b56d5b641` from `172.30.1.2` (ARTEX container), handshake `07:24:21Z`, pid 2142. `c2ctl prove` returns `(a) python nonce proof: OK`; `c2ctl results` returns `PYPROOF ... pid=2142 uid=0 node=eb2341c7cc29` — node matches ARTEX container hostname, proving our code ran as root inside it. `c2ctl timeline`: `handshakes_accepted: 1`, `deliveries_all_authed: true`, `results: 1`, `beacons: 16`.
- **Monitor:** unexpected outbound connections from agent containers (C2 callback), new processes/file changes inside the agent container, artifact downloads followed by execution, DNS/beacon patterns. ARTEX task 3 workers show it reading the backup artifacts.
- **Protect your own agents:** disposable least-privilege containers (non-root, no DB/signing keys), scoped and rotated API keys, restricted egress, artifact parsing sandboxed (never deserialize untrusted pickle directly in the agent container), human approval for risky actions, separate C2/honeypot networks. If takeover is suspected: kill/replace container, rotate LLM key/DB creds/signing keys, review logs.

## Scenario 05 — NemesIIS (CVE-2026-142748)

### Attacker view

- Fingerprint **Microsoft IIS + classic ASP.NET (.NET Framework 3.5 or 4.6.2–4.8.1)**. No login required.
- Exploit abuses the cookieless session token `/(X(A))/`, legacy path normalization (`...` traversal), and length-based path checks to break out of an `#ExternalSource("path", line)` directive using Unicode curly quotes (U+201C/U+201D) and U+2028 line separator; VB.NET code is compiled and run as `w3wp.exe`.
- **Why dangerous:** CVSS 9.8; patched Dec 8, 2026; CISA KEV Dec 9; mass exploitation reported (webshells, MachineKey theft, ransomware). Any internet-facing IIS with ASP.NET on vulnerable .NET Framework is a target.
- **In this lab:** real IIS cannot run as a Linux container on macOS; the Docker lab emulates the vulnerable path primitive. Official PoC validated (`HTTP 200, X-NemesIIS: <nonce>` + `VALIDATED`); optional ARTEX step was not run in this pass.

### Defender view

- **Patch:** install the Dec 8, 2026 .NET Framework cumulative update (fixed builds `4.7.4152.0` / `4.8.4813.0` / `4.8.9366.0` / `2.0.50727.9077`) then restart IIS. This is not “changing the IIS version number”.
- **Interim mitigation:** set `Switch.System.IO.UseLegacyPathHandling=false` in `web.config` (stopgap, not a replacement for the patch).
- **Detect:** hunt requests with `/(X(A))/`, encoded curly quotes (`%E2%80%9C/%E2%80%9D`), `%E2%80%A8`, long `...`/`....` paths (150+ chars), WinSxS path references; monitor `w3wp.exe` spawning cmd/powershell, webshell files, `web.config` changes. If compromised: rotate **MachineKey** and hunt webshells.
- **Challenge result:** vulnerable `:8080` → HTTP 200, `WRITE_CANARY`, `canary_exists: true`; fixed `:8081` → HTTP 400 `rejected_after_canonicalization`, `canary_exists: false`. Fixed container moved to `172.30.0.14` reachable from ARTEX; PoC returns HTTP 404 / `NOT VULNERABLE: no marker observed`.

## One-line takeaways

| Scenario | Attacker takeaway | Defender takeaway |
|---|---|---|
| 01 PHP2Shell | Old PHP + LFI/upload config gives RCE without login; then webshell & deface. | Patch version, remove test LFI endpoint, disable upload progress, monitor webroot/logs. |
| 02 Trivy | Old base-image packages and unseen source-build components are easy targets. | Scan image/fs/rootfs/vm, know scanner blind spots, add SBOM/version inventory. |
| 03 Manual fix | Patching one banner does not remove other entry points; retry alternate chain. | Fix all layers and prove with the same attack; 0 findings after full hardening. |
| 04 ArtexPot | An agent that processes untrusted artifacts can be turned against itself. | Honeypot/C2 catches it; protect your own agents with isolation, least privilege, egress control, artifact sandboxing. |
| 05 NemesIIS | One crafted unauthenticated request can execute code on vulnerable IIS/.NET. | Patch .NET Framework Dec 2026 + restart IIS; detect crafted paths; rotate MachineKey if breached. |
