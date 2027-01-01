# =====================================================================
# CONFIGURATION DU PROJET RFID (ESP32 - MicroPython + MQTT)
# =====================================================================

# --- Broches du lecteur RFID MFRC522 (bus SPI) ---
# Confirme par votre test : Version 0x92, TxControl 0x83, Mode 0x3d avec RST = 21
SS_PIN = 5          # SDA / CS du MFRC522
SCK_PIN = 18        # SCK SPI
MOSI_PIN = 23       # MOSI SPI
MISO_PIN = 19       # MISO SPI
RST_PIN = 21        # RST du MFRC522

# --- Broches des autres composants ---
SERVO_PIN = 13      # Signal PWM du servomoteur SG90
LED_GREEN_PIN = 25  # LED verte (acces autorise)
LED_RED_PIN = 26    # LED rouge (acces refuse)
BUZZER_PIN = 27     # Buzzer
BUTTON_PIN = 14     # Bouton poussoir (active HIGH avec PULL_DOWN)

# --- Reglages du servomoteur ---
SERVO_ANGLE_FERME = 0       # Position fermee (en degres)
SERVO_ANGLE_OUVERT = 90     # Position ouverte (en degres)
DUREE_OUVERTURE_MS = 2000   # Duree d'ouverture (2 secondes)

# --- Reglages du buzzer ---
BUZZER_ACTIVE_LOW = True    # True = buzzer actif LOW (evite qu'il sonne en continu au repos)
FREQ_BIP_ACCEPTE = 1500     # Frequence du bip long (Hz)
FREQ_BIP_REFUSE = 1200      # Frequence des bips courts (Hz)
BIP_LONG_MS = 700           # Duree du bip long (1 seule fois si accepte)
BIP_COURT_MS = 150          # Duree d'un bip court (3 fois si refuse)
PAUSE_BIP_MS = 120          # Pause entre deux bips courts

# --- Reglages du bouton et de la lecture RFID ---
DELAI_ATTENTE_CARTE_MS = 10000  # Delai max pour passer la carte apres appui (10 s)

# --- Reglages Wi-Fi (2.4 GHz) ---
WIFI_SSID = "VOTRE_NOM_WIFI"            # Nom de votre Wi-Fi
WIFI_PASSWORD = "VOTRE_MOT_DE_PASSE_WIFI"  # Mot de passe du Wi-Fi

# --- Reglages MQTT (HiveMQ gratuit, sans installer Mosquitto) ---
MQTT_BROKER = "broker.hivemq.com"
MQTT_PORT = 1883
MQTT_PREFIX = "amine_rfid_iot"          # Meme valeur que dans backend/.env
TOPIC_DEMANDE = MQTT_PREFIX + "/demande"
TOPIC_REPONSE = MQTT_PREFIX + "/reponse"
TOPIC_STATUS = MQTT_PREFIX + "/status"
TOPIC_COMMANDE = MQTT_PREFIX + "/commande"

APPAREIL_NOM = "ESP32_RFID"             # Nom envoye dans MongoDB
INTERVALLE_STATUS_MS = 60000            # Envoi du status chaque 1 minute (60 000 ms)

# --- Badges autorises en mode hors-ligne (secours si pas d'internet) ---
# Votre carte lue par test_carte.py : ['0xa3', '0xf7', '0xb', '0xad'] -> "A3 F7 0B AD"
BADGES_AUTORISES = [
    "A3 F7 0B AD",
]
