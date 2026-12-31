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
        return spi.read(1, 0x00)[0]
    finally:
        cs.value(1)

print("Version:", hex(read_reg(0x37)))

# Installer deux valeurs témoins
write_reg(0x11, 0x3D)
write_reg(0x2A, 0x55)

print("\nAVANT ACTIVATION")
print("ModeReg:", hex(read_reg(0x11)))
print("TModeReg:", hex(read_reg(0x2A)))
print("TxControl:", hex(read_reg(0x14)))

# Activer TX1 + TX2
write_reg(0x14, 0x83)

time.sleep_ms(50)

print("\nAPRES ACTIVATION")
print("ModeReg:", hex(read_reg(0x11)))
print("TModeReg:", hex(read_reg(0x2A)))
print("TxControl:", hex(read_reg(0x14)))
print("Version:", hex(read_reg(0x37)))

# Arrêter les sorties RF
write_reg(0x14, 0x80)