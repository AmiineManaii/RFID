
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
    spi.write(bytes([(reg << 1) & 0x7E, value]))
    cs.value(1)

def read_reg(reg):
    cs.value(0)
    spi.write(bytes([((reg << 1) & 0x7E) | 0x80]))
    result = spi.read(1, 0x00)
    cs.value(1)
    return result[0]

# Test du registre TMode
write_reg(0x2A, 0x55)
time.sleep_ms(10)

print("TMode attendu : 0x55")
print("TMode obtenu  :", hex(read_reg(0x2A)))

print("Version MFRC522:", hex(read_reg(0x37)))
