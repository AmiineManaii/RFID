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

registers = {
    "CommandReg": 0x01,
    "TModeReg": 0x2A,
    "TxModeReg": 0x12,
    "TxControlReg": 0x14,
    "TxASKReg": 0x15,
    "ModeReg": 0x11
}

for name, reg in registers.items():
    print(name, hex(read_reg(reg)))

print("\n--- TEST ECRITURE ---")

for name, reg in registers.items():
    write_reg(reg, 0x00)
    time.sleep_ms(5)
    print(name, "->", hex(read_reg(reg)))