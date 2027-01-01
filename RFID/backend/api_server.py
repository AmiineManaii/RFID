# =====================================================================
# BACKEND FASTAPI + MQTT -> MONGODB ATLAS (base: iot)
# Collections utilisees :
#   1. badges       : Cartes RFID (autorisees, bloquees ou inconnues)
#   2. historique   : Tous les passages (ACCEPTE et REFUSE) + lat/long
#   3. esp32_status : Etat de connexion de l'ESP32 (CONNECTE / NON CONNECTE)
#   4. alertes      : Alertes de securite (tentatives refusees, etc.)
# =====================================================================
# Lancement :
#   pip install -r requirements.txt
#   uvicorn api_server:app --host 0.0.0.0 --port 8000 --reload
# =====================================================================

import os
import json
import threading
from datetime import datetime
from typing import Optional
from contextlib import asynccontextmanager

import paho.mqtt.client as mqtt
from pymongo import MongoClient, DESCENDING
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

# Charge backend/.env
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
load_dotenv(os.path.join(BASE_DIR, ".env"))

MONGO_URI = os.getenv("MONGO_URI")
DB_NAME = os.getenv("DB_NAME", "iot")
MQTT_BROKER = os.getenv("MQTT_BROKER", "broker.hivemq.com")
MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))
MQTT_PREFIX = os.getenv("MQTT_PREFIX", "amine_rfid_iot")

# Position fixe par defaut du lecteur RFID (ex: Labo A)
DEFAULT_POINT_ACCES = os.getenv("DEFAULT_POINT_ACCES", "Porte Principale")
DEFAULT_LAB_ZONE = os.getenv("DEFAULT_LAB_ZONE", "Laboratoire A - Systemes IoT")
DEFAULT_LAT = float(os.getenv("DEFAULT_LAT", "36.8065"))
DEFAULT_LNG = float(os.getenv("DEFAULT_LNG", "10.1815"))

TOPIC_DEMANDE = f"{MQTT_PREFIX}/demande"
TOPIC_REPONSE = f"{MQTT_PREFIX}/reponse"
TOPIC_STATUS = f"{MQTT_PREFIX}/status"
TOPIC_COMMANDE = f"{MQTT_PREFIX}/commande"

if not MONGO_URI:
    raise RuntimeError("MONGO_URI manquant dans backend/.env")

# --- Connexion MongoDB Atlas (4 collections) ---
mongo_client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=5000)
db = mongo_client[DB_NAME]

col_badges = db["badges"]
col_historique = db["historique"]
col_status = db["esp32_status"]
col_alertes = db["alertes"]
col_settings = db["settings"]

DEFAULT_SETTINGS = {
    "_id": "global",
    "push_notifications": True,
    "dark_mode": False,
    "alert_refused_attempts": True,
    "buzzer_active": True,
    "door_open_duration": 5,
}

# Badges initiaux ajoutes au demarrage (sans ecraser les modifications existantes)
BADGES_INITIAUX = [
    {
        "uid": "A3 F7 0B AD",
        "nom": "Carte principale",
        "prenom": "",
        "age": 0,
        "role": "Administrateur",
        "departement": "Laboratoire IoT",
        "autorise": True,
    },
]

# Compteur de refus consecutifs PAR CARTE (uid -> compteur)
_refus_par_carte = {}
_mqtt_client: Optional[mqtt.Client] = None


def get_settings_dict() -> dict:
    doc = col_settings.find_one({"_id": "global"})
    if not doc:
        col_settings.insert_one(dict(DEFAULT_SETTINGS))
        doc = dict(DEFAULT_SETTINGS)
    result = dict(DEFAULT_SETTINGS)
    result.update(doc)
    result.pop("_id", None)
    return result


def date_actuelle() -> str:
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def heure_actuelle() -> str:
    return datetime.now().strftime("%H:%M")


def normaliser_uid(uid: str) -> str:
    """Met l'UID en majuscules proprement (ex: 'A3 F7 0B AD')."""
    return " ".join(str(uid).replace(":", " ").strip().upper().split())


def serialiser(doc: dict) -> dict:
    """Convertit ObjectId en string pour JSON."""
    if not doc:
        return doc
    result = dict(doc)
    if "_id" in result:
        result["id"] = str(result.pop("_id"))
    return result


