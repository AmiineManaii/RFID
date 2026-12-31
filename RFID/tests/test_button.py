import time
from machine import Pin

btn = Pin(14, Pin.IN, Pin.PULL_DOWN)
print("Appuyez sur le bouton (GPIO 14) pendant 10s...")

last = None
for _ in range(100):
    val = btn.value()
    if val != last:
        print("Etat GPIO 14 :", "APPUYE (1)" if val == 1 else "RELACHE (0)")
        last = val
    time.sleep_ms(100)