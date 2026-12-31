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

for cycle in range(1, 4):
    print("\nCycle", cycle)

    for value in [0x80, 0x81, 0x82, 0x83]:
        write_reg(0x14, value)
        time.sleep_ms(20)

        result = read_reg(0x14)

        print(hex(value), "=>", hex(result))

# Desactiver les sorties RF à la fin
write_reg(0x14, 0x80)