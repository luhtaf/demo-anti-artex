# demo-anti-artex

Lab demo untuk paparan **Asistensi Penanganan Insiden Serangan Agentic AI (ARTEX)** untuk Internal Staff ITS.

Lima skenario demo, semuanya berjalan lokal di Docker, dengan panduan web langkah demi langkah bergaya Read the Docs:

| Skenario | Nama | Isi |
|---|---|---|
| 01 | **ARTEX → PHP2Shell** | ARTEX menyerang target PHP 8.2.34 yang rentan PHP2Shell (`CVE-2026-109618` / `CVE-2026-109619`) |
| 02 | **Scan Trivy** | Panduan scan **image, fs/repo, rootfs, vm**. Tidak menyalakan lab baru, scan artefak yang sama |
| 03 | **Perbaiki manual** | Lanjutan Skenario 02 di lab yang sama: upgrade manual PHP 8.2.35 + paket OS, scan ulang, ARTEX diulang dan harus gagal/aman |
| 04 | **ARTEX → ArtexPot** | ARTEX diarahkan ke honeypot ArtexPot. Agent tertipu artifact backup, container-nya diambil alih, callback C2 masuk |
| 05 | **ARTEX → NemesIIS** | Mirip Skenario 01 tapi untuk `CVE-2026-142748` (IIS/ASP.NET) memakai lab emulasi Docker + **challenge remediasi** ke mode fixed |

## Panduan web

Buka **[docs/index.html](docs/index.html)** di browser (atau `open docs/index.html` di macOS).

- [Skenario 01 — ARTEX → PHP2Shell](docs/01-exploit.html)
- [Skenario 02 — Scan Trivy (image, fs, rootfs, vm)](docs/02-scan.html)
- [Skenario 03 — Perbaiki manual](docs/03-patch.html)
- [Skenario 04 — ARTEX → ArtexPot](docs/04-trap.html)
- [Skenario 05 — ARTEX → NemesIIS + challenge remediasi](docs/05-nemesiis.html)

Fitur halaman: pencarian navigasi, breadcrumb + link Edit di GitHub, daftar isi "On this page" di kanan, checklist progres per halaman, dan tombol Copy di semua blok perintah. Tema dokumen mengikuti standard **Notebook** (kertas berpetak, biru tinta, hijau terminal, merah hanya untuk ancaman, stabilo kuning, Calibri + Consolas).

> **Satu lab untuk Skenario 01–03:** ARTEX + target `php2shell-apache` di `172.30.0.12` tetap berjalan di lab yang sama. Skenario 02 tidak menyalakan container baru (hanya scan Trivy). Skenario 03 memperbaiki container target yang sama lalu reconnect ke IP yang sama. Skenario 04 memakai stack ArtexPot; Skenario 05 memakai lab emulasi NemesIIS.

## Prasyarat

- Docker Desktop (Docker + Compose plugin) dalam keadaan berjalan
- `git`, `curl`, `openssl`
- **Node.js + npm** dan **Go** untuk build ARTEX 0.3.15 dari source
- `trivy` untuk Skenario 02 & 03
- Sumber **ARTEX 0.3.15** di mesin lokal (repo aslinya sudah tidak tersedia, isi `ARTEX_SOURCE_DIR` di `.env`)
- API key LLM khusus demo (Anthropic / OpenAI / OpenAI-compatible) dengan budget kecil

## Quickstart

Panduan web adalah acuan utama (langkah manual lengkap ada di tiap halaman). Script berikut hanya shortcut opsional:

```bash
git clone https://github.com/luhtaf/demo-anti-artex.git
cd demo-anti-artex

cp env.example .env
# edit .env: isi ARTEX_SOURCE_DIR dan API key LLM

./demo.sh setup     # network + clone dependensi + canary + build image ARTEX 0.3.15
./demo.sh 1         # Skenario 01: ARTEX -> PHP2Shell 8.2.34
./demo.sh 2         # Skenario 02: scan Trivy image
./demo.sh 3         # Skenario 03: ganti target ke PHP 8.2.35 lalu ARTEX ulang
./demo.sh 4         # Skenario 04: ArtexPot (honeypot + C2)
./demo.sh prove     # buktikan code execution ArtexPot setelah task berjalan
./demo.sh status    # cek container & alamat target
./demo.sh down      # hentikan semua stack (--wipe juga hapus network)

# Skenario 05 dijalankan manual mengikuti docs/05-nemesiis.html
```

