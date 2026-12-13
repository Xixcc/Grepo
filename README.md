# Oksijen

Ağaç kes, nefes al. Birinci şahıs 3D ağaç kesme + gezegen oksijen dengesi incremental oyunu (Godot 4.8, GDScript).
Tek kişilik ve en fazla 4 kişilik co-op için tasarlandı; şu an **Kısım 1, Bölüm 1-3** (Ev çevresi, Mahalle parkı, Şehir bahçesi) tek kişilik olarak tek bir açık haritada oynanabilir.

## Oynamak

`build/Oksijen.exe` dosyasına çift tıkla (Godot kurmak gerekmez). WASD yürü, Shift koş, Boşluk zıpla, sol tık kes, E tezgâh/kapı, Esc menü. Oyun kumandası da çalışır.

## Proje yapısı

| Klasör | İçerik |
| --- | --- |
| `data/balance.json` | Bütün fiyatlar, oksijen formülü, oyuncu sayısı katsayıları (tek denge dosyası) |
| `data/translations.txt` | TR/EN çeviri tablosu (sekmeyle ayrılmış; yeni dil = yeni sütun) |
| `src/core/` | Oyun mantığı (`game_state.gd`), denge, dil, ayarlar, giriş tuşları. 3D sahneden bağımsız |
| `src/net/` | Ağ katmanı: ev sahibi yetkili (host-authoritative). Tek kişilik oyun çevrimdışı "ev sahibi" olarak çalışır |
| `src/platform/` | Kayıt, başarım, oyuncu adı ara katmanı. Şimdilik yerel dosya; Steam sürümünde GodotSteam arka ucu takılacak |
| `src/world/` | Bölüm 1 sahnesi, ağaçlar, robot, saksı bitkisi (geçici düşük poligonlu modeller koddan üretilir) |
| `src/player/`, `src/ui/`, `src/audio/` | Oyuncu, arayüz, müzik/ses |
| `assets/audio/` | `tools/gen_audio.py` ile üretilen geçici müzik ve efektler |
| `tests/` | Ekransız mantık testleri |

## Geliştirici komutları

```
godot --headless --path . res://tests/test_runner.tscn          # testler
godot --headless --path . --export-release "Windows" build/Oksijen.exe   # .exe üret
python tools/gen_audio.py                                        # müziği yeniden üret
```

Oyun içinde **F9** zamanı ×10 hızlandırır (denge testi için). Exe'ye `-- --autoshot=shot.png [--oxygen=20] [--shop] [--wood=150]` verilirse ekran görüntüsü alıp kapanır.
