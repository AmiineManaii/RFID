import time
from machine import Pin

led_green = Pin(25, Pin.OUT)
led_red = Pin(26, Pin.OUT)

print("Test LED verte (GPIO 25)...")
led_green.value(1)
led_red.value(0)
time.sleep(2)

print("Test LED rouge (GPIO 26)...")
led_green.value(0)
led_red.value(1)
time.sleep(2)

print("Fin du test (extinction)...")
led_green.value(0)
led_red.value(0)