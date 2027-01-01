
from mfrc522 import MFRC522
import time

rfid = MFRC522(
    sck=18,
    mosi=23,
    miso=19,
    rst=21,
    cs=5
)

print("\n=== DIAGNOSTIC RFID ===")
print("Approche ton badge...")

while True:

    resultat = rfid.diagnostic_badge()

    if resultat:

        uid = " ".join(
            "{:02X}".format(x)
            for x in resultat["uid"]
        )

        atqa = " ".join(
            "{:02X}".format(x)
            for x in resultat["atqa"]
        )

        sak = resultat["sak"]

        print("\nBadge detecte !")
        print("UID  :", uid)
        print("ATQA :", atqa)

        if sak is not None:
            print("SAK  : 0x{:02X}".format(sak))
        else:
            print("SAK  : Selection impossible")

        print("======================")

        time.sleep(2)

    time.sleep(0.2)
