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
        spi.write(bytes([
            (reg << 1) & 0x7E,
            value & 0xFF
        ]))
    finally:
        cs.value(1)


def read_reg(reg):
    cs.value(0)
    try:
        spi.write(bytes([
            ((reg << 1) & 0x7E) | 0x80
        ]))
        value = spi.read(1, 0x00)
        return value[0]
    finally:
        cs.value(1)


print("Version:", hex(read_reg(0x37)))

before = read_reg(0x14)
print("Avant:", hex(before))

# Activation directe de TX1 et TX2
write_reg(0x14, before | 0x03)

time.sleep_ms(100)

after = read_reg(0x14)
print("Apres:", hex(after))