# =====================================================================
# PROGRAMME PRINCIPAL : CONTROLE D'ACCES RFID + MQTT + MONGODB ATLAS
# =====================================================================
# Fonctionnement :
#   1. Au demarrage : l'ESP32 se connecte au Wi-Fi puis au broker MQTT
#      (broker.hivemq.com) et affiche "CONNECTE" ou "NON CONNECTE".
#   2. Chaque 1 minute : l'ESP32 envoie son status via MQTT (enregistre
#      dans MongoDB Atlas : base "iot", collection "rfid").
#      En cas de coupure brutale, le broker envoie "NON CONNECTE" (Last Will).
#   3. Quand on appuie sur le bouton poussoir :
#        - Le systeme demande de passer la carte devant le lecteur RFID.
#        - L'UID est envoye par MQTT au backend qui verifie dans MongoDB
#          et enregistre TOUT l'historique (ACCEPTE et REFUSE).
#   4. Reponse materielle :
#        - ACCEPTE : LED verte + 1 bip LONG + servo ouvre/referme
#        - REFUSE  : LED rouge + 3 bips COURTS + servo reste ferme
# =====================================================================

import time
import config
from hardware import Materiel
from mfrc522 import MFRC522
from reseau import ReseauMQTT


def verifier_badge(reseau, uid):
    """
    Verifie le badge via MQTT -> Backend -> MongoDB Atlas.
    Si pas d'internet, utilise la liste locale config.BADGES_AUTORISES.
    """
    # 1. Verification en ligne via MQTT (+ enregistrement historique en base)
    resultat = reseau.verifier_badge_mqtt(uid)
    if resultat is not None:
        return resultat  # (autorise: bool, nom: str)

    # 2. Mode secours hors-ligne si pas d'internet ou backend arrete
    if uid in config.BADGES_AUTORISES:
        return True, "Autorise (mode local)"
    return False, "Inconnu (hors-ligne)"


def attendre_badge(hw, rfid, delai_max_ms):
    """
    Attend qu'une carte RFID soit passee devant le lecteur pendant delai_max_ms.
    La LED verte clignote doucement pendant l'attente.
    """
    print("Passez votre carte devant le lecteur RFID...")
    debut = time.ticks_ms()
    dernier_clignotement = debut
    etat_led = 0

    while time.ticks_diff(time.ticks_ms(), debut) < delai_max_ms:
        # Clignotement doux de la LED verte toutes les 300 ms
        maintenant = time.ticks_ms()
        if time.ticks_diff(maintenant, dernier_clignotement) >= 300:
            etat_led = 1 - etat_led
            hw.led_verte.value(etat_led)
            dernier_clignotement = maintenant

        # Lecture du badge RFID
        uid = rfid.lire_uid()
        if uid is not None:
            hw.eteindre_leds()
            return uid

        time.sleep_ms(50)

    # Temps ecoule : aucune carte detectee
    hw.eteindre_leds()
    return None


def main():
    # 1. Initialisation du materiel (LEDs, buzzer, servo, bouton)
    hw = Materiel()

    # 2. Initialisation du lecteur RFID MFRC522
    rfid = MFRC522(
        sck=config.SCK_PIN,
        mosi=config.MOSI_PIN,
        miso=config.MISO_PIN,
        rst=config.RST_PIN,
        cs=config.SS_PIN,
    )

    # 3. Connexion Wi-Fi + MQTT et premier envoi du status
    reseau = ReseauMQTT()
    if reseau.connecter():
        reseau.envoyer_status()
    dernier_status_ms = time.ticks_ms()

    print("==============================================")
    print("  SYSTEME DE CONTROLE D'ACCES RFID (MQTT)")
    print("==============================================")
    print("Version puce MFRC522 :", hex(rfid.version()))
    print("Internet :", "CONNECTE" if reseau.est_connecte() else "NON CONNECTE")
    print("MQTT     :", "CONNECTE" if reseau.mqtt_ok else "NON CONNECTE")
    print("Appuyez sur le bouton poussoir pour scanner un badge.")

    # 4. Boucle principale
    while True:
        maintenant = time.ticks_ms()

        # Envoi automatique du status chaque 1 minute (60 000 ms)
        if time.ticks_diff(maintenant, dernier_status_ms) >= config.INTERVALLE_STATUS_MS:
            dernier_status_ms = maintenant
            reseau.envoyer_status()

        # Verification des commandes a distance depuis l'application Flutter (ouvrir / fermer)
        cmd = reseau.lire_commande()
        if cmd == "ouvrir":
            print("\n--- Commande Flutter : OUVRIR LA PORTE ---")
            hw.led_rouge.value(0)
            hw.led_verte.value(1)
            hw.bip(config.FREQ_BIP_ACCEPTE, config.BIP_LONG_MS)
            hw.placer_servo(config.SERVO_ANGLE_OUVERT)
        elif cmd == "fermer":
            print("\n--- Commande Flutter : FERMER LA PORTE ---")
            hw.placer_servo(config.SERVO_ANGLE_FERME)
            hw.eteindre_leds()

        # Verification du clic sur le bouton poussoir
        if hw.bouton_appuye():
            print("\n--- Bouton appuye ! ---")
            hw.attendre_relachement_bouton()

            # Demande de passer la carte devant le lecteur
            uid = attendre_badge(hw, rfid, config.DELAI_ATTENTE_CARTE_MS)

            if uid is None:
                print("Temps ecoule : aucune carte detectee.")
            else:
                print("Badge detecte :", uid)
                autorise, nom = verifier_badge(reseau, uid)

                if autorise:
                    hw.acces_accepte(f"{uid} ({nom})")
                else:
                    hw.acces_refuse(f"{uid} ({nom})")

            print("Appuyez sur le bouton poussoir pour un nouveau scan.")

        time.sleep_ms(20)


if __name__ == "__main__":
    main()
