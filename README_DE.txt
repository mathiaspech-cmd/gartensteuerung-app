GARTENSTEUERUNG – iPhone-App (SwiftUI / CoreBluetooth)
====================================================

Paketinhalt
-----------
- Gartensteuerung.xcodeproj mit passendem Build-Schema
- SwiftUI-Dashboard auf Deutsch
- automatische BLE-Suche und Wiederverbindung
- Außen- und Innentemperatur, Fensterstatus und Ventilatorstatus
- Fenster- und Ventilatorsteuerung per Bluetooth Low Energy
- GitHub-Actions-Workflow zum Bauen auf einem macOS-Runner

WICHTIG ZUR BLUETOOTH-KOMPATIBILITÄT
-----------------------------------
Die App heißt auf dem iPhone „Gartensteuerung“. Sie sucht den ESP32-C3 weiterhin unter
dem BLE-Gerätenamen „Plaste Kasten“, weil genau dieser Name im derzeit aufgespielten
ESP32-C3-Hauptsketch steht. So muss der ESP-Sketch für diese Umbenennung nicht geändert
werden. Die BLE-Service- und Characteristic-UUIDs bleiben ebenfalls unverändert.

BLE-Service:  8f3a1000-7c2b-4d9e-a1f0-1234567890ab
BLE-Befehl:   8f3a1001-7c2b-4d9e-a1f0-1234567890ab
BLE-Status:   8f3a1002-7c2b-4d9e-a1f0-1234567890ab

BUILD UND INSTALLATION
----------------------
Dieses ZIP enthält Quellcode, keine bereits signierte oder installierbare IPA-Datei.
Der Quellcode wurde hier nicht mit Xcode kompiliert und nicht auf einem iPhone getestet.
Der enthaltene GitHub-Actions-Workflow baut auf einem macOS-Runner eine unsignierte IPA.
Zum Installieren muss diese anschließend mit Sideloadly und einer eigenen Apple-ID signiert
und auf das iPhone übertragen werden. Eine kostenlose persönliche Signatur ist zeitlich
begrenzt und muss regelmäßig erneuert werden.

GITHUB – SO WIRD DAS PAKET HOCHGELADEN
-------------------------------------
1. Ein neues öffentliches GitHub-Repository anlegen, z. B. „gartensteuerung-app“.
2. Dieses ZIP auf dem Windows-PC entpacken.
3. Den INHALT des Ordners „Gartensteuerung_iOS“ in das Hauptverzeichnis des
   GitHub-Repositories hochladen – nicht den äußeren Ordner selbst.
4. Prüfen, dass im Repository-Hauptverzeichnis diese Elemente sichtbar sind:
   - .github
   - Gartensteuerung
   - Gartensteuerung.xcodeproj
   - README_DE.txt
5. Unter „Actions“ den Workflow „Gartensteuerung iOS IPA“ auswählen und starten.
6. Nach erfolgreichem Lauf das IPA-Artefakt herunterladen.
7. Die IPA in Sideloadly auswählen und mit der eigenen Apple-ID installieren.

HINWEIS
-------
Bei einem öffentlichen Repository ist der Quellcode öffentlich einsehbar. Keine Apple-ID-
Passwörter oder privaten Zugangsdaten in GitHub-Dateien eintragen.
