
from machine import Pin, SPI
from mfrc522 import MFRC522

spi = SPI(
    2,
    baudrate=100000,
    polarity=0,
    phase=0,
    sck=Pin(18),
    mosi=Pin(23),
    miso=Pin(19)
)

cs = Pin(5, Pin.OUT, value=1)

# Initialisation du driver
r = MFRC522(spi, cs)

print("\n--- TEST 1 : DRIVER ---")

r._wreg(0x2A, 0x55)
print("Driver TMode:", hex(r._rreg(0x2A)))

print("\n--- TEST 2 : SPI DIRECT ---")

# Écriture directe
cs.value(0)
spi.write(bytes([0x2A << 1 & 0x7E, 0x55]))
cs.value(1)

# Lecture directe
cs.value(0)
spi.write(bytes([(0x2A << 1 & 0x7E) | 0x80]))
value = spi.read(1, 0x00)
cs.value(1)

print("SPI direct TMode:", hex(value[0]))

print("\n--- TEST 3 : VERSION ---")
print("Version:", hex(r._rreg(0x37)))
