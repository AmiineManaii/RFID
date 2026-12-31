# LabGuard RFID — Contrôle d'Accès IoT (ESP32 + MQTT + FastAPI + MongoDB + Flutter)

Système complet de contrôle d'accès par badge RFID combinant un **ESP32 (MicroPython)**, un **backend Python (MQTT + FastAPI)** connecté à **MongoDB Atlas**, et une **application mobile Flutter**.

## Architecture

```text
ESP32 (MFRC522 + Servo + LEDs + Buzzer)
        │
        │  MQTT (broker.hivemq.com)
        ▼
Backend Python (RFID/backend/api_server.py)
        │  ├── MongoDB Atlas (base: iot)
        │  │     ├── badges        (autorisés, bloqués, inconnus)
        │  │     ├── historique    (ACCEPTE / REFUSE + latitude / longitude)
        │  │     ├── esp32_status  (CONNECTE / NON CONNECTE + IP)
        │  │     └── alertes       (intrusions / refus consécutifs)
        │  │
        │  └── API REST FastAPI (HTTP)
        ▼
Application Mobile Flutter (lib/)
```

## Structure du projet

- `lib/` : Application mobile Flutter
  - `login_screen.dart` : Écran de connexion
  - `home_screen.dart` : Carte RFID 3D animée + porte interactive ouvrir/fermer
  - `access_history_screen.dart` : Historique complet (`ACCEPTE` et `REFUSE`) avec pop-up animé (horloge analogique + mini-carte radar GPS)
  - `badge_management_screen.dart` : Gestion des badges (ajouter, modifier nom/prénom/âge/rôle, autoriser/bloquer, supprimer)
  - `settings_screen.dart` : Statut réel de l'ESP32, durée d'ouverture, buzzer, alertes envoyées
  - `time_slots_screen.dart` : Gestion des plages horaires
  - `services/api_service.dart` : Client HTTP vers l'API FastAPI
- `RFID/` : Code MicroPython pour l'ESP32 (`main.py`, `config.py`, `hardware.py`, `mfrc522.py`, `reseau.py`)
- `RFID/backend/` : Backend Python (`api_server.py`, `mqtt_server.py`, `requirements.txt`, `.env.example`)

## Installation & Lancement

### 1. Backend Python (MQTT + FastAPI)

```powershell
cd RFID/backend
pip install -r requirements.txt
# Copier .env.example en .env et renseigner MONGO_URI
uvicorn api_server:app --host 0.0.0.0 --port 8000 --reload
```

### 2. Application Flutter

1. Ouvrir `lib/services/api_service.dart` et configurer `baseUrl` avec l'IPv4 locale de votre PC (ex. `http://192.168.1.15:8000`, ou `http://10.0.2.2:8000` sur émulateur Android).
2. Lancer l'application :

```powershell
flutter pub get
flutter run
```

### 3. ESP32 (MicroPython)

Téléverser les fichiers du dossier `RFID/` (`config.py`, `hardware.py`, `mfrc522.py`, `reseau.py`, `main.py`) sur la carte ESP32 après avoir configuré `WIFI_SSID` et `WIFI_PASSWORD` dans `RFID/config.py`.

## Sécurité

- Le fichier `RFID/backend/.env` (contenant `MONGO_URI`) est **ignoré par Git** via `.gitignore`.
- Ne jamais commiter d'identifiants ou mots de passe réels sur un dépôt public.
