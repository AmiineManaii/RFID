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


# 1. Vérification initiale
print("Version:", hex(read_reg(0x37)))

# 2. Ecriture d'une valeur témoin
write_reg(0x2A, 0x55)
print("TMode avant:", hex(read_reg(0x2A)))

# 3. Activation TX1
write_reg(0x14, 0x81)
time.sleep_ms(10)

print("TX1:", hex(read_reg(0x14)))
print("TMode apres TX1:", hex(read_reg(0x2A)))

# 4. Activation TX2
write_reg(0x14, 0x82)
time.sleep_ms(10)

print("TX2:", hex(read_reg(0x14)))
print("TMode apres TX2:", hex(read_reg(0x2A)))

# 5. Desactivation antenne
write_reg(0x14, 0x80)