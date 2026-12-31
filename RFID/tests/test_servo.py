import time
from machine import Pin, PWM

servo = PWM(Pin(13), freq=50)

def set_angle(angle):
    angle = max(0, min(180, angle))
    # ~1 ms (51) pour 0° et ~2 ms (102) / ~2.4 ms (123) pour 90° en 10-bit
    duty = int(26 + (angle / 180.0) * (123 - 26))
    servo.duty(duty)

print("Ouverture rapide -> 90 deg")
set_angle(180)
time.sleep(5)

print("Retour rapide -> 0 deg")
set_angle(0)
time.sleep(0.8)

servo.deinit()
print("Fin test servo")