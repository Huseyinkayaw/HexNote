<p align="center"><img src="docs/icon.png" width="128" height="128" alt="HexNote icon"></p>

<h1 align="center">HexNote</h1>

<p align="center">A lightweight single-page <b>sticky note</b> that lives on your macOS desktop. Everything you type is saved automatically and survives restarts.</p>

<p align="center"><a href="https://github.com/Huseyinkayaw/HexNote/raw/main/release/HexNote.dmg"><b>⬇ Download HexNote.dmg</b></a> &nbsp;·&nbsp; macOS 13+ &nbsp;·&nbsp; Apple Silicon &nbsp;·&nbsp; Free &amp; open source &nbsp;·&nbsp; <a href="#türkçe">Türkçe</a></p>

![HexNote](docs/screenshot.png)

## How to install & open
Requires macOS 13+ on an Apple Silicon Mac (M1 or later).

1. **[⬇ Download HexNote.dmg](https://github.com/Huseyinkayaw/HexNote/raw/main/release/HexNote.dmg)**
2. Open the DMG and drag **HexNote** into the **Applications** folder.
3. Open HexNote. Because the app is free and not notarized by Apple, macOS shows *"HexNote" Not Opened — Apple could not verify…*. Click **Done**.
4. Open **System Settings → Privacy & Security**, scroll down to *"HexNote" was blocked…* and click **Open Anyway**, then enter your Mac password. You only need to do this once.
5. That’s it — HexNote needs no special permissions.

Prefer Terminal? Steps 3–4 can be replaced with:

```bash
xattr -dr com.apple.quarantine /Applications/HexNote.app
```

SHA-256 of the DMG: `045b8103b167199bd50150bb1154bbad5c0eebd401207d501b7d05bab61009a9`

Updates are signed with the same identity, so the permissions you granted stay in place after updating.

## Features
- Auto-save (also saves before sleep and shutdown)
- Window layer: locked behind on the desktop, always on top, or normal
- Font size up/down (`⌘+` / `⌘-`), find (`⌘F`), copy the whole note
- Appearance: solid window, or a frameless glass card like desktop widgets — Widget, Clear widget (like the macOS 27 Batteries widget), Glass, Clear glass or Frosted; move it by the top strip, resize from any edge or corner
- Menu bar icon, launch at login, single-instance

## Lightweight
- Memory: about 24 MB.
- CPU while idle: 0% — no timers; it only works while you type.
- Saves half a second after you stop typing, to one small text file.

Measured on an Apple Silicon Mac with macOS’s own per-process counters (the “Memory” column in Activity Monitor).

## Privacy & security
- Makes no network connections.
- The note is stored only on this Mac in `~/Library/Application Support/HexNote` (readable only by your user account).

## Build from source
Requirements: macOS 13+, Apple Silicon, Xcode Command Line Tools.

```bash
./build.sh               # build and install to /Applications
./build.sh --no-install  # build only
./release.sh             # build, verify the signature, create release/HexNote.dmg
```

## More Hex apps
[HexDock](https://github.com/Huseyinkayaw/HexDock) · [HexClipboard](https://github.com/Huseyinkayaw/HexClipboard) · [HexShot](https://github.com/Huseyinkayaw/HexShot) · [HexCam](https://github.com/Huseyinkayaw/HexCam)

---

## Türkçe

<p align="center">Masaüstünde duran tek sayfalık, hafif bir <b>yapışkan not</b> uygulaması. Yazdığınız her şey otomatik kaydedilir ve yeniden başlatmada korunur.</p>

<p align="center"><a href="https://github.com/Huseyinkayaw/HexNote/raw/main/release/HexNote.dmg"><b>⬇ HexNote.dmg dosyasını indirin</b></a> &nbsp;·&nbsp; macOS 13+ &nbsp;·&nbsp; Apple Silicon &nbsp;·&nbsp; Ücretsiz ve açık kaynak</p>

**Kurulum ve ilk açılış** (macOS 13+, Apple Silicon / M1 ve üstü)

1. **[⬇ HexNote.dmg dosyasını indirin](https://github.com/Huseyinkayaw/HexNote/raw/main/release/HexNote.dmg)**
2. DMG'yi açın ve **HexNote**'i **Uygulamalar** klasörüne sürükleyin.
3. HexNote'i açın. Uygulama ücretsiz olduğu ve Apple tarafından onaylanmadığı için macOS *"HexNote" Açılmadı — Apple … doğrulayamadı* uyarısı gösterir. **Bitti**'ye basın.
4. **Sistem Ayarları → Gizlilik ve Güvenlik**'i açın, aşağı inip *"HexNote" engellendi* satırındaki **Yine de Aç**'a tıklayın ve Mac şifrenizi girin. Bu yalnızca bir kez yapılır.
5. Hepsi bu — HexNote özel bir izin istemez.

Terminal kullanıyorsanız 3–4. adımların yerine: `xattr -dr com.apple.quarantine /Applications/HexNote.app`

DMG SHA-256: `045b8103b167199bd50150bb1154bbad5c0eebd401207d501b7d05bab61009a9`

Güncellemeler aynı imzayla yayınlanır: verdiğiniz izinler güncellemeden sonra da korunur.

**Özellikler**
- Otomatik kayıt (uyku / kapanma öncesi de kaydeder)
- Pencere katmanı: masaüstünde arkada kilitli, her zaman üstte veya normal
- Yazı boyutu büyütme/küçültme (`⌘+` / `⌘-`), bulma (`⌘F`), tüm notu kopyalama
- Görünüm: düz pencere ya da masaüstü widget'ları gibi çerçevesiz cam kart — Widget, Şeffaf Widget (macOS 27 Piller widget'ı gibi), Cam, Şeffaf Cam veya Buzlu Cam; üst şeritten taşınır, her kenar ve köşeden boyutlandırılır
- Menü çubuğu simgesi, girişte başlatma, tek kopya çalışma

**Hafiflik**
- Bellek: yaklaşık 24 MB.
- Boştayken işlemci: %0 — zamanlayıcı yok; yalnızca siz yazarken çalışır.
- Yazmayı bıraktıktan yarım saniye sonra tek bir küçük metin dosyasına kaydeder.

Apple Silicon bir Mac'te macOS'un işlem başına sayaçlarıyla ölçülmüştür (Etkinlik Monitörü'ndeki “Bellek” sütunu).

**Gizlilik ve güvenlik**
- İnternete bağlanmaz.
- Not yalnızca bu Mac'te, `~/Library/Application Support/HexNote` içinde durur (yalnızca sizin kullanıcınız okuyabilir).

**Kaynaktan derleme:** macOS 13+, Apple Silicon ve Xcode Command Line Tools gerekir. `./build.sh` derler ve `/Applications`'a kurar; `./build.sh --no-install` yalnızca derler; `./release.sh` imzayı doğrular ve `release/HexNote.dmg` kurulum dosyasını üretir.

**Diğer Hex uygulamaları:** [HexDock](https://github.com/Huseyinkayaw/HexDock) · [HexClipboard](https://github.com/Huseyinkayaw/HexClipboard) · [HexShot](https://github.com/Huseyinkayaw/HexShot) · [HexCam](https://github.com/Huseyinkayaw/HexCam)