def initialiser_badges():
    """Ajoute les badges de depart s'ils n'existent pas encore."""
    for b in BADGES_INITIAUX:
        uid = normaliser_uid(b["uid"])
        if not col_badges.find_one({"uid": uid}):
            col_badges.insert_one({
                "uid": uid,
                "nom": b["nom"],
                "prenom": b["prenom"],
                "age": b["age"],
                "role": b["role"],
                "departement": b["departement"],
                "autorise": b["autorise"],
                "date_creation": date_actuelle(),
                "date_maj": date_actuelle(),
            })
            print(f"[INIT] Badge ajoute dans {DB_NAME}.badges : {uid}")


def ajouter_alerte(titre: str, description: str, severity: str, uid: str = ""):
    doc = {
        "titre": titre,
        "description": description,
        "severity": severity,  # 'critical', 'warning', 'info'
        "uid": uid,
        "date": date_actuelle(),
    }
    col_alertes.insert_one(doc)
    print(f"[ALERTE] ({severity}) {titre} | {uid}")


# =====================================================================
# LOGIQUE MQTT (ESP32 <-> Backend <-> MongoDB)
# =====================================================================

def traiter_demande_badge(client_mqtt, data: dict):
    """
    1. Cherche le badge dans 'badges'.
    2. Si inconnu, l'ajoute automatiquement comme bloque (autorise=False)
       pour que l'admin puisse remplir ses infos et l'autoriser dans Flutter.
    3. Sauvegarde TOUS les passages (ACCEPTE et REFUSE) dans 'historique' avec lat/long.
    4. Repond a l'ESP32 via MQTT.
    """
    global _refus_consecutifs

    uid = normaliser_uid(data.get("uid", ""))
    if not uid:
        return

    lat = float(data.get("latitude", DEFAULT_LAT))
    lng = float(data.get("longitude", DEFAULT_LNG))
    point_acces = str(data.get("point_acces", DEFAULT_POINT_ACCES))
    lab_zone = str(data.get("lab_zone", DEFAULT_LAB_ZONE))

    badge = col_badges.find_one({"uid": uid})

    if badge is None:
        # Carte jamais vue : on la sauvegarde automatiquement en 'bloque'
        badge = {
            "uid": uid,
            "nom": "Carte inconnue",
            "prenom": "",
            "age": None,
            "role": "Non attribue",
            "departement": "",
            "autorise": False,
            "date_creation": date_actuelle(),
            "date_maj": date_actuelle(),
        }
        col_badges.insert_one(badge)
        print(f"[NOUVELLE CARTE] Sauvegardee (bloquee) dans badges : {uid}")

    if badge.get("autorise", False) is True:
        autorise = True
        resultat = "ACCEPTE"
        _refus_par_carte[uid] = 0
    else:
        autorise = False
        resultat = "REFUSE"
        count = _refus_par_carte.get(uid, 0) + 1
        _refus_par_carte[uid] = count
        settings = get_settings_dict()
        if count >= 3:
            if settings.get("alert_refused_attempts", True):
                ajouter_alerte(
                    titre=f"Alerte Intrusion : carte refusee {count} fois",
                    description=f"La carte {uid} a ete refusee {count} fois de suite a {point_acces} ({lab_zone}).",
                    severity="critical",
                    uid=uid,
                )
            _refus_par_carte[uid] = 0

    nom_complet = " ".join(
        p for p in [badge.get("prenom", ""), badge.get("nom", "Inconnu")] if p
    ).strip() or "Inconnu"
    role = badge.get("role", "Non attribue")

    # Enregistre TOUT (ACCEPTE et REFUSE) dans la collection 'historique'
    doc_historique = {
        "uid": uid,
        "resultat": resultat,
        "nom": nom_complet,
        "role": role,
        "point_acces": point_acces,
        "lab_zone": lab_zone,
        "latitude": lat,
        "longitude": lng,
        "date": date_actuelle(),
        "heure": heure_actuelle(),
    }
    col_historique.insert_one(doc_historique)
    print(f"[HISTORIQUE] {doc_historique['date']} | {uid} | {resultat} | {nom_complet} | ({lat}, {lng})")

    # Reponse MQTT a l'ESP32 (inclut les parametres buzzer & duree)
    settings = get_settings_dict()
    reponse = {
        "uid": uid,
        "autorise": autorise,
        "resultat": resultat,
        "nom": nom_complet,
        "buzzer_active": settings.get("buzzer_active", True),
        "duree_ms": int(settings.get("door_open_duration", 5)) * 1000,
    }
    client_mqtt.publish(TOPIC_REPONSE, json.dumps(reponse))


