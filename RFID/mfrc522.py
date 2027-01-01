# =====================================================================
# LECTEUR RFID MFRC522 (version simple pour ESP32 - MicroPython)
# Basee sur le code qui fonctionne deja dans tests/lecteur.py
# =====================================================================

from machine import Pin, SPI
import time


class MFRC522:
    """Pilote simple pour lire l'UID d'un badge RFID avec un module MFRC522."""

    def __init__(self, sck, mosi, miso, rst, cs):
        # 1. Configuration du bus SPI (100 kHz = tres stable avec des fils Dupont)
        self.spi = SPI(
            2,
            baudrate=100000,
            polarity=0,
            phase=0,
            sck=Pin(sck),
            mosi=Pin(mosi),
            miso=Pin(miso),
        )
        # 2. Broches de selection (CS) et de reinitialisation (RST)
        self.cs = Pin(cs, Pin.OUT, value=1)
        self.rst = Pin(rst, Pin.OUT, value=1)

        # 3. Demarrage du module RFID
        self.relancer()

    def _ecrire_reg(self, registre, valeur):
        """Ecrit une valeur dans un registre interne du MFRC522."""
        self.cs.value(0)
        self.spi.write(bytes([(registre << 1) & 0x7E, valeur]))
        self.cs.value(1)

    def _lire_reg(self, registre):
        """Lit la valeur d'un registre interne du MFRC522."""
        tx = bytes([((registre << 1) & 0x7E) | 0x80, 0])
        rx = bytearray(2)
        self.cs.value(0)
        self.spi.write_readinto(tx, rx)
        self.cs.value(1)
        return rx[1]

    def version(self):
        """Retourne le numero de version de la puce (normalement 0x91 ou 0x92)."""
        return self._lire_reg(0x37)

    def initialiser(self):
        """Configure les parametres de base du MFRC522 et active l'antenne."""
        self._ecrire_reg(0x01, 0x0F)    # Reset logiciel
        time.sleep_ms(50)

        self._ecrire_reg(0x2A, 0x8D)    # Reglage du timer interne
        self._ecrire_reg(0x2B, 0x3E)
        self._ecrire_reg(0x2C, 0x00)
        self._ecrire_reg(0x2D, 30)

        self._ecrire_reg(0x15, 0x40)    # Modulation 100% ASK
        self._ecrire_reg(0x11, 0x3D)    # ModeReg (sert aussi de temoin de stabilite)
        self._ecrire_reg(0x26, 0x70)    # Gain de reception maximal

        # Allume l'antenne (active les bits TX1 et TX2 du registre 0x14)
        self._ecrire_reg(0x14, self._lire_reg(0x14) | 0x03)
        time.sleep_ms(100)

    def est_stable(self):
        """Verifie que la puce ne s'est pas redemarree et que l'antenne est active."""
        mode_ok = self._lire_reg(0x11) == 0x3D
        antenne_ok = (self._lire_reg(0x14) & 0x03) == 0x03
        return mode_ok and antenne_ok

    def relancer(self, max_essais=5):
        """Reinitialise proprement le module RFID jusqu'a ce qu'il soit stable."""
        for essai in range(1, max_essais + 1):
            self.rst.value(0)
            time.sleep_ms(100)
            self.rst.value(1)
            time.sleep_ms(50)
            self.initialiser()

            if self.est_stable():
                print("Lecteur RFID pret (essai", essai, ")")
                return True

            time.sleep_ms(200)

        print("ERREUR : lecteur RFID instable. Verifiez le cablage et le 3.3V.")
        return False

    def _echange(self, donnees, nb_bits):
        """Envoie une commande au badge et retourne sa reponse (ou None)."""
        self._ecrire_reg(0x01, 0x00)    # Stop commande en cours
        self._ecrire_reg(0x04, 0x7F)    # Efface les drapeaux d'interruption
        self._ecrire_reg(0x0A, 0x80)    # Vide la memoire tampon (FIFO)

        for octet in donnees:
            self._ecrire_reg(0x09, octet)

        self._ecrire_reg(0x01, 0x0C)    # Commande Transceive (envoi + reception)
        self._ecrire_reg(0x0D, 0x80 | nb_bits)

        debut = time.ticks_ms()
        irq = 0
        while time.ticks_diff(time.ticks_ms(), debut) < 100:
            irq = self._lire_reg(0x04)
            if irq & 0x31:
                break

        self._ecrire_reg(0x0D, 0x00)

        # Si pas de reponse ou erreur de transmission
        if not (irq & 0x20) or (self._lire_reg(0x06) & 0x1B):
            return None

        nb_recus = self._lire_reg(0x0A)
        return [self._lire_reg(0x09) for _ in range(nb_recus)]

    def lire_uid(self):
        """
        Cherche un badge devant le lecteur.
        Retourne son UID en texte (ex: 'A1 B2 C3 D4'), ou None s'il n'y a pas de badge.
        """
        # Si le lecteur a redemarre (petite chute de tension), on le relance
        if not self.est_stable():
            self.relancer(max_essais=3)

        # Etape 1 : demander si une carte est presente (commande REQALL = 0x52)
        if not self._echange([0x52], 7):
            return None

        # Etape 2 : lire l'identifiant unique de la carte (anticollision = 0x93 0x20)
        reponse = self._echange([0x93, 0x20], 0)
        if not reponse or len(reponse) != 5:
            return None

        # Etape 3 : verifier l'integrite des donnees (XOR des 4 octets = 5e octet)
        controle = reponse[0] ^ reponse[1] ^ reponse[2] ^ reponse[3]
        if controle != reponse[4]:
            return None

        # Retourne l'UID lisible, ex: "A1 B2 C3 D4"
        return " ".join("{:02X}".format(b) for b in reponse[:4])
    
    
    def calcul_crc(self, donnees):
        self._ecrire_reg(0x01, 0x00)
        self._ecrire_reg(0x05, 0x04)
        self._ecrire_reg(0x0A, 0x80)

        for b in donnees:
            self._ecrire_reg(0x09, b)

        self._ecrire_reg(0x01, 0x03)

        debut = time.ticks_ms()
        while time.ticks_diff(time.ticks_ms(), debut) < 100:
            if self._lire_reg(0x05) & 0x04:
                crc = [
                    self._lire_reg(0x22),
                    self._lire_reg(0x21)
                ]
                self._ecrire_reg(0x01, 0x00)
                return crc

        self._ecrire_reg(0x01, 0x00)
        return None

    def selectionner_badge(self, uid):
        bcc = uid[0] ^ uid[1] ^ uid[2] ^ uid[3]
        commande = [0x93, 0x70] + list(uid) + [bcc]
        crc = self.calcul_crc(commande)

        if crc is None:
            return None

        reponse = self._echange(commande + crc, 0)

        if reponse and len(reponse) >= 3:
            return reponse[0]

        return None

    def authentifier(self, bloc, uid, cle=None):
        if cle is None:
            cle = [0xFF] * 6

        donnees = [0x60, bloc] + list(cle) + list(uid)

        self._ecrire_reg(0x01, 0x00)
        self._ecrire_reg(0x04, 0x7F)
        self._ecrire_reg(0x0A, 0x80)

        for b in donnees:
            self._ecrire_reg(0x09, b)

        self._ecrire_reg(0x01, 0x0E)

        debut = time.ticks_ms()

        while time.ticks_diff(time.ticks_ms(), debut) < 100:
            irq = self._lire_reg(0x04)

            if irq & 0x10:
                break

            if irq & 0x01:
                return False
        else:
            return False

        return bool(self._lire_reg(0x08) & 0x08)

    def lire_bloc(self, bloc):
        commande = [0x30, bloc]
        crc = self.calcul_crc(commande)

        if crc is None:
            return None

        reponse = self._echange(commande + crc, 0)

        if reponse is None or len(reponse) != 18:
            return None

        crc_attendu = self.calcul_crc(reponse[:16])

        if crc_attendu != reponse[16:18]:
            return None

        return reponse[:16]

    def arreter_authentification(self):
        self._ecrire_reg(
            0x08,
            self._lire_reg(0x08) & 0xF7
        )
