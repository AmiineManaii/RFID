import time
from machine import Pin, PWM

BUZZER_PIN = 27

# 1) Test en sortie numérique (Pin)
p = Pin(BUZZER_PIN, Pin.OUT)
print("Pin OFF (0)")
p.value(0)
time.sleep(1)

print("Pin ON (1) - 0.3s")
p.value(1)
time.sleep(0.3)
p.value(0)
time.sleep(1)

# 2) Test PWM actif HIGH (3 bips)
pwm = PWM(Pin(BUZZER_PIN), freq=1200)
print("PWM actif HIGH (3 bips)")
for _ in range(3):
    pwm.duty(512)
    time.sleep_ms(140)
    pwm.duty(0)
    time.sleep_ms(150)

# 3) Test PWM actif LOW (repos duty 1023, bips duty 256)
print("PWM actif LOW (repos 1s + 3 bips)")
pwm.duty(1023)
time.sleep(1)
for _ in range(3):
    pwm.duty(256)
    time.sleep_ms(140)
    pwm.duty(1023)
    time.sleep_ms(150)

# Tentative d'arrêt final
pwm.duty(1023)
time.sleep_ms(200)
pwm.deinit()
Pin(BUZZER_PIN, Pin.IN)
print("Fin test buzzer")