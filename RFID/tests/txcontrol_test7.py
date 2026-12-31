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

tx = bytearray(2)
rx = bytearray(2)

def read_reg(reg):
    tx[0] = ((reg << 1) & 0x7E) | 0x80
    tx[1] = 0x00

    cs.value(0)
    spi.write_readinto(tx, rx)
    cs.value(1)

    return rx[1]

def write_reg(reg, value):
    cs.value(0)
    spi.write(bytes([(reg << 1) & 0x7E, value]))
    cs.value(1)

print("Version:", hex(read_reg(0x37)))

for value in [0x00, 0x01, 0x02, 0x03, 0x80]:
    write_reg(0x14, value)
    time.sleep_ms(10)
    print(hex(value), "->", hex(read_reg(0x14)))

write_reg(0x14, 0x80)
print("Restauration:", hex(read_reg(0x14)))