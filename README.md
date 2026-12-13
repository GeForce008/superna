# SUPERNATURAL – Die Jagd

3D-Fan-Spiel für Sanny, gebaut mit **Godot 4.8** (Forward+). Keine Web-Version –
eine echte Windows-`.exe`.

Sam & Dean Winchester jagen sich durch die wichtigsten Fälle der **Staffeln 1–3**:
Frau in Weiß, Wendigo, Meg/Teufelsfalle, Rakshasa-Clown, Kreuzungsdämon,
Azazel, die sieben Todsünden, Gordon Walker als Vampir und Lilith.

## Spielen

ZIP entpacken, `SUPERNATURAL-Die-Jagd.exe` doppelklicken. Kein Setup nötig.
Windows SmartScreen kann warnen (keine Signatur): „Weitere Informationen“ →
„Trotzdem ausführen“.

## Steuerung

| Taste | Aktion |
|---|---|
| WASD + Maus | Laufen und zielen |
| Linksklick | Salzflinte |
| R | Nachladen |
| F | Eisen / Messing |
| Q | Weihwasser |
| Tab | Bruder wechseln (Sam ⇄ Dean) |
| E | Spur untersuchen / Ritual halten |
| V | Impala ein-/aussteigen (WASD fahren) |
| Shift / Leertaste | Sprinten / Ausweichen |
| L | Taschenlampe |
| Esc | Pause |

Ablauf je Fall: 3 Spuren mit dem EMF-Gerät finden → Monster schwächen →
Ritual am orangen Kreis abschließen. Fortschritt wird gespeichert.

## Projekt

- `Main.gd` – komplettes Spiel (Welt, Figuren, Kampagne, HUD), prozedural aufgebaut
- `assets/` – CC0-Texturen (Poly Haven) und selbst generierte Sounds.
  Die Binärdateien liegen in der ausgelieferten ZIP/EXE; im Repo erzeugt
  `tools_make_sounds.py` die WAVs neu, ohne Texturen läuft das Spiel mit
  flachen Farben weiter.
- Export: Godot 4.8, Preset „Windows Desktop“ in `export_presets.cfg`
- Autotest: `Godot --headless --path . -- autotest`

Fan-Projekt, nicht kommerziell. Supernatural gehört Warner Bros.
