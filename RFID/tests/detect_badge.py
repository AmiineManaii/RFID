
from machine import Pin, SPI
from mfrc522 import MFRC522
import time

# Configuration SPI
spi = SPI(
    2,
    baudrate=100000,
    polarity=0,
    phase=0,
    sck=Pin(18),
    mosi=Pin(23),
    miso=Pin(19)
)

cs = Pin(5, Pin.OUT)

# Initialisation RFID
rfid = MFRC522(spi, cs)
rfid.antenna_on()

print("Lecteur RFID initialise")
print("Approche ton badge...")

while True:
    stat, atqa = rfid.request(rfid.REQIDL)

    if stat == rfid.OK:
        print("\nBadge detecte !")
        print("ATQA :", atqa)

        stat, uid = rfid.anticoll()

        if stat == rfid.OK:
            uid_text = ":".join(
                "{:02X}".format(x) for x in uid
            )

            print("UID :", uid_text)

            rfid.select_tag(uid)

        time.sleep(2)

    time.sleep(0.1)
