import time
from mfrc522 import MFRC522

rfid = MFRC522(sck=18, mosi=23, miso=19, rst=22, cs=5)
ver = rfid.get_version()
tx = rfid.get_tx_control()
print("Version reg RC522 : 0x{:02X}".format(ver))
print("TxControlReg (0x14) : 0x{:02X}".format(tx))
print("Approchez un badge pendant 15s...")

for _ in range(75):
    uid = rfid.read_uid()
    print("test",uid)
    if uid:
        print("Badge detecte -> UID :", uid)
        time.sleep(1)
    time.sleep_ms(200)