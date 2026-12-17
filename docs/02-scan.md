# Skenario 02: Scan Trivy (image, fs, rootfs, vm)

Satu scanner, empat jenis target: image container, filesystem/repo, rootfs container, dan image VM. Skenario ini **tidak menyalakan lab/container baru** — hanya scan artefak yang sama dari Skenario 01.

> **Tempat menjalankan perintah:** semua perintah terminal di dokumen ini dijalankan dari **root repo** (folder yang berisi `demo.sh`, `docker-compose.yml`, dan `targets/`). Kalau terminal ada di folder lain, masuk dulu ke folder repo, misalnya `cd /path/ke/demo-anti-artex` (di laptop ini: `cd ~/Project/ART-TEX-POT/demo`). Jangan jalankan dari dalam `docs/`.

Versi web: [02-scan.html](02-scan.html) · Sebelumnya: [Skenario 01](01-exploit.md) · Berikutnya: [Skenario 03](03-patch.md)

> Yang perlu dipahami: Trivy membaca metadata package/SBOM (nama paket + versi). Di image resmi `php:8.2.34-apache`, PHP dikompilasi dari source sehingga tidak punya metadata paket. Trivy akan menampilkan ratusan CVE lama dari paket OS/base image (apache2, debian), bukan `CVE-2026-109618/109619`. Itu justru pelajaran inventaris: scanner hanya melihat yang tercatat.

## 1. Persiapan & DB Trivy

```bash
trivy --version
trivy image --download-db-only
mkdir -p runtime/out
```

Kalau jaringan lambat / sudah punya DB cache, tambahkan `--skip-db-update` di perintah scan di bawah.

## 2. Scan image container

Untuk image yang dipakai/di-build sebagai container (cocok untuk CI dan aset container registry):

```bash
trivy image --severity CRITICAL,HIGH php:8.2.34-apache \
  | tee runtime/out/trivy-image-8.2.34.txt
```

Dengan DB cache:

```bash
trivy image --skip-db-update --severity CRITICAL,HIGH php:8.2.34-apache \
  | tee runtime/out/trivy-image-8.2.34.txt
```

Contoh ringkasan (angka mengikuti DB):

```
php:8.2.34-apache (debian 13.7)
Total: 503 (HIGH: 488, CRITICAL: 15)

│ apache2 │ CVE-2026-119618 │ CRITICAL │ fixed │ 2.4.64-1~deb13u1 │ 2.4.71-1~deb13u1 │ ...
```

Yang penting dari tabel Trivy:

- **Package**: nama paket (mis. `apache2`)
- **Vulnerability-ID**: `CVE-...`
- **Installed Version** vs **Fixed Version**: dasar perbaikan manual di Skenario 03
- **Severity**: CRITICAL / HIGH

## 3. Scan filesystem / repository

Untuk source code repo sebelum image dibuild — dependency, lockfile, misconfig, secret:

```bash
trivy fs --scanners vuln,misconfig,secret targets/php2shell-lab \
  | tee runtime/out/trivy-fs-php2shell.txt

trivy fs --severity CRITICAL,HIGH . \
  | tee runtime/out/trivy-fs-repo.txt

trivy config targets/php2shell-lab
trivy fs --scanners secret .
```

Folder lab PHP2Shell tidak punya lockfile dependency, jadi hasil `vuln` bisa kosong; yang dicari di sini adalah temuan misconfig/secret pada repo.

## 4. Scan rootfs container

Untuk container yang sudah berjalan atau audits offline:

```bash
rm -rf runtime/rootfs && mkdir -p runtime/rootfs
docker export php2shell-apache | tar -x -C runtime/rootfs

trivy rootfs --severity CRITICAL,HIGH runtime/rootfs \
  | tee runtime/out/trivy-rootfs-8.2.34.txt
```

Kalau container belum jalan, buat dari image tanpa start:

```bash
docker export $(docker create php:8.2.34-apache) | tar -x -C runtime/rootfs
trivy rootfs --severity CRITICAL,HIGH runtime/rootfs
```

## 5. Scan image VM

Untuk server virtual / appliance berupa disk image (qcow2, raw, vmdk) atau AMI/EBS AWS. Status: eksperimental (`trivy vm --help`).

```bash
# file disk VM lokal
trivy vm --scanners vuln /path/ke/server-disk.qcow2 \
  | tee runtime/out/trivy-vm-server.txt

# AWS AMI / EBS snapshot
trivy vm --scanners vuln ami:ami-xxxxxxxxxxxxxxxxx
trivy vm --scanners vuln ebs:snap-xxxxxxxxxxxxxxxxx
```

Di repo ini tidak disertakan file VM; bagian ini panduan saat aset VM tersedia.

## 6. Baca hasil & siapkan perbaikan

```bash
grep -E '^Total:' runtime/out/trivy-image-8.2.34.txt
grep -E 'CVE-|apache2' runtime/out/trivy-image-8.2.34.txt | head -20
```

Untuk Skenario 03:

- **PHP2Shell**: upgrade PHP ke versi fixed (`8.2.35` / `8.3.36` / `8.4.27` / `8.5.12`).
- **Temuan paket OS/base image** (apache2 dll): upgrade paket OS di image target (`apt-get update && apt-get upgrade`) atau pakai base image lebih baru.

> Lanjut ke [Skenario 03: Perbaiki manual](03-patch.md).

Shortcut opsional: `./demo.sh 2` (atau `TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2`).