def traiter_status(data: dict):
    """Met a jour l'etat CONNECTE / NON CONNECTE de l'ESP32."""
    appareil = str(data.get("appareil", "ESP32_RFID"))
    status = str(data.get("status", "CONNECTE")).upper()
    ip_esp = str(data.get("ip", ""))

    doc_status = {
        "appareil": appareil,
        "status": status,
        "ip": ip_esp,
        "date": date_actuelle(),
    }
    col_status.insert_one(doc_status)
    print(f"[STATUS ESP32] {doc_status['date']} | {appareil} | {status} | IP: {ip_esp}")


def sur_connexion(client_mqtt, userdata, flags, reason_code, properties=None):
    if reason_code == 0:
        print(f"[MQTT] Connecte a {MQTT_BROKER}:{MQTT_PORT}")
        client_mqtt.subscribe(TOPIC_DEMANDE)
        client_mqtt.subscribe(TOPIC_STATUS)
    else:
        print(f"[MQTT] Echec connexion, code : {reason_code}")


def sur_message(client_mqtt, userdata, msg):
    try:
        data = json.loads(msg.payload.decode("utf-8"))
    except Exception:
        print("[MQTT] Message invalide ignore :", msg.payload)
        return

    if msg.topic == TOPIC_DEMANDE:
        traiter_demande_badge(client_mqtt, data)
    elif msg.topic == TOPIC_STATUS:
        traiter_status(data)


def demarrer_mqtt():
    global _mqtt_client
    try:
        client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
    except AttributeError:
        client = mqtt.Client()

    client.on_connect = sur_connexion
    client.on_message = sur_message
    client.connect(MQTT_BROKER, MQTT_PORT, keepalive=60)
    _mqtt_client = client
    client.loop_forever()


# =====================================================================
# API REST FASTAPI (pour l'application Flutter)
# =====================================================================

@asynccontextmanager
async def lifespan(app: FastAPI):
    mongo_client.admin.command("ping")
    print(f"[MONGO] Connecte a MongoDB Atlas (base: {DB_NAME})")
    initialiser_badges()
    thread = threading.Thread(target=demarrer_mqtt, daemon=True)
    thread.start()
    yield
    if _mqtt_client:
        _mqtt_client.disconnect()


