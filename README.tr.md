# multi-claude-desktop
Tek bir Windows PC'de iki veya daha fazla Claude hesabını yan yana kullan. Her hesabın kendi Claude Desktop penceresi, kendi renkli simgesi ve görev çubuğu düğmesi, kendi kısayolu ve istersen kendi Claude Code terminal komutu olur.

English: [README.md](README.md)

> Resmî olmayan bir projedir; Anthropic ile bağlantısı veya onayı yoktur. "Claude", Anthropic'in ticari markasıdır.

## Kurulum
Windows 11 ve en az bir kez açılmış, güncel (MSIX) [Claude Desktop](https://claude.com/download) gerekir. Eski `.exe` kurulumu desteklenmez.

1. [ZIP'i indir](https://github.com/kalkanozgur/multi-claude-desktop/archive/refs/heads/main.zip) ve klasöre çıkar.
2. **`install.cmd`** dosyasına çift tıkla.
3. Hesaplarına isim ver, her yeni hesabın yanındaki düğmeyle simge rengini seç (ya da önerileni bırak) ve **Kur**'a bas. İstediğin isim olur: kod (`work`), kullanıcı adı veya hitap ismi.
4. Yeni hesapları açmak için **Evet** de, her pencerede bir kez giriş yap.

Yönetici izni gerekmez. Windows "bilgisayarınızı korudu" uyarısı gösterirse **Ek bilgi → Yine de çalıştır** de. Betikler kısa, önce okuyabilirsin.

**Giriş:** e-posta ile devam et ve gelen kodu yaz. E-postada yalnız **Sign in** düğmesi varsa ona tıkla; tarayıcı Claude'u açmak isteyince **İptal** de, sayfa kodu gösterir. Aç dersen ya da tarayıcıyla giriş (Google, SSO) yaparsan Windows `claude://` bağlantısını tek bir pencereye verdiği için giriş öteki Claude penceresine düşebilir.

## Ne kurulur
`work` adlı bir hesap için:

| Ne | Nerede |
|---|---|
| Renkli simgeli **Claude (work)** kısayolu | Masaüstü ve Başlat menüsü |
| Sabitlenebilen kendi görev çubuğu düğmesi | Görev çubuğu |
| Başlatıcı ve simgeler | `%LOCALAPPDATA%\multi-claude-desktop` |
| Masaüstü profili (giriş, uygulama verisi) | `%LOCALAPPDATA%\Packages\Claude_pzs8sxrjxfjjc\LocalCache\Roaming\Claude-profile-work` |
| `claude-work` terminal komutu (isteğe bağlı) | `%LOCALAPPDATA%\Microsoft\WindowsApps\claude-work.cmd` |
| Bu komutun Claude Code ayarları | `%USERPROFILE%\.claude-work` |

- Claude'da zaten açık olan hesap normal profilinde, simgesinde ve görev çubuğu düğmesinde kalır. Ona da isim verirsen diğerleri gibi kısayolu ve komutu olur.
- `claude-work` için [Claude Code](https://claude.com/claude-code) gerekir. İlk çalıştırmada giriş ister.
- Sonradan hesap eklemek için `install.cmd`'yi tekrar çalıştır. Var olan kısayol ve komutların üzerine yazılmaz.
- Masaüstü profillerini başka bir sürücüde tutmak için `install.cmd` yerine betiği PowerShell'den çalıştır: `powershell -ExecutionPolicy Bypass -File software\scripts\install.ps1 -Name '', work -ProfileRoot D:\claude`.

## Bilinmesi gerekenler
- **Code sekmesi ortaktır.** Her masaüstü penceresinin Code sekmesi aynı `%USERPROFILE%\.claude` klasörünü kullanır; hafıza ve oturum geçmişi hesaplara göre ayrılmaz. Terminal komutları ayrıdır.
- **Claude Desktop'ı kaldırmak veya sıfırlamak ek profilleri silebilir.** O zaman yeniden giriş yapman gerekir.
- Kısayollarda sürüm numarası yoktur, bu yüzden Claude güncellemelerinden sonra da çalışması beklenir.
- **Görev çubuğu nasıl ayrılıyor:** kısayol küçük bir başlatıcıyı (`claude-launcher.exe`) açar; kurulum onu Windows ile gelen C# derleyicisiyle derler, kaynağı `software/scripts/launcher.cs`. Hesabın penceresi açıkken pencereye kendi görev çubuğu kimliğini ve simgesini verir, pencere kapandıktan bir dakika sonra kapanır. Claude'un dosyalarına dokunulmaz.
- Sabitlemek için hesabın görev çubuğu düğmesine sağ tıkla, **Görev çubuğuna sabitle**'yi seç. Hesabı düz Claude kısayolundan değil, yeni kısayoldan aç.
- Önceki sürümle kurulan hesapların eski kısayolu kalır. Renkli olanı için eski kısayolu sil ve `install.cmd`'yi tekrar çalıştır; giriş kaybolmaz.

## Kaldırma
Hesabın penceresini kapat, yukarıdaki tabloda o hesaba ait olanları ve `%LOCALAPPDATA%\multi-claude-desktop` klasörünü (başlatıcı ve simgeler) sil.

## Geliştirme
Windows PowerShell 5.1 ve PowerShell 7 ile çalışır. Test geçici klasör kullanır ve `OK` yazar:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File software\tests\install.test.ps1
```

## Lisans
[MIT](LICENSE)
