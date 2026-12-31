# =====================================================================
# BACKEND PYTHON MQTT -> MONGODB ATLAS (base: iot, collection: rfid)
# =====================================================================
# Broker MQTT gratuit en ligne : broker.hivemq.com (port 1883)
#
# Les 3 topics MQTT utilises :
#   1. <prefix>/demande  (ESP32 -> Backend) : envoie l'UID du badge scanne
#   2. <prefix>/reponse  (Backend -> ESP32) : renvoie ACCEPTE ou REFUSE
#   3. <prefix>/status   (ESP32 -> Backend) : envoie CONNECTE chaque 1 min
#                        (+ NON CONNECTE automatique via Last Will)
# =====================================================================

import os
import json
from datetime import datetime
import paho.mqtt.client as mqtt
from pymongo import MongoClient
from dotenv import load_dotenv

# Charge backend/.env meme si le script est lance depuis la racine
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
load_dotenv(os.path.join(BASE_DIR, ".env"))

MONGO_URI = os.getenv("MONGO_URI")
DB_NAME = os.getenv("DB_NAME", "iot")
COLLECTION_NAME = os.getenv("COLLECTION_NAME", "rfid")
MQTT_BROKER = os.getenv("MQTT_BROKER", "broker.hivemq.com")
MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))
MQTT_PREFIX = os.getenv("MQTT_PREFIX", "amine_rfid_iot")

TOPIC_DEMANDE = f"{MQTT_PREFIX}/demande"
TOPIC_REPONSE = f"{MQTT_PREFIX}/reponse"
TOPIC_STATUS = f"{MQTT_PREFIX}/status"

# Badges autorises ajoutes automatiquement dans MongoDB au demarrage
BADGES_INITIAUX = [
    {"uid": "A3 F7 0B AD", "nom": "Carte principale", "autorise": True},
]

if not MONGO_URI:
    raise RuntimeError("MONGO_URI manquant dans backend/.env")

# --- Connexion a MongoDB Atlas ---
mongo_client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=5000)
db = mongo_client[DB_NAME]
collection = db[COLLECTION_NAME]


def date_actuelle():
    """Retourne la date et l'heure actuelles en texte lisible."""
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def normaliser_uid(uid):
    """Met l'UID en majuscules proprement (ex: 'A3 F7 0B AD')."""
    return " ".join(str(uid).strip().upper().split())


def initialiser_badges():
    """Enregistre les badges autorises de depart dans MongoDB (sans doublon)."""
    for b in BADGES_INITIAUX:
        uid = normaliser_uid(b["uid"])
        collection.update_one(
            {"uid": uid, "type": {"$nin": ["historique", "status"]}},
            {"$set": {
                "type": "badge",
                "uid": uid,
                "nom": b["nom"],
                "autorise": b["autorise"],
                "date_maj": date_actuelle(),
            }},
            upsert=True,
        )
        print(f"[INIT] Badge autorise assure dans {DB_NAME}.{COLLECTION_NAME} : {uid}")


def traiter_demande_badge(client_mqtt, data):
    """Verifie le badge dans MongoDB, enregistre l'historique et repond a l'ESP32."""
    uid = normaliser_uid(data.get("uid", ""))
    if not uid:
        return

    badge = collection.find_one({
        "uid": uid,
        "type": {"$nin": ["historique", "status"]},
    })

    if badge and badge.get("autorise", True) is True:
        autorise = True
        resultat = "ACCEPTE"
        nom = badge.get("nom", "Autorise")
    else:
        autorise = False
        resultat = "REFUSE"
        nom = badge.get("nom", "Inconnu") if badge else "Inconnu"

    # Enregistre TOUS les passages (ACCEPTE et REFUSE) dans MongoDB Atlas
    doc_historique = {
        "type": "historique",
        "uid": uid,
        "resultat": resultat,
        "nom": nom,
        "date": date_actuelle(),
    }
    collection.insert_one(doc_historique)
    print(f"[HISTORIQUE] {doc_historique['date']} | {uid} | {resultat} | {nom}")

    # Envoie la reponse a l'ESP32 via MQTT
    reponse = {
        "uid": uid,
        "autorise": autorise,
        "resultat": resultat,
        "nom": nom,
    }
    client_mqtt.publish(TOPIC_REPONSE, json.dumps(reponse))


def traiter_status(data):
    """Enregistre le status CONNECTE / NON CONNECTE de l'ESP32 dans MongoDB."""
    appareil = str(data.get("appareil", "ESP32_RFID"))
    status = str(data.get("status", "CONNECTE")).upper()
    ip_esp = str(data.get("ip", ""))

    doc_status = {
        "type": "status",
        "appareil": appareil,
        "status": status,
        "ip": ip_esp,
        "date": date_actuelle(),
    }
    collection.insert_one(doc_status)
    print(f"[STATUS ESP32] {doc_status['date']} | {appareil} | {status} | IP: {ip_esp}")


def sur_connexion(client_mqtt, userdata, flags, reason_code, properties=None):
    """Appele automatiquement quand la connexion MQTT reussit."""
    if reason_code == 0:
        print(f"[MQTT] Connecte a {MQTT_BROKER}:{MQTT_PORT}")
        client_mqtt.subscribe(TOPIC_DEMANDE)
        client_mqtt.subscribe(TOPIC_STATUS)
        print(f"[MQTT] Abonne a : {TOPIC_DEMANDE}")
        print(f"[MQTT] Abonne a : {TOPIC_STATUS}")
    else:
        print(f"[MQTT] Echec connexion, code : {reason_code}")


def sur_message(client_mqtt, userdata, msg):
    """Appele automatiquement a chaque message MQTT recu."""
    try:
        data = json.loads(msg.payload.decode("utf-8"))
    except Exception:
        print("[MQTT] Message invalide ignore :", msg.payload)
        return

    if msg.topic == TOPIC_DEMANDE:
        traiter_demande_badge(client_mqtt, data)
    elif msg.topic == TOPIC_STATUS:
        traiter_status(data)


def main():
    print("==============================================")
    print("  BACKEND MQTT -> MONGODB ATLAS")
    print(f"  Base : {DB_NAME} | Collection : {COLLECTION_NAME}")
    print(f"  Broker MQTT : {MQTT_BROKER}:{MQTT_PORT}")
    print("==============================================")

    # 1. Test connexion MongoDB + ajout de la carte autorisee
    mongo_client.admin.command("ping")
    print("[MONGO] Connecte a MongoDB Atlas !")
    initialiser_badges()

    # 2. Connexion au broker MQTT (compatible paho-mqtt v1 et v2)
    try:
        client_mqtt = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
    except AttributeError:
        client_mqtt = mqtt.Client()

    client_mqtt.on_connect = sur_connexion
    client_mqtt.on_message = sur_message

    client_mqtt.connect(MQTT_BROKER, MQTT_PORT, keepalive=60)
    print("[MQTT] En attente des messages de l'ESP32 (Ctrl+C pour arreter)...")
    client_mqtt.loop_forever()


if __name__ == "__main__":
    main()
