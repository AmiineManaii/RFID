import time
from machine import Pin, SPI
from mfrc522_2 import MFRC522

rst = Pin(22, Pin.OUT, value=1)
rst.value(0)
time.sleep_ms(50)
rst.value(1)
time.sleep_ms(50)

spi = SPI(
    2,
    baudrate=1000000,
    polarity=0,
    phase=0,
    sck=Pin(18),
    mosi=Pin(23),
    miso=Pin(19),
)
cs = Pin(5, Pin.OUT, value=1)

rfid = MFRC522(spi=spi, cs=cs)

ver = rfid._rreg(0x37)
tx_init = rfid._rreg(0x14)
rfid._wreg(0x14, tx_init | 0x03)
time.sleep_ms(50)
tx_after = rfid._rreg(0x14)

print("Version: 0x{:02X} | TxControl init: 0x{:02X} | apres: 0x{:02X}".format(ver, tx_init, tx_after))
print("Approchez un badge pendant 15s...")

for _ in range(75):
    for mode in (rfid.REQIDL, rfid.REQALL):
        stat, _ = rfid.request(mode)
        if stat == rfid.OK:
            s2, raw = rfid.anticoll()
            if s2 == rfid.OK and len(raw) >= 4:
                uid = "".join("{:02X}".format(b) for b in raw[:4])
                print("Badge detecte -> UID:", uid)
                time.sleep(1)
                break
    time.sleep_ms(200)