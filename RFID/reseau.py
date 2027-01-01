# =====================================================================
# GESTION DU WI-FI ET DE MQTT (ESP32 -> HiveMQ -> Backend -> MongoDB)
# =====================================================================

import network
import time
import json
import machine
import ubinascii
import config

try:
    from umqtt.simple import MQTTClient
except ImportError:
    MQTTClient = None


class ReseauMQTT:
    """Connecte l'ESP32 au Wi-Fi et echange des messages MQTT avec le backend."""

    def __init__(self):
        self.wlan = network.WLAN(network.STA_IF)
        self.wlan.active(True)
        self.client = None
        self.mqtt_ok = False
        self._reponse = None
        self._uid_attendu = None
        self._commande = None

        # Identifiant unique pour eviter tout conflit sur broker.hivemq.com
        id_puce = ubinascii.hexlify(machine.unique_id()).decode()
        self.client_id = config.APPAREIL_NOM + "_" + id_puce

    def est_connecte(self):
        """Retourne True si l'ESP32 est connecte au Wi-Fi."""
        return self.wlan.isconnected()

    def adresse_ip(self):
        """Retourne l'adresse IP locale de l'ESP32."""
        if self.est_connecte():
            return self.wlan.ifconfig()[0]
        return ""

    def connecter_wifi(self, max_secondes=10):
        """Connecte l'ESP32 au Wi-Fi et affiche CONNECTE / NON CONNECTE."""
        if config.WIFI_SSID == "VOTRE_NOM_WIFI":
            print("Internet : NON CONNECTE (configurez WIFI_SSID dans config.py)")
            return False

        if self.est_connecte():
            print("Internet : CONNECTE (IP :", self.adresse_ip(), ")")
            return True

        print("Connexion au Wi-Fi :", config.WIFI_SSID, "...")
        try:
            # Annule une eventuelle tentative precedente pour eviter "Wifi Internal State Error"
            try:
                self.wlan.disconnect()
            except Exception:
                pass
            time.sleep_ms(100)
            self.wlan.connect(config.WIFI_SSID, config.WIFI_PASSWORD)
        except OSError as e:
            print("Internet : NON CONNECTE ->", e)
            return False

        for _ in range(max_secondes * 2):
            if self.est_connecte():
                print("Internet : CONNECTE (IP :", self.adresse_ip(), ")")
                return True
            time.sleep_ms(500)

        # Stoppe proprement la tentative qui a echoue
        try:
            self.wlan.disconnect()
        except Exception:
            pass
        print("Internet : NON CONNECTE")
        return False

    def _sur_message(self, topic, msg):
        """Appele automatiquement quand le backend publie sur TOPIC_REPONSE ou TOPIC_COMMANDE."""
        try:
            topic_str = topic.decode("utf-8") if isinstance(topic, bytes) else str(topic)
            data = json.loads(msg.decode("utf-8"))
            if topic_str == config.TOPIC_COMMANDE:
                action = str(data.get("action", "")).lower()
                if action in ("ouvrir", "fermer"):
                    self._commande = action
            elif data.get("uid") == self._uid_attendu:
                self._reponse = data
        except Exception as e:
            print("Message MQTT invalide :", e)

    def lire_commande(self):
        """Verifie si une commande 'ouvrir' ou 'fermer' a ete recue depuis Flutter."""
        if not self.mqtt_ok or self.client is None:
            return None
        try:
            self.client.check_msg()
        except Exception as e:
            print("Erreur lecture commande MQTT ->", e)
            self.mqtt_ok = False
            return None
        if self._commande is not None:
            cmd = self._commande
            self._commande = None
            return cmd
        return None

    def connecter_mqtt(self):
        """Connecte l'ESP32 au broker HiveMQ et configure le Last Will (LWT)."""
        if MQTTClient is None:
            print("Module umqtt.simple manquant ! Lancez :")
            print("mpremote connect COM3 mip install umqtt.simple")
            self.mqtt_ok = False
            return False

        if not self.est_connecte():
            self.mqtt_ok = False
            return False

        try:
            self.client = MQTTClient(
                client_id=self.client_id,
                server=config.MQTT_BROKER,
                port=config.MQTT_PORT,
                keepalive=90,  # > 60 s (car on envoie le status chaque 1 minute)
            )
            # Last Will : si l'ESP32 perd internet, le broker publie NON CONNECTE
            lwt = json.dumps({
                "appareil": config.APPAREIL_NOM,
                "status": "NON CONNECTE",
                "ip": "",
            })
            self.client.set_last_will(config.TOPIC_STATUS, lwt)
            self.client.set_callback(self._sur_message)
            self.client.connect()
            self.client.subscribe(config.TOPIC_REPONSE)
            self.client.subscribe(config.TOPIC_COMMANDE)
            self.mqtt_ok = True
            print("MQTT : CONNECTE a", config.MQTT_BROKER)
            return True
        except Exception as e:
            print("MQTT : NON CONNECTE ->", e)
            self.mqtt_ok = False
            return False

    def connecter(self):
        """Connecte le Wi-Fi puis MQTT."""
        if not self.connecter_wifi():
            self.mqtt_ok = False
            return False
        return self.connecter_mqtt()

    def envoyer_status(self):
        """Envoie le status CONNECTE chaque 1 minute (et se reconnecte si besoin)."""
        if not self.est_connecte():
            print("Status : NON CONNECTE")
            self.connecter()

        if not self.est_connecte():
            return False

        if not self.mqtt_ok or self.client is None:
            if not self.connecter_mqtt():
                return False

        payload = json.dumps({
            "appareil": config.APPAREIL_NOM,
            "status": "CONNECTE",
            "ip": self.adresse_ip(),
        })
        try:
            self.client.publish(config.TOPIC_STATUS, payload)
            print("Status envoye (MQTT) : CONNECTE")
            return True
        except Exception as e:
            print("Erreur envoi status MQTT ->", e)
            self.mqtt_ok = False
            return False

    def verifier_badge_mqtt(self, uid, timeout_ms=5000):
        """
        Envoie l'UID au backend via MQTT et attend la reponse (ACCEPTE / REFUSE).
        Le backend enregistre AUTOMATIQUEMENT l'historique dans MongoDB Atlas.

        Retourne :
          - (True, nom)  si ACCEPTE
          - (False, nom) si REFUSE
          - None         si MQTT/internet inaccessible ou pas de reponse
        """
        if not self.est_connecte() or not self.mqtt_ok or self.client is None:
            print("Internet/MQTT : NON CONNECTE (verification locale)")
            return None

        self._reponse = None
        self._uid_attendu = uid

        try:
            demande = json.dumps({"uid": uid})
            self.client.publish(config.TOPIC_DEMANDE, demande)

            debut = time.ticks_ms()
            while time.ticks_diff(time.ticks_ms(), debut) < timeout_ms:
                self.client.check_msg()
                if self._reponse is not None:
                    autorise = bool(self._reponse.get("autorise", False))
                    nom = self._reponse.get("nom", "")
                    return autorise, nom
                time.sleep_ms(50)

            print("Aucune reponse du backend MQTT (verifiez mqtt_server.py).")
            return None
        except Exception as e:
            print("Erreur MQTT ->", e)
            self.mqtt_ok = False
            return None
        finally:
            self._uid_attendu = None
