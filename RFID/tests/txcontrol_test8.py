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
    tx = bytes([((reg << 1) & 0x7E) | 0x80, 0x00])
    rx = bytearray(2)

    cs.value(0)
    spi.write_readinto(tx, rx)
    cs.value(1)

    return rx[1]

print("Version:", hex(read_reg(0x37)))

tests = [
    0x00,
    0x01,
    0x02,
    0x08,
    0x10,
    0x20,
    0x40,
    0x80,
    0x7B,
    0x7F
]

print("\n--- TEST INDIVIDUEL DES BITS ---")

for value in tests:
    write_reg(0x14, value)
    time.sleep_ms(10)

    result = read_reg(0x14)

    print(
        "Ecrit:", hex(value),
        "| Lu:", hex(result)
    )

write_reg(0x14, 0x80)

print("\nValeur finale:", hex(read_reg(0x14)))