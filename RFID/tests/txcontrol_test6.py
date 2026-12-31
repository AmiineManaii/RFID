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

cs = Pin(5, Pin.OUT)
cs.value(1)

def write_reg(reg, value):
    cs.value(0)
    spi.write(bytes([(reg << 1) & 0x7E, value]))
    cs.value(1)

def read_reg(reg):
    address = ((reg << 1) & 0x7E) | 0x80

    cs.value(0)
    spi.write(bytes([address, 0x00]))
    result = spi.read(0) if False else None
    cs.value(1)

    # Lecture avec transaction complète
    cs.value(0)
    result = spi.read(1, 0x00)
    cs.value(1)

    return result[0]

print("Version:", hex(read_reg(0x37)))

for value in [0x00, 0x01, 0x02, 0x03, 0x80]:
    write_reg(0x14, value)
    time.sleep_ms(10)
    print(hex(value), "->", hex(read_reg(0x14)))

write_reg(0x14, 0x80)