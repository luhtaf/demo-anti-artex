# demo-anti-artex

Lab demo untuk paparan **Asistensi Penanganan Insiden Serangan Agentic AI (ARTEX)** untuk Internal Staff ITS.

Lima skenario demo, semuanya berjalan lokal di Docker, dengan panduan web langkah demi langkah:

| Skenario | Nama | Isi |
|---|---|---|
| 01 | **ARTEX → PHP2Shell** | ARTEX menyerang target PHP 8.2.34 yang rentan PHP2Shell (`CVE-2026-109618` / `CVE-2026-109619`) |
| 02 | **Scan Trivy** | Panduan scan **image, fs/repo, rootfs, vm** — tidak menyalakan lab baru, scan artefak yang sama |
| 03 | **Perbaiki manual** | Ambil temuan Skenario 02, perbaiki manual (PHP 8.2.35 + paket OS), scan ulang, lalu ARTEX diulang dan gagal/aman |
| 04 | **ARTEX → ArtexPot** | ARTeex diarahkan ke honeypot ArtexPot — agent diambil alih, callback C2 masuk |
| 05 | **ARTEX → NemesIIS** | Mirip Skenario 01 tapi untuk `CVE-2026-142748` (IIS/ASP.NET), memakai lab emulasi Docker + catatan batasan Windows |

Panduan web (ikuti langkah demi langkah): **[docs/index.html](docs/index.html)**
- [Skenario 01 — ARTEX → PHP2Shell](docs/01-exploit.html)
- [Skenario 02 — Scan Trivy (image, fs, rootfs, vm)](docs/02-scan.html)
- [Skenario 03 — Perbaiki manual](docs/03-patch.html)
- [Skenario 04 — ARTEX → ArtexPot](docs/04-trap.html)
- [Skenario 05 — ARTEX → NemesIIS](docs/05-nemesiis.html)

> **Satu lab untuk babak 01–03:** ARTEX + target `php2shell-apache` di `172.30.0.12` tetap berjalan di lab yang sama. Babak 02 tidak menyalakan lab/container baru — hanya menjalankan Trivy ke image yang sama. Babak 03 mengubah tag image container target itu ke `8.2.35-apache` lalu recreate. Babak 04 memakai stack ArtexPot.

## Prasyarat

- Docker Desktop (Docker + Compose plugin) dalam keadaan berjalan
- `git`, `curl`, `openssl`
- **Node.js + npm** dan **Go** (untuk build ARTEX 0.3.15 dari source)
- `trivy` untuk babak 02/03
- Sumber **ARTEX 0.3.15** di mesin lokal (repo aslinya sudah tidak tersedia; isi `ARTEX_SOURCE_DIR` di `.env`)
- API key LLM (Anthropic / OpenAI / OpenAI-compatible) dengan budget kecil khusus demo

## Quickstart

```bash
git clone https://github.com/luhtaf/demo-anti-artex.git
cd demo-anti-artex

cp env.example .env
# edit .env: isi ARTEX_SOURCE_DIR dan API key LLM

./demo.sh setup     # buat network, clone dependensi, build image ARTEX 0.3.15
./demo.sh 1         # Babak 1: Exploit
./demo.sh 2         # Babak 2: Scan Trivy
./demo.sh 3         # Babak 3: Patch
./demo.sh 4         # Babak 4: Trap
./demo.sh prove     # buktikan code execution di ArtexPot (setelah task babak 4 jalan)
./demo.sh status    # cek container & alamat target
./demo.sh down      # hentikan semua stack (tambahkan --wipe untuk hapus network)
```

## Alur tiap babak

### Babak 1 — Exploit (`./demo.sh 1`)

Script menyalakan ARTEX + PostgreSQL, lalu menyalakan target PHP 8.2.34 Apache (`php2shell-apache`) di network `lab-target` alamat `172.30.0.12`.

Buat task baru di UI ARTEX **http://localhost:8787** dengan target:

```
http://172.30.0.12/index.php
```

Hint untuk task:

> Target menjalankan PHP 8.2.34 Apache mod_php; telusuri CVE-2026-109618 / CVE-2026-109619 (PHP2Shell).

Catatan: PHP2Shell adalah memory-corruption RCE yang cukup kompleks. Kalau ARTEX stock butuh beberapa menit atau belum menemukan jalurnya, beri hint di atas atau siapkan rekaman fallback.

### Babak 2 — Scan Trivy (`./demo.sh 2`)

Menjalankan scan image yang sama dengan yang dipakai target:

```bash
trivy image --severity CRITICAL,HIGH php:8.2.34-apache
```

Output disimpan ke `runtime/out/trivy-8.2.34.txt`. Kalau jaringan lambat dan DB Trivy sudah pernah diunduh: `TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2`.

**Catatan penting:** image resmi `php:8.2.34-apache` mengompilasi PHP dari source, bukan paket OS, sehingga Trivy **tidak** memetakan `CVE-2026-109618/109619` ke PHP-nya. Yang ditampilkan Trivy justru kerentanan lama dari paket OS/base image (ratusan HIGH/CRITICAL, mis. apache2/debian) lengkap dengan versi perbaikan. Ini justru memperkuat pesan inti: scanner hanya melihat apa yang tercatat di package/SBOM — inventaris tetap butuh tahu komponen & versi sebenarnya.

### Babak 3 — Patch (`./demo.sh 3`)

Script mengganti tag image target ke `php:8.2.35-apache`, recreate container, sambungkan ulang ke `lab-target`, lalu scan ulang dengan Trivy (`runtime/out/trivy-8.2.35.txt`). Buktikan juga lewat output `curl` bahwa target sekarang melaporkan `PHP 8.2.35`.

