# multi-claude-desktop
Tek bir Windows PC'de iki veya daha fazla Claude hesabını yan yana kullan. Her hesabın kendi Claude Desktop penceresi, kendi kısayolu ve istersen kendi Claude Code terminal komutu olur.

English: [README.md](README.md)

> Resmî olmayan bir projedir; Anthropic ile bağlantısı veya onayı yoktur. "Claude", Anthropic'in ticari markasıdır.

## Kurulum
Windows 11 ve en az bir kez açılmış, güncel (MSIX) [Claude Desktop](https://claude.com/download) gerekir. Eski `.exe` kurulumu desteklenmez.

1. [ZIP'i indir](https://github.com/kalkanozgur/multi-claude-desktop/archive/refs/heads/main.zip) ve klasöre çıkar.
2. **`install.cmd`** dosyasına çift tıkla.
3. Hesaplarına isim ver ve **Kur**'a bas. İstediğin isim olur: kod (`work`), kullanıcı adı veya hitap ismi.
4. Yeni hesapları açmak için **Evet** de, her pencerede bir kez giriş yap.

Yönetici izni gerekmez. Windows "bilgisayarınızı korudu" uyarısı gösterirse **Ek bilgi → Yine de çalıştır** de. Betikler kısa, önce okuyabilirsin.

**Giriş:** e-posta ile devam et ve gelen kodu yaz. Windows `claude://` bağlantısını tek bir pencereye verdiği için tarayıcıyla giriş (Google, SSO) öteki Claude penceresine dönebilir.

## Ne kurulur
`work` adlı bir hesap için:

| Ne | Nerede |
|---|---|
| **Claude (work)** kısayolu | Masaüstü ve Başlat menüsü |
| Masaüstü profili (giriş, uygulama verisi) | `%LOCALAPPDATA%\Packages\Claude_pzs8sxrjxfjjc\LocalCache\Roaming\Claude-profile-work` |
| `claude-work` terminal komutu (isteğe bağlı) | `%LOCALAPPDATA%\Microsoft\WindowsApps\claude-work.cmd` |
| Bu komutun Claude Code ayarları | `%USERPROFILE%\.claude-work` |

- Claude'da zaten açık olan hesap normal profilinde kalır. Ona da isim verirsen diğerleri gibi kısayolu ve komutu olur.
- `claude-work` için [Claude Code](https://claude.com/claude-code) gerekir. İlk çalıştırmada giriş ister.
- Sonradan hesap eklemek için `install.cmd`'yi tekrar çalıştır. Var olan kısayol ve komutların üzerine yazılmaz.

## Bilinmesi gerekenler
- **Code sekmesi ortaktır.** Her masaüstü penceresinin Code sekmesi aynı `%USERPROFILE%\.claude` klasörünü kullanır; hafıza ve oturum geçmişi hesaplara göre ayrılmaz. Terminal komutları ayrıdır.
- **Claude Desktop'ı kaldırmak veya sıfırlamak ek profilleri silebilir.** O zaman yeniden giriş yapman gerekir.
- Kısayollarda sürüm numarası yoktur, bu yüzden Claude güncellemelerinden sonra da çalışması beklenir.

## Kaldırma
Hesabın penceresini kapat, yukarıdaki tabloda o hesaba ait olanları ve `%LOCALAPPDATA%\multi-claude-desktop` klasörünü (kısayol simgesi) sil.

## Geliştirme
Windows PowerShell 5.1 ve PowerShell 7 ile çalışır. Test geçici klasör kullanır ve `OK` yazar:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File software\tests\install.test.ps1
```

## Lisans
[MIT](LICENSE)
