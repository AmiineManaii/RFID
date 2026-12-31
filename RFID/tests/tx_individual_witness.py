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


def test_tx(name, value):
    print("\n---", name, "---")

    # Valeurs témoins
    write_reg(0x2A, 0x55)
    write_reg(0x11, 0x3D)

    # Activation du transmetteur
    write_reg(0x14, value)
    time.sleep_ms(50)

    print("TxControl:", hex(read_reg(0x14)))
    print("TMode:", hex(read_reg(0x2A)))
    print("Mode:", hex(read_reg(0x11)))
    print("Version:", hex(read_reg(0x37)))


print("Version initiale:", hex(read_reg(0x37)))

test_tx("TX1 SEUL", 0x81)

# Désactivation avant le deuxième test
write_reg(0x14, 0x80)
time.sleep_ms(100)

test_tx("TX2 SEUL", 0x82)

# Arrêt des sorties RF
write_reg(0x14, 0x80)