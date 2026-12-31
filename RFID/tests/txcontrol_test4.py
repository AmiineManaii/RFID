from machine import Pin, SPI
import time

spi = SPI(2, baudrate=1000000, polarity=0,
          phase=0, sck=Pin(18),
          mosi=Pin(23), miso=Pin(19))

cs = Pin(5, Pin.OUT)
cs.value(1)

def write_reg(reg, value):
    cs.value(0)
    spi.write(bytes([(reg << 1) & 0x7E, value]))
    cs.value(1)

def read_reg(reg):
    cs.value(0)
    spi.write(bytes([((reg << 1) & 0x7E) | 0x80]))
    value = spi.read(1)[0]
    cs.value(1)
    return value

tests = [0x00, 0x01, 0x02, 0x03, 0x80, 0x81, 0x82, 0x83]

for value in tests:
    write_reg(0x14, value)
    time.sleep_ms(10)
    result = read_reg(0x14)
    print("Ecrit:", hex(value), "| Lu:", hex(result))

write_reg(0x14, 0x80)
print("Restauration:", hex(read_reg(0x14)))