
from mfrc522 import MFRC522
import time

rfid = MFRC522(
    sck=18,
    mosi=23,
    miso=19,
    rst=21,
    cs=5
)

KEY_DEFAULT = [0xFF] * 6

print("Approche le badge...")

while True:
    uid_text = rfid.lire_uid()

    if uid_text == "A3 F7 0B AD":

        uid = bytes.fromhex(uid_text)

        print("\nBadge reconnu :", uid_text)

        sak = rfid.selectionner_badge(uid)
        print("SAK :", sak)

        # Secteur 1 : blocs 4, 5 et 6
        if rfid.authentifier(4, uid, KEY_DEFAULT):

            for bloc in [4, 5, 6]:
                donnees = rfid.lire_bloc(bloc)

                if donnees is not None:
                    print("Bloc", bloc, ":", donnees)
                else:
                    print("Erreur lecture bloc", bloc)

            rfid.arreter_authentification()

        else:
            print("Echec authentification secteur 1")

        # Secteur 2 : blocs 8 et 9
        if rfid.authentifier(8, uid, KEY_DEFAULT):

            for bloc in [8, 9]:
                donnees = rfid.lire_bloc(bloc)

                if donnees is not None:
                    print("Bloc", bloc, ":", donnees)
                else:
                    print("Erreur lecture bloc", bloc)

            rfid.arreter_authentification()

        else:
            print("Echec authentification secteur 2")

        time.sleep(2)

    time.sleep(0.2)