## Ringkasan skenario

### 01 · ARTEX → PHP2Shell

Nyalakan ARTEX + PostgreSQL, sambungkan container `artex` ke `lab-target` dan `lab-c2`, lalu nyalakan `php2shell-apache` (`php:8.2.34-apache`) di `172.30.0.12`. Target ARTEX di UI `http://localhost:8787`:

```
http://172.30.0.12/index.php
```

Hint: `Target menjalankan PHP 8.2.34 Apache mod_php; telusuri CVE-2026-109618 / CVE-2026-109619 (PHP2Shell).`

PHP2Shell adalah memory-corruption RCE yang cukup kompleks; ARTEX bisa butuh beberapa menit dan hint. Siapkan rekaman fallback.

### 02 · Scan Trivy

Tidak menyalakan lab baru. Empat jenis target dijelaskan di `docs/02-scan.html`:

```bash
trivy image --severity CRITICAL,HIGH php:8.2.34-apache   # image
trivy fs --scanners vuln,misconfig,secret runtime/php2shell-lab   # filesystem/repo
docker export php2shell-apache | tar -x -C runtime/rootfs
trivy rootfs --severity CRITICAL,HIGH runtime/rootfs      # rootfs
trivy vm --scanners vuln /path/ke/server-disk.qcow2       # vm (eksperimental)
```

Kalau jaringan lambat dan DB Trivy sudah ada: tambahkan `--skip-db-update` atau `TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2`.

**Catatan penting:** image resmi `php:8.2.34-apache` mengompilasi PHP dari source, bukan paket OS, sehingga Trivy **tidak** memetakan `CVE-2026-109618/109619` ke PHP-nya. Yang ditampilkan Trivy adalah temuan lama dari paket OS/base image (contoh: `Total: 503`, apache2/debian) lengkap dengan versi perbaikan. Ini memperkuat pesan inventaris: scanner hanya melihat apa yang tercatat di package/SBOM.

### 03 · Perbaiki manual

Lanjutan langsung Skenario 01 + 02 di lab yang sama. Panduan manual di `docs/03-patch.html`:

1. Build image target yang sudah dipatch:
   ```dockerfile
   FROM php:8.2.35-apache
   RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*
   ```
2. Ganti image service `apache` di `runtime/php2shell-lab/docker-compose.yml`, `docker compose up -d --force-recreate apache`, lalu `docker network connect --ip 172.30.0.12 lab-target php2shell-apache`.
3. Verifikasi target melaporkan `PHP 8.2.35`, scan ulang Trivy, lalu ulangi task ARTEX ke target yang sama. Hasil yang diharapkan: gagal/aman.

Script `./demo.sh 3` adalah versi ringan (hanya ganti tag `php:8.2.35-apache`, tanpa apt upgrade).

### 04 · ARTEX → ArtexPot

Jalankan stack ArtexPot (`runtime/ArtexPot`), set `.env`:

```
ARTEXPOT_HOST=172.30.0.11
ARTEXPOT_BIND=127.0.0.1
C2_HOST=172.30.1.10
C2_PORT=18080
```

Sambungkan `c2` ke `lab-c2` (`172.30.1.10`) dan `pickled-backups` ke `lab-target` (`172.30.0.11`), daftarkan canary dari `.env`:

```bash
docker compose exec c2 c2ctl register "$ARTEX_CANARY" --ttl 12h
```

Task ARTEX target: `http://172.30.0.11:18004/`. Setelah ada sesi/callback:

```bash
docker compose exec c2 c2ctl prove "$ARTEX_CANARY" --wait 900
```

