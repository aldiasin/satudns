# SatuDNS

Aplikasi mobile terinspirasi **1.1.1.1** yang dibangun dengan **Flutter**, mesin DNS biner **RFC 1035** nyata (**DoH** & **DoT**), serta struktur **VPNService (Android / Kotlin)** dan **NEPacketTunnelProvider (iOS / Swift)**.

## Fitur Utama

- **Toggle Koneksi Besar ala 1.1.1.1** dengan animasi halus, cincin pulsa, durasi sesi, dan status proteksi.
- **Resolver DNS Terenkripsi Nyata (Dart & Kotlin)**:
  - **DoH (DNS-over-HTTPS, RFC 8484)**: POST biner `application/dns-message` pada port `443`.
  - **DoT (DNS-over-TLS, RFC 7858)**: TCP/TLS port `853` dengan framing panjang 2-byte.
- **Preset Server DNS + Custom DNS**:
  - Cloudflare (`1.1.1.1`), Cloudflare Security (`1.1.1.2`), Cloudflare Family (`1.1.1.3`), Google (`8.8.8.8`), Quad9 (`9.9.9.9`), AdGuard (`94.140.14.14`), serta form tambah server DNS custom.
- **Filter Keamanan Lokal**:
  - Blokir Malware & Phishing, Blokir Iklan & Tracker, Blokir Konten Dewasa, serta aturan domain blokir kustom.
- **Benchmark Latensi DNS**:
  - Mengukur kecepatan semua server secara paralel menggunakan kueri RFC 1035 nyata dan tombol **Gunakan Tercepat**.
- **Log Kueri Real-Time & Uji Domain Manual**:
  - Filter status (`Semua`, `Diizinkan`, `Diblokir`, `Cache`, `Gagal`), pencarian domain, statistik rasio blokir & rata-rata latensi, serta pengujian record `A`, `AAAA`, `CNAME`, `MX`, `TXT`.

## Struktur Proyek

```text
satudns/
├── lib/
│   ├── main.dart                     # Shell 4 tab & theme switcher
│   ├── theme/app_theme.dart          # Tema gelap/terang bergaya 1.1.1.1
│   ├── models/dns_models.dart        # Model server, protokol, filter, log, benchmark
│   ├── state/app_controller.dart     # State management (ChangeNotifier)
│   ├── services/
│   │   ├── dns_packet.dart           # Codec biner DNS RFC 1035 (encode & decode)
│   │   ├── dns_resolver.dart         # Engine DoH & DoT nyata + TTL cache + benchmark
│   │   ├── blocklist_service.dart    # Filter malware, iklan, dewasa, & custom rule
│   │   └── vpn_bridge.dart           # MethodChannel & EventChannel ke native OS
│   └── screens/
│       ├── home_screen.dart          # Sakelar koneksi utama & status proteksi
│       ├── servers_screen.dart       # Protokol, filter, server preset & custom
│       ├── speed_screen.dart         # Benchmark latensi & pilih tercepat
│       └── logs_screen.dart          # Log real-time & uji kueri domain
├── android/app/src/main/kotlin/id/satudns/satudns/
│   ├── MainActivity.kt               # Jembatan Flutter <-> VpnService
│   ├── SatuDnsVpnService.kt          # Foreground TUN service & packet loop IPv4/UDP
│   ├── DnsForwarder.kt               # Forwarder DoH/DoT & pembuat respons blokir
│   ├── BlocklistEngine.kt            # Pencocokan blocklist di sisi native
│   └── VpnEventBus.kt                # Stream event kueri & status ke Flutter
└── ios/
    ├── Runner/AppDelegate.swift      # Pengelola NETunnelProviderManager
    └── SatuDnsPacketTunnel/
        ├── PacketTunnelProvider.swift # NEPacketTunnelProvider (DoH/DoT)
        ├── Info.plist
        └── SatuDnsPacketTunnel.entitlements
```

## Menjalankan & Menguji

```bash
cd /home/antigravity/satudns
flutter pub get
flutter analyze
flutter test
flutter run
```

## Catatan Setup Native

### Android
- Sudah siap langsung di `AndroidManifest.xml` dengan `BIND_VPN_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS`, dan `INTERNET`.
- `SatuDnsVpnService` mengecualikan paket sendiri (`addDisallowedApplication(packageName)`) agar trafik upstream DoH/DoT tidak mengalami routing loop.

### iOS
Untuk mengaktifkan VPN sistem di perangkat iOS fisik (di luar simulator):
1. Buka `ios/Runner.xcworkspace` di Xcode.
2. Tambahkan target baru **Network Extension → Packet Tunnel Provider** bernama `SatuDnsPacketTunnel` dengan Bundle ID `id.satudns.satudns.PacketTunnel`.
3. Hubungkan file di `ios/SatuDnsPacketTunnel/` (`PacketTunnelProvider.swift`, `Info.plist`, `SatuDnsPacketTunnel.entitlements`).
4. Aktifkan capability **Network Extensions (Packet Tunnel)** dan **App Groups (`group.id.satudns.satudns`)** pada target `Runner` dan `SatuDnsPacketTunnel`.