app = FastAPI(title="LabGuard RFID API", version="1.0.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class BadgeCreate(BaseModel):
    uid: str
    nom: str
    prenom: Optional[str] = ""
    age: Optional[int] = None
    role: Optional[str] = "Membre"
    departement: Optional[str] = ""
    autorise: bool = True


class BadgeUpdate(BaseModel):
    nom: Optional[str] = None
    prenom: Optional[str] = None
    age: Optional[int] = None
    role: Optional[str] = None
    departement: Optional[str] = None
    autorise: Optional[bool] = None


@app.get("/")
def root():
    return {"service": "LabGuard RFID API", "status": "ok"}


@app.get("/status")
def get_esp32_status():
    """Retourne le dernier etat connu de l'ESP32."""
    doc = col_status.find_one(sort=[("_id", DESCENDING)])
    if not doc:
        return {
            "appareil": "ESP32_RFID",
            "status": "NON CONNECTE",
            "ip": "",
            "date": "",
            "connecte": False,
        }
    data = serialiser(doc)
    data["connecte"] = data.get("status", "").upper() == "CONNECTE"
    return data


@app.get("/badges")
def get_badges():
    """Liste tous les badges RFID (autorises, bloques et inconnus)."""
    docs = list(col_badges.find().sort("date_maj", DESCENDING))
    return [serialiser(d) for d in docs]


@app.post("/badges")
def create_or_update_badge(badge: BadgeCreate):
    """Ajoute ou met a jour un badge RFID."""
    uid = normaliser_uid(badge.uid)
    if not uid:
        raise HTTPException(status_code=400, detail="UID invalide")

    now = date_actuelle()
    existing = col_badges.find_one({"uid": uid})
    payload = {
        "uid": uid,
        "nom": badge.nom.strip(),
        "prenom": (badge.prenom or "").strip(),
        "age": badge.age,
        "role": (badge.role or "Membre").strip(),
        "departement": (badge.departement or "").strip(),
        "autorise": badge.autorise,
        "date_maj": now,
    }
    if existing:
        col_badges.update_one({"uid": uid}, {"$set": payload})
    else:
        payload["date_creation"] = now
        col_badges.insert_one(payload)

    doc = col_badges.find_one({"uid": uid})
    return serialiser(doc)


@app.put("/badges/{uid}")
def update_badge(uid: str, badge: BadgeUpdate):
    """Modifie un badge (nom, prenom, age, role, autorise/bloque)."""
    uid_norm = normaliser_uid(uid)
    existing = col_badges.find_one({"uid": uid_norm})
    if not existing:
        raise HTTPException(status_code=404, detail="Badge introuvable")

    updates = {k: v for k, v in badge.model_dump().items() if v is not None}
    updates["date_maj"] = date_actuelle()
    col_badges.update_one({"uid": uid_norm}, {"$set": updates})

    doc = col_badges.find_one({"uid": uid_norm})
    return serialiser(doc)


@app.delete("/badges/{uid}")
def delete_badge(uid: str):
    """Supprime un badge de la collection 'badges'."""
    uid_norm = normaliser_uid(uid)
    res = col_badges.delete_one({"uid": uid_norm})
    if res.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Badge introuvable")
    return {"deleted": True, "uid": uid_norm}


@app.get("/historique")
def get_historique(limit: int = 100):
    """Retourne l'historique complet des passages (ACCEPTE et REFUSE)."""
    docs = list(col_historique.find().sort("_id", DESCENDING).limit(limit))
    return [serialiser(d) for d in docs]


@app.get("/alertes")
def get_alertes(limit: int = 50):
    """Retourne les alertes enregistrees."""
    docs = list(col_alertes.find().sort("_id", DESCENDING).limit(limit))
    return [serialiser(d) for d in docs]


@app.delete("/alertes")
def clear_alertes():
    """Efface toutes les alertes."""
    col_alertes.delete_many({})
    return {"cleared": True}


class SettingsUpdate(BaseModel):
    push_notifications: Optional[bool] = None
    dark_mode: Optional[bool] = None
    alert_refused_attempts: Optional[bool] = None
    buzzer_active: Optional[bool] = None
    door_open_duration: Optional[int] = None


@app.get("/settings")
def api_get_settings():
    """Retourne les parametres actuels du systeme."""
    return get_settings_dict()


@app.put("/settings")
def api_update_settings(payload: SettingsUpdate):
    """Met a jour les parametres du systeme dans MongoDB."""
    updates = {k: v for k, v in payload.model_dump().items() if v is not None}
    if updates:
        col_settings.update_one(
            {"_id": "global"},
            {"$set": updates},
            upsert=True,
        )
    return get_settings_dict()


@app.post("/porte/{action}")
def commander_porte(action: str, uid: Optional[str] = None):
    """Envoie une commande ouvrir/fermer a l'ESP32 via MQTT.
    Si action == 'ouvrir' et qu'un uid est fourni, refuse (403) si la carte est inconnue ou bloquee.
    """
    action = action.lower()
    if action not in ("ouvrir", "fermer"):
        raise HTTPException(status_code=400, detail="Action invalide (ouvrir ou fermer)")

    if action == "ouvrir" and uid:
        uid_norm = normaliser_uid(uid)
        badge = col_badges.find_one({"uid": uid_norm})
        if not badge or badge.get("autorise", False) is not True:
            raise HTTPException(
                status_code=403,
                detail="Badge inconnu ou bloque : ouverture refusee",
            )

    settings = get_settings_dict()
    if _mqtt_client:
        _mqtt_client.publish(
            TOPIC_COMMANDE,
            json.dumps({
                "action": action,
                "uid": normaliser_uid(uid) if uid else "",
                "buzzer_active": settings.get("buzzer_active", True),
                "duree_ms": int(settings.get("door_open_duration", 5)) * 1000,
                "date": date_actuelle(),
            }),
        )
    return {"action": action, "envoye": _mqtt_client is not None}