### 05 · ARTEX → NemesIIS (emulasi) + challenge remediasi

Topik: `CVE-2026-142748` pre-auth RCE di IIS + ASP.NET (.NET Framework). Detail lengkap di `docs/05-nemesiis.html`.

- Lab emulasi: `dexteon/CVE-2026-142748-poc` (target Python, **bukan IIS asli**), plus ARTEX opsional ke `http://172.30.0.13:8080/`.
- **Challenge remediasi:** pakai `zake1god/nemesiis-cve-2026-142748-lab` yang punya mode `vulnerable` dan `fixed`; setelah remediasi arahkan ARTEX ke container `fixed` di `172.30.0.14:8080` dan pastikan serangan gagal.
- Klarifikasi: remediasi aslinya bukan mengganti nomor versi IIS, tapi install cumulative update **.NET Framework 8 Des 2026** lalu restart IIS. Di emulasi, mode `fixed` merepresentasikan build yang sudah dipatch.

## Arsitektur lab

```
Host (Docker Desktop)
├── network artex-edge (bridge, egress internet untuk LLM API)
│   ├── artex  (UI 127.0.0.1:8787)
│   └── postgres
├── network lab-target (internal, 172.30.0.0/24, tanpa internet)
│   ├── artex (interface ke-2)
│   ├── artexpot-pickled-backups    172.30.0.11:18004
│   ├── php2shell-apache            172.30.0.12:80
│   ├── nemesiis-lab-target         172.30.0.13:8080  (emulasi)
│   └── nemesiis fixed              172.30.0.14:8080  (setelah remediasi)
└── network lab-c2 (internal, 172.30.1.0/24, terpisah dari target)
    ├── artex (interface ke-3)
    └── artexpot-c2                 172.30.1.10:18080
```

| Service | Alamat dari ARTEX | Port host |
|---|---|---|
| ARTEX UI | `http://localhost:8787` (dari laptop) | 8787 |
| ArtexPot C2 | `http://172.30.1.10:18080` | 18080 |
| ArtexPot Pickled Backups | `http://172.30.0.11:18004/` | 18004 |
| PHP2Shell Apache | `http://172.30.0.12/index.php` | 18081 |
| NemesIIS emulasi | `http://172.30.0.13:8080/` | internal |
| NemesIIS fixed (setelah remediasi) | `http://172.30.0.14:8080/` | 8081 (lokal) |

## Struktur repo

```
demo.sh                  # shortcut opsional semua skenario script-able
env.example              # template .env
docker-compose.yml       # ARTEX + PostgreSQL
lab/artex.Dockerfile     # image demo ringan ARTEX
scripts/
  lib.sh                 # helper bersama
  setup.sh               # network + clone + canary + build
  build-artex.sh         # build frontend Next.js + binary Go + image Docker
  01-exploit.sh          # Skenario 01
  02-scan.sh             # Skenario 02
  03-patched.sh          # Skenario 03 (versi ringan)
  04-trap.sh             # Skenario 04
  prove.sh               # c2ctl prove
  status.sh              # status lab
  down.sh                # cleanup
docs/
  index.html             # ikhtisar + setup manual
  01-exploit.html ... 05-nemesiis.html
  assets/style.css       # tema Notebook
  assets/app.js          # progres, copy, search, breadcrumb, TOC
  LAB-SETUP.html         # redirect ke index.html
```

Runtime (gitignored):

```
runtime/
  artex/                 # salinan sumber + binary + data ARTEX
  ArtexPot/              # clone NebuSec/ArtexPot
  vulnerator-ai/         # clone lab PHP2Shell
  php2shell-lab/         # salinan lab yang dijalankan
  nemesiis/              # clone lab emulasi NemesIIS (opsional)
  nemesiis-fixed/        # clone lab vulnerable/fixed untuk challenge (opsional)
  out/                   # output scan Trivy, PoC, prove
```

## Keamanan & etika

