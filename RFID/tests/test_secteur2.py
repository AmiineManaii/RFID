from mfrc522 import MFRC522
import time

rfid = MFRC522(
    sck=18,
    mosi=23,
    miso=19,
    rst=21,
    cs=5
)

cles = [
    ("FF par defaut", [0xFF] * 6),
    ("Zeros", [0x00] * 6),
    ("NDEF", [0xD3, 0xF7, 0xD3, 0xF7, 0xD3, 0xF7])
]

print("Approche le badge...")

while True:
    uid_text = rfid.lire_uid()

    if uid_text == "A3 F7 0B AD":
        uid = bytes.fromhex(uid_text)

        print("\nUID :", uid_text)

        for nom, cle in cles:
            print("\nTest cle :", nom)

            resultat = rfid.authentifier(8, uid, cle)

            print("Resultat :", resultat)

            if resultat:
                print("Lecture bloc 8 :", rfid.lire_bloc(8))
                rfid.arreter_authentification()
                break

        break

    time.sleep(0.2)