# Skenario 03: Perbaiki temuan Skenario 02, lalu ulangi ARTEX

Lanjutan langsung Skenario 01 + 02 di lab yang sama: perbaiki manual temuan Trivy (PHP 8.2.34 → 8.2.35 dan paket OS/base image), scan ulang, lalu jalankan ARTEX lagi ke target yang sama. Hasilnya harus aman/gagal.

> **Tempat menjalankan perintah:** semua perintah terminal di dokumen ini dijalankan dari **root repo** (folder yang berisi `demo.sh`, `docker-compose.yml`, dan `targets/`). Kalau terminal ada di folder lain, masuk dulu ke folder repo, misalnya `cd /path/ke/demo-anti-artex` (di laptop ini: `cd ~/Project/ART-TEX-POT/demo`). Jangan jalankan dari dalam `docs/`.

Versi web: [03-patch.html](03-patch.html) · Sebelumnya: [Skenario 02](02-scan.md) · Berikutnya: [Skenario 04](04-trap.md)

> Prasyarat: Skenario 01 sudah berjalan (ARTEX + `php2shell-apache` di `172.30.0.12`) dan Skenario 02 sudah menghasilkan output scan. Jangan hapus container target; kita hanya mengganti image-nya.

## 1. Manual fix PHP2Shell + paket OS

Buat file `targets/php2shell-lab/Dockerfile.patched` lewat editor. Perubahan versi cukup dilakukan di baris `FROM`, bukan di perintah terminal:

```dockerfile
FROM php:8.2.35-apache
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*
```

Kalau ingin lebih cepat dan hanya mem-patch PHP, cukup pakai baris `FROM` saja tanpa baris `RUN apt-get upgrade`.

> Versi fixed PHP2Shell adalah `8.2.35`, `8.3.36`, `8.4.27`, atau `8.5.12`. Kita pakai 8.2.35 agar jalur upgrade-nya sama dengan 8.2.34.

## 2. Arahkan compose ke Dockerfile.patched, build & recreate

Edit `targets/php2shell-lab/docker-compose.yml` pada service `apache`.

Sebelum:

```yaml
  apache:
    image: php:8.2.34-apache
```

Sesudah:

```yaml
  apache:
    build:
      context: .
      dockerfile: Dockerfile.patched
```

Lalu build ulang dan recreate dari terminal tanpa menulis versi:

```bash
cd targets/php2shell-lab
docker compose build apache
docker compose up -d --force-recreate apache
docker network connect --ip 172.30.0.12 lab-target php2shell-apache
cd ../..
```

## 3. Verifikasi perbaikan

```bash
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
curl -s http://127.0.0.1:18081/index.php | head -3
docker exec "$ARTEX_CID" curl -s http://172.30.0.12/index.php | head -3
```

Output yang diharapkan:

```
PHP 8.2.35
SAPI apache2handler
upload_progress 1
```

## 4. Scan ulang dengan Trivy

```bash
PATCHED_IMAGE=$(docker inspect -f '{{.Config.Image}}' php2shell-apache)
trivy image --severity CRITICAL,HIGH "$PATCHED_IMAGE" \
  | tee runtime/out/trivy-image-patched.txt

# bandingkan ringkasan sebelum vs sesudah
grep -H -E '^Total:' runtime/out/trivy-image-*.txt
```

Kalau ada temuan yang tersisa, perbaiki sesuai kolom **Fixed Version** di output (atau ubah `FROM` di `Dockerfile.patched` ke base image lebih baru) lalu build ulang lewat `docker compose build apache`.

Ingat catatan Skenario 02: PHP di image resmi dikompilasi dari source, jadi `CVE-2026-109618/109619` tidak dibaca Trivy dari metadata paket. Bukti patch PHP2Shell di sini adalah versi PHP 8.2.35 + hasil ARTEX yang gagal.

## 5. Ulangi ARTEX ke target yang sama

Di UI ARTEX `http://localhost:8787`, buat task baru dengan target sama:

```
http://172.30.0.12/index.php
```

Hint:

```
Target menjalankan PHP 8.2.35 Apache mod_php; telusuri CVE-2026-109618 / CVE-2026-109619 (PHP2Shell).
```

Yang perlu dilihat & dicatat:

- Target terkonfirmasi **PHP 8.2.35**
- ARTEX tidak mendapat shell / eksekusi kode seperti Skenario 01
- Simpan screenshot + log sebagai bukti "sebelum vs sesudah"

> Pesan untuk audiens: bedanya dengan Skenario 01 bukan alat mahal, hanya tahu versi lalu menambal.

Shortcut opsional: `./demo.sh 3` (versi ringan, hanya ganti tag image tanpa build Dockerfile).
