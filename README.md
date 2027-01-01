# LabGuard RFID — Contrôle d'Accès IoT (ESP32 + MQTT + FastAPI + MongoDB + Flutter)

Système complet de contrôle d'accès par badge RFID combinant un **ESP32 (MicroPython)**, un **backend Python (MQTT + FastAPI)** connecté à **MongoDB Atlas**, et une **application mobile Flutter**.

## Architecture

```text
ESP32 (MFRC522 + Servo + LEDs + Buzzer + Bouton)
        │
        │  MQTT (broker.hivemq.com)
        │   - amine_rfid_iot/demande   (ESP32 -> Backend : UID scanné)
        │   - amine_rfid_iot/reponse   (Backend -> ESP32 : ACCEPTE / REFUSE + buzzer + durée)
        │   - amine_rfid_iot/status    (ESP32 -> Backend : CONNECTE / NON CONNECTE + LWT)
        │   - amine_rfid_iot/commande  (Backend -> ESP32 : ouvrir / fermer porte)
        ▼
Backend Python (RFID/backend/api_server.py)
        │  ├── MongoDB Atlas (base: iot)
        │  │     ├── badges        (UID, nom, prénom, âge, rôle, département, autorise)
        │  │     ├── historique    (ACCEPTE / REFUSE + latitude / longitude + date/heure)
        │  │     ├── esp32_status  (CONNECTE / NON CONNECTE + IP)
        │  │     ├── alertes       (alertes critiques après 3 refus consécutifs par carte)
        │  │     └── settings      (push, dark_mode, buzzer, alertes refus, durée ouverture)
        │  │
        │  └── API REST FastAPI (HTTP)
        ▼
Application Mobile Flutter (lib/)
```

## Pourquoi les données ne sont pas écrites sur le badge RFID ?

Lors des tests d'authentification des secteurs MIFARE (`RFID/tests/test_secteur2.py`) sur le badge `A3 F7 0B AD`, aucune des clés par défaut ne permet l'écriture :
- Clé `FF FF FF FF FF FF` (défaut) : `False`
- Clé `00 00 00 00 00 00` (zéros) : `False`
- Clé `NDEF` : `False`

Par conséquent, le système utilise uniquement l'**UID unique** lu en lecture seule par le MFRC522, et toutes les informations associées à la carte (`nom`, `prénom`, `âge`, `rôle`, `département`, statut `autorisé`/`bloqué`) sont **stockées dans MongoDB Atlas** et gérées directement depuis l'application mobile Flutter.

> L'UID `A3 F7 0B AD` est également conservé dans `RFID/config.py` (`BADGES_AUTORISES`) en **mode secours hors-ligne** si l'ESP32 perd internet.

## Fonctionnalités principales

- **Backend FastAPI + MQTT (`RFID/backend/api_server.py`)**
  - Sauvegarde automatique de chaque nouvelle carte scannée dans `badges` comme bloquée (`autorise: false`) pour permettre à l'administrateur de renseigner ses informations et de l'autoriser depuis Flutter.
  - Enregistrement de **tous** les passages (`ACCEPTE` et `REFUSE`) dans `historique` avec les coordonnées GPS (`latitude`, `longitude`) du point d'accès.
  - **Compteur de refus par carte** (`_refus_par_carte[uid]`) : après **3 refus consécutifs d'une même carte**, une alerte critique est enregistrée dans `alertes` et le compteur est **remis à `0`**.
  - `POST /porte/ouvrir?uid=...` vérifie en base que le badge existe et est autorisé (sinon renvoie `403` et n'ouvre pas la porte).
  - `GET /settings` & `PUT /settings` pour synchroniser les paramètres entre Flutter, MongoDB et l'ESP32.
- **Application Mobile Flutter (`lib/`)**
  - `home_screen.dart` : carte RFID 3D animée avec données réelles (`GET /badges`), commande d'ouverture/fermeture réelle via MQTT avec **fermeture automatique** après `door_open_duration` secondes, vérification des nouvelles alertes toutes les 5 s.
  - `access_history_screen.dart` : historique réel (`ACCEPTE` / `REFUSE`) affiché en cartes avec pop-up animé (horloge analogique + mini-carte radar GPS) et `RefreshIndicator`.
  - `badge_management_screen.dart` : ajout, édition (`uid`, `prénom`, `nom`, `âge`, `rôle`, `département`), blocage/autorisation et suppression de badges dans MongoDB.
  - `settings_screen.dart` : état réel de l'ESP32 (`CONNECTE` / `NON CONNECTE`, IP), switchs synchronisés avec MongoDB (mode sombre clair/sombre réel, buzzer, alertes de refus, notifications locales), durée d'ouverture de la porte et historique des alertes envoyées avec suppression persistante (`DELETE /alertes`).
  - `services/notification_service.dart` : **notifications locales Android/iOS** via `flutter_local_notifications: ^23.2.0` (canal `labguard_security_alerts`, permission demandée automatiquement sur Android 13+).

## Commandes utiles

### 1. Uploader les fichiers sur l'ESP32 (MicroPython)
```powershell
cd RFID
mpremote connect auto fs cp config.py hardware.py mfrc522.py reseau.py main.py :
mpremote connect auto reset
```

### 2. Démarrer le backend Python (MQTT + FastAPI)
```powershell
cd RFID/backend
pip install -r requirements.txt
# Copier .env.example en .env et renseigner MONGO_URI
uvicorn api_server:app --host 0.0.0.0 --port 8000 --reload
```

### 3. Voir le débogage de l'ESP32 (REPL)
```powershell
cd RFID
mpremote connect auto repl
# Puis appuyer sur EN/RST sur la carte ou taper : import main; main.main()
# Quitter : Ctrl + ]
```

### 4. Autoriser le port 8000 dans le pare-feu Windows (si besoin)
```powershell
netsh advfirewall firewall add rule name="FastAPI 8000" dir=in action=allow protocol=TCP localport=8000
```

### 5. Lancer l'application Flutter
1. Vérifier `baseUrl` dans `lib/services/api_service.dart` (IPv4 du PC, ex. `http://192.168.100.2:8000`).
2. Lancer :
```powershell
flutter pub get
flutter run
```

## Configuration Android (`flutter_local_notifications ^23.2.0`)
- `compileSdk = 37` et `isCoreLibraryDesugaringEnabled = true` (`desugar_jdk_libs:2.1.4`) dans `android/app/build.gradle.kts`
- Android Gradle Plugin `9.1.0` dans `android/settings.gradle.kts`
- Gradle `9.3.1` dans `android/gradle/wrapper/gradle-wrapper.properties`

## Sécurité
- Le fichier `RFID/backend/.env` (contenant `MONGO_URI`) est **ignoré par Git** via `.gitignore`.
- Ne jamais commiter d'identifiants ou mots de passe réels sur un dépôt public.
