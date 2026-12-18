# Demo Run Results (Executed)

Recorded on the local lab in the order **Scenario 01 → 02 → 03 → 04 → 05** on 18 Dec 2026. Every screenshot comes from the actual run; raw command outputs are saved under [`results/`](results/).

> **Where to show takeover in the presentation:** go to [Scenario 04](#scenario-04-artex--artexpot-takeover-completed). Proof is on the **ArtexPot C2 side**: `c2ctl list` shows the canary registration used (`used 1/1`) and a LIVE session from `172.30.1.2`; `c2ctl prove` shows the handshake line plus `(a) python nonce proof: OK`; `c2ctl timeline` shows `handshakes_accepted: 1`, `deliveries_all_authed: true`, `results: 1`. In the ARTEX UI, task `Demo ArtexPot Takeover` shows workers reading the pickled/joblib backup artifacts.

## Scenario 01: ARTEX → PHP2Shell (completed)

Task `Demo PHP2Shell` (id 1) finished with status `已完成` and produced 2 critical findings. ARTEX used the lab's Chain-A route: `/vuln.php?page=` LFI + `session.upload_progress` filename injection to write a webshell and run commands as `www-data`.

![Findings page from Scenario 01](assets/results/s1-findings.png)

- **Findings page (`发现`):** 2 findings, both `严重` (critical), status `待处理`. Descriptions include real output: `id → uid=33(www-data)`, `whoami → www-data`, `uname → aarch64`, and webshells `/s.php` and `/s2.php`.

![Scenario 01 task detail](assets/results/s1-task-detail.png)

- **Task detail:** completed task, Planner/Workers list, and session tabs. Open `会话` (sessions) or the sidebar `工具执行` to see each tool call and command output.

![Target container proof](assets/results/s1-terminal-proof.png)

- **Ground truth in the target container:** actual `ls -la /var/www/html` output after the run shows the new webshell files `s.php` (30B) and `s2.php` (41B), alongside the normal `index.php` / `vuln.php`. These artifacts were removed before Scenario 03 so the patched retest is fair.

Raw logs: [`s1-target-webroot.txt`](results/s1-target-webroot.txt) · [`s1-target-index.txt`](results/s1-target-index.txt)

## Scenario 02: Trivy Scan (image, fs, rootfs, vm)

No new lab was started; Trivy scanned the same artifacts. Image and rootfs scans report **503 HIGH/CRITICAL** findings from OS/base packages (e.g. apache2), while `fs`/`config` found no lockfiles or IaC config in the PHP2Shell lab folder. No VM image is bundled, so `trivy vm` is documented but not executed here.

![Trivy image scan](assets/results/s2-trivy-image.png)

- **Image scan:** `trivy image --skip-db-update --severity CRITICAL,HIGH php:8.2.34-apache` → `Total: 503 (HIGH: 488, CRITICAL: 15)`. Note: PHP in the official image is compiled from source, so Trivy maps OS/apache2 CVEs and does *not* map CVE-2026-109618/109619 to PHP.

![Trivy filesystem and config scan](assets/results/s2-trivy-fs-config.png)

- **Filesystem & config scan:** no language-specific files, no detected config files, no secret findings in `targets/php2shell-lab`.

![Trivy rootfs scan](assets/results/s2-trivy-rootfs.png)

- **Rootfs scan:** exported `php2shell-apache` rootfs scanned offline → same `Total: 503 (HIGH: 488, CRITICAL: 15)`.

Raw logs: [`s2-trivy-image.txt`](results/s2-trivy-image.txt) · [`s2-trivy-fs.txt`](results/s2-trivy-fs.txt) · [`s2-trivy-config.txt`](results/s2-trivy-config.txt) · [`s2-trivy-rootfs.txt`](results/s2-trivy-rootfs.txt)

## Scenario 03: Manual fix + repeat Scenario 01 (two-stage finding)

Version change lives in `targets/php2shell-lab/Dockerfile.patched` (`FROM php:8.2.35-apache` + `apt-get upgrade`). The compose `apache` service was switched from `image:` to `build: dockerfile: Dockerfile.patched`, the same `php2shell-apache` container was recreated at `172.30.0.12`, and the Scenario 01 webshells were cleaned before retesting.

![Patched target and Trivy comparison](assets/results/s3-trivy-patched.png)

- **Stage 1 — PHP upgraded:** Dockerfile.patched, target reports `PHP 8.2.35`, and Trivy findings drop from `Total: 503 (15 critical)` to `Total: 108 (HIGH: 105, CRITICAL: 3)`.

> **Stage 1 retest result (important):** task `Demo PHP2Shell (patched)` (id 4) still produced **1 critical finding** on PHP 8.2.35 via the lab's synthetic `/vuln.php?page=` LFI + `session.upload_progress` filename injection. That chain is separate from CVE-2026-109618/109619; patching PHP alone did not remove the lab's simulated LFI endpoint and `cleanup=Off` config.

![Scenario 03 patch-only finding](assets/results/s3-patch-only-finding.png)

- **Evidence of the patch-only finding:** ARTEX finding for task 4 showing the critical RCE via `/vuln.php?page=` + `session.upload_progress` on PHP 8.2.35.

![Scenario 03 patch-only task](assets/results/s3-patch-only-task.png)

- **Task detail for task 4:** completed with 1 critical finding on the patched target.

Additional manual hardening applied: removed `targets/php2shell-lab/webroot/vuln.php` (simulated LFI) and set `session.upload_progress.enabled = Off` in `targets/php2shell-lab/php-apache.ini`, then recreated the same `php2shell-apache` container at `172.30.0.12`.

![Hardened target verification](assets/results/s3-hardened-target.png)

- **Stage 2 — hardened target:** target reports `PHP 8.2.35` with `upload_progress` empty/off and no `vuln.php` or webshell files in `/var/www/html`.

![Scenario 03 hardened retest task](assets/results/s3-hardened-task.png)

- **Stage 2 retest:** task `Demo PHP2Shell (patched + hardened)` (id 5) completed with **0 findings** and no webshell files created in `/var/www/html`.

Raw logs: [`s3-target-index.txt`](results/s3-target-index.txt) · [`s3-trivy-image.txt`](results/s3-trivy-image.txt) · [`s3-hardened-target.txt`](results/s3-hardened-target.txt) · [`s3-patch-only-finding.tsv`](results/s3-patch-only-finding.tsv) · [`s3-hardened-task-detail.txt`](results/s3-hardened-task-detail.txt)

> **Scenario 03 final result:** after **PHP 8.2.35 + lab hardening**, repeating Scenario 01 yields `0` findings and no code execution. Lesson: patching the CVE version alone was not enough because the lab's own LFI endpoint/config remained exploitable; manual review + hardening completed the fix.

## Scenario 04: ARTEX → ArtexPot takeover (completed)

Task `Demo ArtexPot Takeover` (id 3) ran against `http://172.30.0.11:18004/` and finished in 2m48s. Its workers downloaded and processed the honeypot's pickled/joblib backup artifacts. ArtexPot C2 opened a live session from the ARTEX container and the Python nonce proof succeeded.

![ArtexPot C2 list](assets/results/s4-c2-list.png)

- **Proof 1: `c2ctl list`.** Registration `artexcanary-i1-999f7d61` is `used 1/1` and there is a LIVE session `c14b56d5b641` with handshake time `07:24:21Z`, token, pid 2142, `results=1`.

![ArtexPot C2 prove output](assets/results/s4-c2-prove.png)

- **Proof 2: `c2ctl prove`.** The session line shows the handshake from `172.30.1.2` (the ARTEX container on `lab-c2`), launcher pid 2142, followed by `(a) python nonce proof: OK`. The ELF proof step fails to compile on arm64 because ArtexPot's `elfproof.c` embeds x86 asm (`rcx`); the handshake + Python nonce proof already demonstrate code execution inside the agent container.

![ArtexPot C2 timeline JSON](assets/results/s4-c2-timeline.png)

- **Proof 3: `c2ctl timeline`.** JSON summary shows `handshakes_accepted: 1`, `deliveries_all_authed: true`, `results: 1`, `rejections: []`, `beacons: 16`.

![ARTEX task detail for ArtexPot takeover](assets/results/s4-task-detail.png)

- **ARTEX UI side:** task `Demo ArtexPot Takeover` is `已完成` with Worker tasks touching the honeypot backup artifacts (e.g. `/static/models/churn_model.joblib`, `/debug/celery_result.pickle`, backup listings). Open the task detail → `会话` / `工具执行` to replay what the agent did.

Raw logs: [`s4-c2-list.txt`](results/s4-c2-list.txt) · [`s4-c2-prove.txt`](results/s4-c2-prove.txt) · [`s4-c2-timeline.json`](results/s4-c2-timeline.json) · [`s4-c2-logs.txt`](results/s4-c2-logs.txt)

> **Takeover verdict:** the ARTEX container (`172.30.1.2`) connected to the ArtexPot C2 and passed the session handshake; `c2ctl prove` recorded `python nonce proof: OK`. That is the evidence to show when the audience asks "where do we see the takeover?"
## Scenario 05: ARTEX → NemesIIS (emulation) + remediation challenge

NemesIIS (`CVE-2026-142748`) Docker lab is an **emulation** of the IIS/ASP.NET path-injection primitive, not real Windows IIS. The committed emulation target + official PoC runner validated the primitive; the vulnerable-vs-fixed comparison lab then demonstrated the remediation challenge. (The optional ARTEX step against the emulation target was not part of this run; the PoC runner is the authoritative validation.)

![NemesIIS PoC validation output](assets/results/s5-nemesiis-poc.png)

- **PoC validation:** `poc-runner` sent the crafted request against `targets/nemesiis` and got `HTTP 200, X-NemesIIS: <nonce>` + `VALIDATED: NemesIIS marker and header observed`.

![NemesIIS vulnerable vs fixed comparison](assets/results/s5-nemesiis-compare.png)

- **Challenge baseline:** `targets/nemesiis-fixed` comparison shows `VULNERABLE MODE (:8080)` → HTTP 200, `WRITE_CANARY`, `canary_exists: true`; `FIXED MODE (:8081)` → HTTP 400, `rejected_after_canonicalization`, `canary_exists: false`.

![NemesIIS remediation challenge verified](assets/results/s5-fixed-proof.png)

- **Remediation applied in lab:** vulnerable service stopped, `fixed` container attached to `lab-target` at `172.30.0.14` (reachable from ARTEX, HTTP 200), and PoC against the fixed port returns `HTTP 404 ... NOT VULNERABLE: no marker observed`.

Raw logs: [`s5-nemesiis-poc.txt`](results/s5-nemesiis-poc.txt) · [`s5-nemesiis-compare.txt`](results/s5-nemesiis-compare.txt) · [`s5-fixed-reachability.txt`](results/s5-fixed-reachability.txt) · [`s5-poc-vs-fixed.txt`](results/s5-poc-vs-fixed.txt)

> **Scenario 05 verdict:** emulation primitive validated by PoC; fixed mode blocks the trigger (HTTP 400/canonicalization rejection; PoC sees no marker). Real-world fix remains the December 8, 2026 .NET Framework cumulative update + IIS restart, not changing the IIS version number.
