# =====================================================================
# GESTION DU MATERIEL : LEDs, BUZZER, SERVOMOTEUR, BOUTON POUSSOIR
# =====================================================================

from machine import Pin, PWM
import time
import config


class Materiel:
    """Regroupe toutes les actions sur les composants branches a l'ESP32."""

    def __init__(self):
        # LEDs (eteintes au demarrage)
        self.led_verte = Pin(config.LED_GREEN_PIN, Pin.OUT, value=0)
        self.led_rouge = Pin(config.LED_RED_PIN, Pin.OUT, value=0)

        # Bouton poussoir (0 = relache, 1 = appuye)
        self.bouton = Pin(config.BUTTON_PIN, Pin.IN, Pin.PULL_DOWN)

        # Buzzer (silencieux des le demarrage)
        self.buzzer_pin = None
        self.buzzer = None
        self.buzzer_off()

        # Servomoteur SG90 (50 Hz standard), ferme au demarrage
        self.servo = PWM(Pin(config.SERVO_PIN), freq=50)
        self.placer_servo(config.SERVO_ANGLE_FERME)

    # --- Buzzer ---
    def buzzer_off(self):
        """Coupe completement le son du buzzer (silence total au repos)."""
        if self.buzzer is not None:
            self.buzzer.deinit()
            self.buzzer = None
        # Actif LOW : 1 (3.3V) = eteint | Actif HIGH : 0 (0V) = eteint
        etat_repos = 1 if config.BUZZER_ACTIVE_LOW else 0
        self.buzzer_pin = Pin(config.BUZZER_PIN, Pin.OUT, value=etat_repos)

    def bip(self, frequence, duree_ms):
        """Fait sonner le buzzer pendant une duree donnee (en millisecondes)."""
        duty = 256 if config.BUZZER_ACTIVE_LOW else 512
        self.buzzer = PWM(self.buzzer_pin, freq=frequence)
        self.buzzer.duty(duty)
        time.sleep_ms(duree_ms)
        self.buzzer_off()

    # --- Servomoteur ---
    def placer_servo(self, angle):
        """Deplace le servomoteur a un angle entre 0 et 180 degres."""
        angle = max(0, min(180, angle))
        # SG90 : ~0.5 ms (duty 26) pour 0 deg, ~2.4 ms (duty 123) pour 180 deg
        duty = int(26 + (angle / 180.0) * (123 - 26))
        self.servo.duty(duty)

    # --- Bouton poussoir ---
    def bouton_appuye(self):
        """Retourne True si le bouton est appuye (avec anti-rebond de 40 ms)."""
        if self.bouton.value() == 1:
            time.sleep_ms(40)
            return self.bouton.value() == 1
        return False

    def attendre_relachement_bouton(self):
        """Attend que l'utilisateur lache le bouton pour eviter plusieurs declenchements."""
        while self.bouton.value() == 1:
            time.sleep_ms(20)

    # --- LEDs ---
    def eteindre_leds(self):
        """Eteint les deux LEDs."""
        self.led_verte.value(0)
        self.led_rouge.value(0)

    # --- Scenarios d'acces ---
    def acces_accepte(self, message=""):
        """
        Badge AUTORISE :
        1. Allume la LED verte (eteint la rouge)
        2. Buzzer : 1 seul bip LONG
        3. Ouvre la porte (servo 90 deg), attend, puis referme (0 deg)
        4. Eteint la LED verte
        """
        print("ACCES ACCEPTE ->", message)
        self.led_rouge.value(0)
        self.led_verte.value(1)

        # 1 seul bip long
        self.bip(config.FREQ_BIP_ACCEPTE, config.BIP_LONG_MS)

        # Ouverture puis fermeture de la porte
        self.placer_servo(config.SERVO_ANGLE_OUVERT)
        time.sleep_ms(config.DUREE_OUVERTURE_MS)
        self.placer_servo(config.SERVO_ANGLE_FERME)

        self.led_verte.value(0)

    def acces_refuse(self, message=""):
        """
        Badge REFUSE :
        1. Allume la LED rouge (eteint la verte)
        2. Buzzer : 3 bips COURTS
        3. Le servomoteur reste ferme
        4. Eteint la LED rouge
        """
        print("ACCES REFUSE ->", message)
        self.led_verte.value(0)
        self.led_rouge.value(1)

        # Exactement 3 bips courts
        for i in range(3):
            self.bip(config.FREQ_BIP_REFUSE, config.BIP_COURT_MS)
            if i < 2:
                time.sleep_ms(config.PAUSE_BIP_MS)

        # Laisse la LED rouge visible un petit instant puis l'eteint
        time.sleep_ms(300)
        self.led_rouge.value(0)
