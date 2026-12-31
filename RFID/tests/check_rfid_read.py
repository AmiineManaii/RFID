import time
from machine import Pin, SPI
from mfrc522 import MFRC522

rst = Pin(22, Pin.OUT, value=1)
rst.value(0)
time.sleep_ms(50)
rst.value(1)
time.sleep_ms(50)

spi = SPI(
    2,
    baudrate=500000,
    polarity=0,
    phase=0,
    sck=Pin(18),
    mosi=Pin(23),
    miso=Pin(19),
)
cs = Pin(5, Pin.OUT, value=1)
rfid = MFRC522(spi, cs)

vers = [rfid._rreg(0x37) for _ in range(5)]
txs = [rfid._rreg(0x14) for _ in range(5)]
print("SPI check 0x37:", [hex(v) for v in vers])
print("SPI check 0x14:", [hex(t) for t in txs])

if len(set(vers)) != 1 or vers[0] not in (0x91, 0x92):
    print("VERDICT: SPI instable ou module HS -> lecture badges non fiable.")

print("Approchez la carte blanche puis le porte-clés bleu (20s)...")
found = False
deadline = time.ticks_add(time.ticks_ms(), 20000)

while time.ticks_diff(deadline, time.ticks_ms()) > 0:
    for mode in (rfid.REQIDL, rfid.REQALL):
        stat, _ = rfid.request(mode)
        if stat == rfid.OK:
            s2, raw = rfid.anticoll()
            if s2 == rfid.OK and raw and len(raw) >= 4:
                uid = "".join("{:02X}".format(b) for b in raw[:4])
                print("LU OK -> UID:", uid)
                found = True
                time.sleep_ms(800)
                break
    time.sleep_ms(200)

if not found:
    print("AUCUNE CARTE LUE (echec).")