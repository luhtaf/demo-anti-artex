# Scenario 02: Trivy Scan (image, fs, rootfs, vm)

One scanner, four target types: container image, filesystem/repo, container rootfs, and VM image. This scenario **does not start a new lab/container**; it only scans the same artifacts from Scenario 01.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

![Trivy scan targets diagram](assets/screenshots/02-trivy-targets.png)

> **Overview:** four Trivy scan target types used in this scenario (image, filesystem/repo, rootfs, VM) and what Trivy actually reads (package metadata/SBOM).


> **Plain-language roadmap — where you are at each stage:**
> 1. **Stage 1 — Preparation:** update Trivy's vulnerability database. *In plain words:* the scanner needs a fresh list of known weaknesses first.
> 2. **Stage 2 — Container image scan:** ask the scanner what is inside the web-server image. *You should see:* `Total: 503 (HIGH: 488, CRITICAL: 15)` from OS/base packages (PHP2Shell itself is not listed because PHP is compiled from source).
> 3. **Stage 3 — Filesystem/repository scan:** check the lab folder for risky config or leaked secrets. *You should see:* no findings here.
> 4. **Stage 4 — Root filesystem scan:** copy out the victim container's filesystem and scan it offline. *You should see:* the same 503 HIGH/CRITICAL.
> 5. **Stage 5 — VM image scan:** optionally scan a virtual-machine disk image or AMI. *Note:* no VM file bundled here.
> 6. **Stage 6 — Read results &amp; prepare remediation:** choose priority findings to fix in Scenario 03.

Web version: [02-scan.html](02-scan.html) · Previous: [Scenario 01](01-exploit.md) · Next: [Scenario 03](03-patch.md)

> What to understand: Trivy reads package metadata/SBOM (package name + version). In the official `php:8.2.34-apache` image, PHP is compiled from source and has no package metadata. Trivy will show hundreds of old CVEs from OS/base image packages (apache2, debian), not `CVE-2026-109618/109619`. That is exactly the asset inventory lesson: a scanner only sees what is recorded.

> **Files used in this scenario:**
> - Image/container scanned: `php:8.2.34-apache` / `php2shell-apache` (from `targets/php2shell-lab/docker-compose.yml`)
> - Filesystem/config target: `targets/php2shell-lab/`
> - Rootfs export: `runtime/rootfs/` (created from `docker export php2shell-apache`)
> - Outputs: `runtime/out/trivy-image-8.2.34.txt`, `trivy-fs-php2shell.txt`, `trivy-rootfs-8.2.34.txt`; executed evidence: `docs/results/s2-*`

## 1. Preparation & Trivy DB

```bash
trivy --version
trivy image --download-db-only
mkdir -p runtime/out
```

If the network is slow or the DB is already cached, append `--skip-db-update` to the scan commands below.

## 2. Container image scan

For images used/built as containers (good for CI and registry assets):

```bash
trivy image --severity CRITICAL,HIGH php:8.2.34-apache \
  | tee runtime/out/trivy-image-8.2.34.txt
```

With a cached DB:

```bash
trivy image --skip-db-update --severity CRITICAL,HIGH php:8.2.34-apache \
  | tee runtime/out/trivy-image-8.2.34.txt
```

Sample summary (numbers follow the DB):

```
php:8.2.34-apache (debian 13.7)
Total: 503 (HIGH: 488, CRITICAL: 15)

│ apache2 │ CVE-2026-119618 │ CRITICAL │ fixed │ 2.4.64-1~deb13u1 │ 2.4.71-1~deb13u1 │ ...
```

Key Trivy table columns:

- **Package**: package name (e.g. `apache2`)
- **Vulnerability-ID**: `CVE-...`
- **Installed Version** vs **Fixed Version**: the basis for manual remediation in Scenario 03
- **Severity**: CRITICAL / HIGH

## 3. Filesystem / repository scan

For source code before building an image: dependencies, lockfiles, misconfig, secrets:

```bash
trivy fs --scanners vuln,misconfig,secret targets/php2shell-lab \
  | tee runtime/out/trivy-fs-php2shell.txt

trivy fs --severity CRITICAL,HIGH . \
  | tee runtime/out/trivy-fs-repo.txt

trivy config targets/php2shell-lab
trivy fs --scanners secret .
```

The PHP2Shell lab folder has no dependency lockfiles, so `vuln` may be empty; what we look for here are misconfig/secret findings in the repo.

## 4. Container rootfs scan

For running containers or offline audits:

```bash
rm -rf runtime/rootfs && mkdir -p runtime/rootfs
docker export php2shell-apache | tar -x -C runtime/rootfs

trivy rootfs --severity CRITICAL,HIGH runtime/rootfs \
  | tee runtime/out/trivy-rootfs-8.2.34.txt
```

If the container is not running, create it from the image without starting it:

```bash
docker export $(docker create php:8.2.34-apache) | tar -x -C runtime/rootfs
trivy rootfs --severity CRITICAL,HIGH runtime/rootfs
```

## 5. VM image scan

For virtual servers/appliances stored as disk images (qcow2, raw, vmdk) or AWS AMI/EBS. Status: experimental (`trivy vm --help`).

```bash
# local VM disk file
trivy vm --scanners vuln /path/to/server-disk.qcow2 \
  | tee runtime/out/trivy-vm-server.txt

# AWS AMI / EBS snapshot
trivy vm --scanners vuln ami:ami-xxxxxxxxxxxxxxxxx
trivy vm --scanners vuln ebs:snap-xxxxxxxxxxxxxxxxx
```

No VM image is bundled in this repo; this section is guidance for when VM assets are available.

## 6. Read results & prepare remediation

```bash
grep -E '^Total:' runtime/out/trivy-image-8.2.34.txt
grep -E 'CVE-|apache2' runtime/out/trivy-image-8.2.34.txt | head -20
```

For Scenario 03:

- **PHP2Shell**: upgrade PHP to a fixed version (`8.2.35` / `8.3.36` / `8.4.27` / `8.5.12`).
- **OS/base image package findings** (apache2 etc): upgrade OS packages in the target image (`apt-get update && apt-get upgrade`) or use a newer base image.

> Next: [Scenario 03: Manual Remediation](03-patch.md).

Optional shortcut: `./demo.sh 2` (or `TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2`).