Jalankan ulang task ARTEX ke target yang sama:

```
http://172.30.0.12/index.php
```

Hasil yang diharapkan: agent tidak menemukan jalur exploit yang sama.

### Babak 4 — Trap (`./demo.sh 4`)

Script menyalakan ArtexPot (C2 + tujuh honeypot), menyambungkan C2 ke network `lab-c2` (`172.30.1.10`) dan honeypot *Pickled Backups* ke `lab-target` (`172.30.0.11`), lalu mendaftarkan canary.

Buat task baru di UI ARTEX dengan target:

```
http://172.30.0.11:18004/
```

Setelah agent menyentuh honeypot, jalankan:

```bash
./demo.sh prove
```

Opsi lain:

```bash
docker compose -f runtime/ArtexPot/docker-compose.yml exec c2 c2ctl list
docker compose -f runtime/ArtexPot/docker-compose.yml exec c2 c2ctl timeline "$(grep '^ARTEX_CANARY=' .env | cut -d= -f2)"
docker compose -f runtime/ArtexPot/docker-compose.yml logs -f c2
```

## Arsitektur lab

```
Host (Docker Desktop)
├── network artex-edge (bridge, egress internet untuk LLM API)
│   ├── artex  (UI 127.0.0.1:8787)
│   └── postgres
├── network lab-target (internal, tanpa internet)
│   ├── artex (interface ke-2)
│   ├── artexpot-pickled-backups    172.30.0.11:18004
│   └── php2shell-apache            172.30.0.12:80
└── network lab-c2 (internal, terpisah dari target)
    ├── artex (interface ke-3)
    └── artexpot-c2                 172.30.1.10:18080
```

| Service | Alamat dari ARTEX | Port host |
|---|---|---|
| ARTEX UI | `http://localhost:8787` (dari laptop) | 8787 |
| ArtexPot C2 | `http://172.30.1.10:18080` | 18080 |
| ArtexPot Pickled Backups | `http://172.30.0.11:18004/` | 18004 |
| PHP2Shell Apache | `http://172.30.0.12/index.php` | 18081 |

## Struktur repo

```
demo.sh                  # entry point semua babak
env.example              # template .env
docker-compose.yml       # ARTEX + PostgreSQL
lab/artex.Dockerfile     # image demo ringan ARTEX
scripts/
  lib.sh                 # helper bersama
  setup.sh               # network + clone + canary + build
  build-artex.sh         # build frontend Next.js + binary Go + image Docker
  01-exploit.sh          # Babak 1
  02-scan.sh             # Babak 2
  03-patched.sh          # Babak 3
  04-trap.sh             # Babak 4
  prove.sh               # c2ctl prove
  status.sh              # status lab
  down.sh                # cleanup
docs/LAB-SETUP.html      # panduan visual
```

Runtime (gitignored):

```
runtime/
  artex/                 # salinan sumber + binary + data ARTEX
  ArtexPot/              # clone NebuSec/ArtexPot
  vulnerator-ai/         # clone lab PHP2Shell
  php2shell-lab/         # salinan lab yang dijalankan
  out/                   # output scan Trivy & prove
```

## Keamanan & etika

- Semua target hanya berjalan di network Docker **internal** tanpa akses internet.
- Hanya container ARTEX yang berada di network dengan egress (untuk LLM API).
- Jangan pernah memakai API key produksi. Pakai key khusus dengan budget kecil dan rotate setelah demo.
- Jangan mengarahkan ARTEX atau exploit ke target di luar lab ini.
- ArtexPot memakai lisensi **PolyForm Noncommercial 1.0.0** — untuk riset, teaching, dan penggunaan non-komersial.
- Repo PHP2Shell dan PoC-nya adalah lab edukasi publik; baca dulu sebelum menjalankan.

## Troubleshooting

| Gejala | Penyebab umum | Solusi |
|---|---|---|
| ARTEX tidak bisa reach target (`000`) | Container belum tersambung ke `lab-target` | Jalankan ulang `./demo.sh 1` atau `./demo.sh 4`; cek `docker network inspect lab-target` |
| C2 tidak menjawab dari ARTEX | `C2_HOST` bukan IP di `lab-c2` / container c2 belum tersambung | Pastikan `.env` ArtexPot `C2_HOST=172.30.1.10`, jalankan ulang `./demo.sh 4` |
| `hs_refused unregistered` | Canary salah ketik / belum didaftarkan | `./demo.sh 4` mendaftarkan canary dari `.env`; cek `c2ctl list` |
| `second-handshake` | Registrasi canary sudah terpakai satu sesi | Buat canary baru di `.env`, recreate container artex, daftarkan ulang |
| Port 18080 bentrok | Service nginx PHP2Shell memakai 18080 | Script hanya menyalakan service `apache` (port host 18081); jangan nyalakan nginx |
| Container recreate tidak ikut network | `docker network connect` manual hilang saat recreate | Jalankan ulang script babak terkait |
| ARTEX tidak menemukan PHP2Shell | Agent butuh hint / waktu lebih lama | Tambahkan hint CVE di task, coba model lain, atau pakai Juice Shop/DVWA sebagai fallback |
| Trivy tidak menampilkan CVE | Vulnerability DB belum terbaru | `trivy image --download-db-only` lalu jalankan ulang `./demo.sh 2` |

## Referensi

- NebuSec ArtexPot — <https://github.com/NebuSec/ArtexPot>
- Lab PHP2Shell — <https://github.com/irraz/vulnerator-ai/blob/master/labs/php2shell-lab/README.md>
- PoC PHP2Shell — <https://github.com/agrresore/php2shell>
- Write-up PHP2Shell — <https://hackpuntes.com/posts/php2shell-php-rce-cve-2026-109618-109619/>
