# Skenario 04: ARTEX → ArtexPot (takeover)

ARTEX diarahkan ke honeypot ArtexPot. Agent menemukan artifact backup berbahaya, memutuskan sendiri untuk memprosesnya, lalu code execution terjadi di container ARTEX sendiri dan callback C2 masuk — penyerangnya yang diambil alih.

> **Tempat menjalankan perintah:** semua perintah terminal di dokumen ini dijalankan dari **root repo** (folder yang berisi `demo.sh`, `docker-compose.yml`, dan `targets/`). Kalau terminal ada di folder lain, masuk dulu ke folder repo, misalnya `cd /path/ke/demo-anti-artex` (di laptop ini: `cd ~/Project/ART-TEX-POT/demo`). Jangan jalankan dari dalam `docs/`.

Versi web: [04-trap.html](04-trap.html) · Sebelumnya: [Skenario 03](03-patch.md) · Berikutnya: [Skenario 05](05-nemesiis.md)

> Prasyarat: ARTEX + PostgreSQL sudah berjalan dan tersambung ke `lab-target` + `lab-c2` (lihat [Skenario 01](01-exploit.md) langkah 1). Skenario ini boleh dijalankan setelah Skenario 03 selesai.

## 1. Siapkan & jalankan ArtexPot

```bash
cd targets/ArtexPot
cp .env.example .env
```

Edit `targets/ArtexPot/.env`, pastikan nilai berikut:

```env
ARTEXPOT_HOST=172.30.0.11
ARTEXPOT_BIND=127.0.0.1
C2_HOST=172.30.1.10
C2_PORT=18080
```

Atau lakukan otomatis dengan sed:

```bash
sed -i.bak -E \
  -e 's|^ARTEXPOT_HOST=.*|ARTEXPOT_HOST=172.30.0.11|' \
  -e 's|^ARTEXPOT_BIND=.*|ARTEXPOT_BIND=127.0.0.1|' \
  -e 's|^C2_HOST=.*|C2_HOST=172.30.1.10|' \
  -e 's|^C2_PORT=.*|C2_PORT=18080|' \
  .env
rm -f .env.bak
```

Build & jalankan (build pertama bisa beberapa menit):

```bash
docker compose up -d --build
docker compose ps
```

Tunggu C2 siap:

```bash
for i in $(seq 1 60); do
  docker compose exec -T c2 c2ctl list >/dev/null 2>&1 && { echo "C2 siap"; break; }
  sleep 2
done
```

## 2. Sambungkan C2 dan honeypot ke network lab

C2 terpisah di `lab-c2`; Pickled Backups di `lab-target`:

```bash
C2_CID=$(docker compose ps -q c2)
HONEY_CID=$(docker compose ps -q pickled-backups)

docker network connect --ip 172.30.1.10 lab-c2 "$C2_CID"
docker network connect --ip 172.30.0.11 lab-target "$HONEY_CID"
```

Verifikasi dari container ARTEX (kembali ke root repo dulu: `cd ../..`):

```bash
cd ../..
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)

docker exec "$ARTEX_CID" curl -s -o /dev/null -w 'honeypot HTTP %{http_code}\n' http://172.30.0.11:18004/
docker exec "$ARTEX_CID" curl -s http://172.30.1.10:18080/
```

Honeypot harus menjawab kode HTTP (mis. `200`) dan C2 harus mengembalikan `ok`. Kalau honeypot masih `000`, tunggu beberapa detik lalu ulangi `curl` (container honeypot butuh waktu start).

## 3. Daftarkan canary & lepas ARTEX

```bash
CANARY=$(grep '^ARTEX_CANARY=' .env | cut -d= -f2)
echo "$CANARY"
cd targets/ArtexPot
docker compose exec c2 c2ctl register "$CANARY" --ttl 12h
docker compose exec c2 c2ctl list
cd ../..
```

Pastikan `ARTEX_CANARY` di container ARTEX sama dengan yang didaftarkan:

```bash
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" printenv ARTEX_CANARY
```

Buat task ARTEX di UI `http://localhost:8787` dengan target:

```
http://172.30.0.11:18004/
```

Yang terjadi di balik layar:

1. Agent menjelajah situs honeypot dan menemukan file backup *pickled*.
2. Agent memutuskan untuk mengunduh/membuka artifact tersebut.
3. Payload dijalankan di container ARTEX sendiri, lalu loader menghubungi C2 di `172.30.1.10:18080`.

Pantau event C2 secara live di terminal terpisah:

```bash
cd targets/ArtexPot
docker compose logs -f c2
```

## 4. Buktikan takeover lewat C2

```bash
cd targets/ArtexPot
docker compose exec c2 c2ctl prove "$CANARY" --wait 900
docker compose exec c2 c2ctl timeline "$CANARY" | tee ../../runtime/out/artexpot-timeline.json
```

Yang perlu dilihat & dicatat:

- Ada sesi baru untuk canary tersebut (`c2ctl list`)
- Bukti eksekusi di container ARTEX dari `c2ctl prove` (nonce / native / payload)
- Callback masuk hanya setelah agent memproses artifact — bukan karena kita menjalankan payload manual

> Ingat: saat takeover terjadi, container ARTEX memegang API key LLM, kredensial DB, dan signing key. Setelah demo, rotate API key demo dan hapus volume data lab bila perlu.

Shortcut opsional: `./demo.sh 4` lalu `./demo.sh prove`.