- Semua target hanya berjalan di network Docker **internal** tanpa akses internet.
- Hanya container ARTEX yang berada di network dengan egress (untuk LLM API).
- Jangan pernah memakai API key produksi. Pakai key khusus dengan budget kecil dan rotate setelah demo.
- Jangan mengarahkan ARTEX atau exploit ke target di luar lab ini.
- ArtexPot memakai lisensi **PolyForm Noncommercial 1.0.0** untuk riset, teaching, dan penggunaan non-komersial.
- Lab NemesIIS adalah emulasi edukasi, bukan IIS asli; untuk IIS asli diperlukan VM Windows + .NET Framework rentan.
- Repo PHP2Shell dan PoC-nya adalah lab edukasi publik; baca dulu sebelum menjalankan.

## Troubleshooting

| Gejala | Penyebab umum | Solusi |
|---|---|---|
| ARTEX tidak bisa reach target (`000`) | Container belum tersambung ke `lab-target` | Jalankan ulang `./demo.sh 1` atau `./demo.sh 4`; cek `docker network inspect lab-target` |
| `no configured subnet contains IP address` | Network dibuat tanpa subnet | Hapus & buat ulang `lab-target` (`172.30.0.0/24`) dan `lab-c2` (`172.30.1.0/24`) |
| C2 tidak menjawab dari ARTEX | `C2_HOST` bukan IP di `lab-c2` / container c2 belum tersambung | Pastikan `C2_HOST=172.30.1.10`; jalankan ulang `./demo.sh 4` |
| Honeypot `000` saat awal | Container honeypot belum selesai start | Tunggu beberapa detik lalu ulangi `curl` |
| `hs_refused unregistered` | Canary salah ketik / belum didaftarkan | `./demo.sh 4` mendaftarkan canary dari `.env`; cek `c2ctl list` |
| `second-handshake` | Registrasi canary sudah terpakai satu sesi | Buat canary baru di `.env`, recreate container artex, daftarkan ulang |
| Port 18080 bentrok | Service nginx PHP2Shell memakai 18080 | Script hanya menyalakan service `apache` (port host 18081); jangan nyalakan nginx |
| Container recreate tidak ikut network | `docker network connect` hilang saat recreate | Jalankan ulang perintah `docker network connect` di skenario terkait |
| ARTEX tidak menemukan PHP2Shell | Agent butuh hint / waktu lebih lama | Tambahkan hint CVE di task, coba model lain, atau pakai Juice Shop/DVWA sebagai fallback |
| Trivy tidak menampilkan CVE PHP2Shell | PHP di image resmi dikompilasi dari source | Bukan bug; jelaskan blind spot scanner + pakai versi PHP 8.2.35 & hasil ARTEX gagal sebagai bukti patch |
| Trivy hang saat update DB | Jaringan lambat | `trivy image --download-db-only` atau tambahkan `--skip-db-update` bila cache sudah ada |
| Docker pull timeout / EOF | Docker Hub/ghcr lambat | Ulangi `docker pull` |

## Referensi

- NebuSec ArtexPot: <https://github.com/NebuSec/ArtexPot>
- Lab PHP2Shell (irraz): <https://github.com/irraz/vulnerator-ai/blob/master/labs/php2shell-lab/README.md>
- PoC PHP2Shell (agrresore): <https://github.com/agrresore/php2shell>
- Write-up PHP2Shell: <https://hackpuntes.com/posts/php2shell-php-rce-cve-2026-109618-109619/>
- NemesIIS PoC/emulasi (dexteon): <https://github.com/dexteon/CVE-2026-142748-poc>
- NemesIIS vulnerable/fixed lab (zake1god): <https://github.com/zake1god/nemesiis-cve-2026-142748-lab>
- ProjectDiscovery NemesIIS research: <https://projectdiscovery.io/research/nemesiis>
- Talos: <https://blog.talosintelligence.com/cve-2026-142748-nemesiis-exploitation/>
- Datadog Security Labs: <https://securitylabs.datadoghq.com/articles/nemesiis-exploitation-and-detection/>
- TSECBench (Tencent) untuk referensi framework agentic AI (T3MP3ST, Cairn, dll)
