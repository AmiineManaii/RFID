from machine import Pin, SPI
import time

spi = SPI(2, baudrate=100000, polarity=0, phase=0,
          sck=Pin(18), mosi=Pin(23), miso=Pin(19))
cs = Pin(5, Pin.OUT, value=1)
rst = Pin(21, Pin.OUT, value=0)     # RST du MFRC522 sur GPIO 21
time.sleep_ms(50)
rst.value(1)                        # doit rester a 1
time.sleep_ms(50)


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


def init():
    wr(0x01, 0x0F)          # reset logiciel
    time.sleep_ms(50)
    wr(0x2A, 0x8D)          # timer (delai de reponse)
    wr(0x2B, 0x3E)
    wr(0x2C, 0x00)
    wr(0x2D, 30)
    wr(0x15, 0x40)          # modulation 100% ASK
    wr(0x11, 0x3D)          # ModeReg (valeur apres reset : 0x3F)
    wr(0x26, 0x70)              # gain de reception maximal
    wr(0x14, rd(0x14) | 0x03)   # antenne ON
    time.sleep_ms(100)


def echange(donnees, nb_bits):
    wr(0x01, 0x00)          # stop
    wr(0x04, 0x7F)          # efface les drapeaux
    wr(0x0A, 0x80)          # vide la FIFO
    for d in donnees:
        wr(0x09, d)
    wr(0x01, 0x0C)          # Transceive
    wr(0x0D, 0x80 | nb_bits)
    debut = time.ticks_ms()
    irq = 0
    while time.ticks_diff(time.ticks_ms(), debut) < 100:
        irq = rd(0x04)
        if irq & 0x31:
            break
    wr(0x0D, 0x00)
    if not irq & 0x20 or rd(0x06) & 0x1B:
        return None
    return [rd(0x09) for _ in range(rd(0x0A))]


version = rd(0x37)
print("Version :", hex(version))
if version in (0x00, 0xFF):
    raise SystemExit("ARRET : pas de communication SPI (cablage).")

init()
tx, mode = rd(0x14), rd(0x11)
print("TxControl :", hex(tx), "| Mode :", hex(mode))

if mode != 0x3D or tx & 0x03 != 0x03:
    print("ECHEC : l'antenne ne reste pas allumee.")
    if mode == 0x3F:
        print("La puce a redemarre : verifier alimentation, RST, soudures.")
else:
    print("Antenne ON. Posez la carte sur le lecteur (30 s)...")
    debut = time.ticks_ms()
    trouve = False
    while time.ticks_diff(time.ticks_ms(), debut) < 30000:
        if rd(0x11) != 0x3D or rd(0x14) & 0x03 != 0x03:
            print("La puce a redemarre pendant le test : alimentation ou RST.")
            break
        if echange([0x52], 7):          # une carte est-elle la ?
            uid = echange([0x93, 0x20], 0)
            if uid and len(uid) == 5 and uid[0] ^ uid[1] ^ uid[2] ^ uid[3] == uid[4]:
                print("CARTE LUE, UID :", [hex(x) for x in uid[:4]])
                trouve = True
                break
            print("Carte detectee, mais UID illisible.")
        time.sleep_ms(200)
    if not trouve:
        print("Aucune carte lue.")

wr(0x14, 0x80)              # antenne OFF