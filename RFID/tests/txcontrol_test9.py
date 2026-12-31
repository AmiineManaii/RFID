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
    tx = bytes([((reg << 1) & 0x7E) | 0x80, 0])
    rx = bytearray(2)

    cs.value(0)
    spi.write_readinto(tx, rx)
    cs.value(1)

    return rx[1]

print("Version initiale:", hex(read_reg(0x37)))

for value in [0x00, 0x01, 0x02, 0x03]:

    print("\n--- Activation:", hex(value), "---")

    write_reg(0x14, value)

    time.sleep_ms(10)

    print("TxControl:", hex(read_reg(0x14)))
    print("Version:", hex(read_reg(0x37)))
    print("Command:", hex(read_reg(0x01)))
    print("Mode:", hex(read_reg(0x11)))

    time.sleep_ms(100)

    print("TxControl apres 100ms:", hex(read_reg(0x14)))

write_reg(0x14, 0x80)

print("\nRestauration:", hex(read_reg(0x14)))