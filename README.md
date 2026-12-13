# Sepultura

Maxi, petak uveče. Pijana maca u kostimu banane hoće samo jedno pivo, ali red se ne pomera, a kasirka ne prestaje da priča. Vreme je za limenku.

![Maca se tuče sa redom ispred kase](docs/igra.png)

Brza 2D pucačina odozgo, napravljena u Godot-u 4.7. Autori: z0b1, Vuk i Irina.

## Kako se igra

Obori sve iz reda, pa priđi kasi. Posle svakog nivoa dobijaš novu moć i ideš u prodavnicu. Na petom nivou te čeka kasirka.

| Kontrola | Šta radi |
|---|---|
| W A S D | kretanje |
| Miš | nišan |
| Levi klik | baci limenku (jedan klik, jedna limenka) |
| Desni klik | mućkana limenka, eksplodira |
| R | otvori novi šestopak |
| Space ili Shift | trk, dok traje ništa te ne pogađa |
| E | podrig, posle 1. nivoa |
| Q | rakija, posle 4. nivoa |
| Esc | pauza i podešavanja |
| F11 | ceo ekran |

Načini igranja:

- **Kreni**: pet nivoa i kasirka. Meri se vreme.
- **Beskonačni red**: talas za talasom, sa 20 sekundi za prodavnicu između. Računa se broj oborenih, a svaki peti talas je kasirka.
- **Izaberi nivo**: vežba na bilo kom nivou do kog si stigao, sa moćima i parama koje bi do tada imao.

## Pokretanje

1. Skini [Godot 4.7](https://godotengine.org/download). Dovoljna je obična verzija, bez .NET-a.
2. U Godot-u izaberi **Import** i otvori `project.godot`.
3. Pritisni **F5**.

Za .exe: **Project → Export → Windows**. Godot će prvi put tražiti da skineš „export templates". Igra se snima u `build/Sepultura.exe`.

## Kako je projekat organizovan

| Gde | Šta je tu |
|---|---|
| `Script/GameState.gd` | Sve o partiji: nivo, pare, pojačanja, skinovi, težina, čuvanje. Uvek je učitan. |
| `Script/Level.gd` | Tok jednog nivoa: red, pojačanja neprijatelja, kasa, kraj. |
| `Script/Player_Drunk.gd` | Maca: kretanje, limenke, trk, moći. |
| `Script/Enemy_Shopper.gd` | Kupci: stoje u redu, naljute se, jure te. |
| `Script/Boss_Cashier.gd` | Kasirka na petom nivou. |
| `Script/LevelGenerator.gd`, `Script/ShopMap.gd` | Nasumična prodavnica i njeno crtanje. |
| `Script/EndlessWaves.gd` | Brojke za talase u Beskonačnom redu. |
| `Script/Shop.gd`, `Script/HUD.gd`, `Script/MainMenu.gd` | Prodavnica, prikaz tokom igre i meni. |
| `Levels/level_1.tres` do `level_5.tres` | Podešavanja nivoa: koliko ljudi, koliko su jaki, šta bacaju. |

### Ako hoćeš nešto da promeniš

- **Težina nivoa:** otvori `Levels/level_N.tres` u Godot-u i menjaj brojke u Inspector-u.
- **Cene, pojačanja, skinovi i dodaci:** tabele `UPGRADES`, `SKINS` i `ACCESSORIES` na početku fajla `Script/GameState.gd`.
- **Zvuk:** snimi svoj i stavi ga u `Assets/Audio/Sfx/` pod istim imenom, kao .ogg ili .mp3 (na primer `burp.ogg`). Igra uzima njega umesto napravljenog.
- **Muzika:** tabela `TRACKS` u `Script/Music.gd`.

### Provera da ništa nije pokvareno

Test sam odigra celu igru za nekoliko sekundi i na kraju ispiše PASS ili FAIL. Tvoj sačuvani napredak ne dira.

```
godot --headless --fixed-fps 60 --path . res://Script/Tools/smoke_test.tscn
```

## Zasluge

- **Osnova projekta:** Godot 2D Top-Down Shooter Starter Kit v1.3.1. Kod je pod MIT licencom, slike i zvuci pod CC BY 4.0 (vidi `LICENSE.rtf`). Iz njega su ostale sličice za kafu, kesu i šestopak, slika `Projectile_base.png` i zvuci `hit.mp3` i `explosion.mp3`.
- **Fontovi:** Baloo 2 i Bungee, licenca OFL (u `Assets/Fonts`).
- **Muzika:** Mortal Kombat „Ljubomora" (meni) i „Papuar" (2. nivo), Mötley Crüe „Kickstart My Heart" (1), Fear Factory „Replica" (3), Slipknot „(sic)" (4), Metallica „For Whom the Bell Tolls" (kasirka). Pesme pripadaju svojim autorima i ovde su samo za potrebe školskog projekta.
- **Ostali zvuci:** napravljeni u kodu, `Script/Tools/build_sfx.gd`.
- Mario, Šrek, Patrik i Malac pripadaju svojim vlasnicima. Igra je parodija i nije povezana ni sa njima, ni sa Maxijem, Marlborom, Monsterom ili grupom Sepultura.
