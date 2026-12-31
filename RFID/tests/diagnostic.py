from machine import Pin, SPI
import time

spi = SPI(2, baudrate=100000, polarity=0, phase=0,
          sck=Pin(18), mosi=Pin(23), miso=Pin(19))
cs = Pin(5, Pin.OUT, value=1)


def wr(reg, val):
    cs.value(0)
    spi.write(bytes([(reg << 1) & 0x7E, val]))
    cs.value(1)


def rd(reg):
    tx = bytes([((reg << 1) & 0x7E) | 0x80, 0])
    rx = bytearray(2)
    cs.value(0)
    spi.write_readinto(tx, rx)
    cs.value(1)
    return rx[1]


def essai(nom, antenne):
    wr(0x01, 0x0F)              # reset logiciel
    time.sleep_ms(100)
    wr(0x11, 0x3D)              # temoin : redevient 0x3F si la puce redemarre
    wr(0x14, 0x80 | antenne)
    debut = time.ticks_ms()
    while time.ticks_diff(time.ticks_ms(), debut) < 3000:
        mode, ver = rd(0x11), rd(0x37)
        if mode != 0x3D or ver != 0x92:
            t = time.ticks_diff(time.ticks_ms(), debut)
            print(nom, ": ECHEC apres", t, "ms | Mode", hex(mode), "| Version", hex(ver))
            return False
        time.sleep_ms(5)
    print(nom, ": STABLE")
    return True


if rd(0x37) != 0x92:
    print("Pas de communication SPI : verifier le cablage.")
elif not essai("1. Antenne eteinte", 0x00):
    print("=> Probleme sans antenne : RST, fils, soudures ou alimentation.")
else:
    a = essai("2. TX1 seul", 0x01)
    b = essai("3. TX2 seul", 0x02)
    c = essai("4. TX1 + TX2", 0x03)
    if a and b and c:
        print("=> Puce stable : relancer test_carte.py.")
    else:
        print("=> Redemarre avec l'antenne : alimentation en priorite.")

wr(0x14, 0x80)