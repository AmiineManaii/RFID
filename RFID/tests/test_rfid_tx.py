import time
from mfrc522 import MFRC522

rfid = MFRC522(sck=18, mosi=23, miso=19, rst=22, cs=5)
print("0x37 (ver):", hex(rfid.get_version()))
print("0x14 (init):", hex(rfid._rreg(0x14)))

rfid._wreg(0x14, 0x83)
time.sleep_ms(50)
print("0x14 (apres 0x83):", hex(rfid._rreg(0x14)))

rfid._wreg(0x24, 0x26)
print("0x24 (test E/S):", hex(rfid._rreg(0x24)))