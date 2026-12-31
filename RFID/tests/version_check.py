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

def read_reg(reg):
    cs.value(0)
    try:
        spi.write(bytes([
            ((reg << 1) & 0x7E) | 0x80
        ]))
        value = spi.read(1, 0x00)[0]
        return value
    finally:
        cs.value(1)

for i in range(5):
    print("Version:", hex(read_reg(0x37)))
    time.sleep_ms(200)