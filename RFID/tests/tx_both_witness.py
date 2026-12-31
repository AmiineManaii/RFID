from machine import Pin, SPI
import time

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

def write_reg(reg, value):
    cs.value(0)
    try:
        spi.write(bytes([(reg << 1) & 0x7E, value]))
    finally:
        cs.value(1)

def read_reg(reg):
    cs.value(0)
    try:
        spi.write(bytes([((reg << 1) & 0x7E) | 0x80]))
        value = spi.read(1, 0x00)[0]
        return value
    finally:
        cs.value(1)

print("Version:", hex(read_reg(0x37)))

# Valeur témoin
write_reg(0x2A, 0x55)
print("TMode initial:", hex(read_reg(0x2A)))

# Activer TX1 + TX2
write_reg(0x14, 0x83)

time.sleep_ms(50)

print("\n--- RESULTATS ---")
print("TxControl:", hex(read_reg(0x14)))
print("TMode:", hex(read_reg(0x2A)))
print("Version:", hex(read_reg(0x37)))

# Lire TxControl plusieurs fois
for i in range(5):
    print("Lecture", i + 1, ":", hex(read_reg(0x14)))
    time.sleep_ms(20)

# Désactiver l'antenne
write_reg(0x14, 0x80)