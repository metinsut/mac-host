<p align="center">
  <img src="docs/logo.png" width="112" alt="Mac Host logosu">
</p>

<h1 align="center">Mac Host</h1>

<p align="center">
  Mac'inde hangi sunucuların ayakta olduğunu gösteren, onları açmanı ve durdurmanı sağlayan menü çubuğu uygulaması.
</p>

<p align="center"><a href="README.md">English</a> · <b>Türkçe</b></p>

<p align="center">
  <img src="docs/screenshot.png" width="320" alt="Beş örnek sunucuyu portlarıyla listeleyen Mac Host paneli">
</p>

## Özellikler

- **Dinlemedeki TCP portlarını listeler** ve tanıyacağın bir adla gösterir: Docker konteyneri, proje klasörü veya süreç adı.
- **Sunucuya kimin erişebildiğini gösterir:** yalnızca bu Mac ya da ağdaki diğer cihazlar.
- **Sunucuyu açar:** Satıra tıklayınca `http://localhost:<port>` tarayıcıda açılır. Sağ tıkla adresi kopyalayabilirsin.
- **Sunucuyu durdurur:** Satırdaki düğme önce onay ister. Sunucu birkaç saniyede kapanmazsa zorla durdurabilirsin.
- **Sistem portlarını ayrı tutar:** macOS servislerinin ve masaüstü uygulamalarının portları kapalı bir bölümde durur ve uygulamadan durdurulamaz.
- **Oturum açılışında başlar;** istersen kutucuğundan kapatabilirsin.

Liste, panel açıkken 3 saniyede bir yenilenir; panel kapalıyken tarama yapılmaz. Arayüz Türkçedir.

## Gereksinimler

- macOS 14 veya üzeri
- Derlemek için Xcode 26 veya üzeri (uygulama simgesi Icon Composer biçiminde)

## Kurulum

Hazır indirme yok, kaynaktan derlenir:

```bash
git clone https://github.com/metinsut/mac-host.git
cd mac-host
./build.sh install
```

Bu komut uygulamayı derler, `/Applications/MacHost.app` olarak kopyalar (varsa eskisinin yerine) ve başlatır. Uygulama oradan ilk açılışında kendini giriş öğelerine ekler.

Kurmadan yalnızca derlemek için `./build.sh` çalıştır; uygulama `build/MacHost.app` olarak oluşur.

## Kaldırma

1. Panelde **Açılışta başlat** kutusunun işaretini kaldır, sonra **Çıkış**'a tıkla.
2. `/Applications/MacHost.app` uygulamasını sil.

## Durdurma nasıl çalışır?

| Sunucu | Durdur | Zorla durdur |
|---|---|---|
| Süreç | `SIGTERM` | `SIGKILL` |
| Docker konteyneri | `docker stop` | `docker kill` |

- Uygulama, sinyal göndermeden hemen önce sürecin portu hâlâ kullandığını kontrol eder.
- Bir konteyneri durdurmak onun bütün portlarını kapatır.
- `DOCKER_HOST` veya seçili Docker context'i başka bir yeri gösterse bile Docker komutları her zaman bu Mac'teki motora gider.
- Sağ tık menüsündeki **Durdur**, ek onay istemeden durdurur.

## Sınırlar

- Yalnızca kendi kullanıcınla çalışan sunucular listelenir. `sudo` ile başlatılanlar görünmez.
- Yalnızca TCP desteklenir, UDP desteklenmez.
- Konteyner adları Docker Desktop ve OrbStack için gösterilir.
- Durdurulan sunucu uygulamadan yeniden başlatılamaz.
- Uygulama Apple geliştirici sertifikasıyla imzalı ve onaylı değildir; derlenmiş hâlini başka bir Mac'e kopyalarsan macOS uyarı gösterir.

## Gizlilik

Uygulamada analiz veya izleme yoktur, hiçbir yere veri gönderilmez. Port listesini macOS'un `lsof` aracıyla okur, konteyner adlarını yerel Docker motorundan alır. Diğer süreçleri görüp durdurması gerektiği için sandbox içinde çalışmaz.

## Geliştirme

```bash
swift test
```

| Yol | İçerik |
|---|---|
| `Sources/MacHost/ServerScanner.swift` | Dinleyen portları bulur ve adlandırır |
| `Sources/MacHost/ServerStopper.swift` | Süreçleri ve konteynerleri durdurur |
| `Sources/MacHost/ServerListView.swift` | Panel |
| `Sources/MacHost/MenuBarIcon.swift` | Menü çubuğu simgesi |
| `Resources/AppIcon.icon` | Uygulama simgesinin kaynağı, Icon Composer ile açılır |
