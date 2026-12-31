import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'services/api_service.dart';

class SentAlert {
  final String id;
  final String title;
  final String description;
  final String time;
  final String severity; // 'critical', 'warning', 'info'
  final String rfidUid;

  const SentAlert({
    required this.id,
    required this.title,
    required this.description,
    required this.time,
    required this.severity,
    required this.rfidUid,
  });
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Settings States
  bool _pushNotifications = true;
  bool _darkMode = false;
  bool _alertRefusedAttempts = true;
  bool _buzzerActive = true;
  double _doorOpenDuration = 5.0; // Seconds: 1s to 30s
  int _maxRefusedBeforeAlert = 3;

  // ESP32 Telemetry Simulation state
  bool _isEspConnected = true;
  String _espIp = '192.168.1.105';
  int _espRssi = -58; // dBm WiFi Signal
  String _espFirmware = 'v2.4.1-rc522';
  int _espUptimeHours = 48;
  bool _isRebootingEsp = false;

  // List of Sent Alerts
  final List<SentAlert> _sentAlerts = [
    const SentAlert(
      id: 'alt-1',
      title: 'Alerte Intrusion : 3 Tentatives Refusées',
      description:
          'Carte inconnue scannée à plusieurs reprises au Sas de Sécurité Labo B.',
      time: 'Il y a 12 min',
      severity: 'critical',
      rfidUid: 'FF:12:09:4E',
    ),
    const SentAlert(
      id: 'alt-2',
      title: 'Avertissement : Porte restée ouverte trop longtemps',
      description:
          'La gâche électrique est restée déverrouillée au-delà de 15 secondes.',
      time: 'Aujourd\'hui, 11:40',
      severity: 'warning',
      rfidUid: 'Gâche Relais Pin D4',
    ),
    const SentAlert(
      id: 'alt-3',
      title: 'Scan Hors Plage Horaire',
      description:
          'Badge de Selmi Farah scanné en dehors des créneaux planifiés.',
      time: 'Hier, 22:15',
      severity: 'warning',
      rfidUid: 'A1:B2:C3:D4',
    ),
    const SentAlert(
      id: 'alt-4',
      title: 'ESP32 Connecté avec succès',
      description:
          'Module ESP32 authentifié sur le réseau WiFi LabGuard-Secure-IoT.',
      time: 'Il y a 2 jours',
      severity: 'info',
      rfidUid: 'ESP32-MAC: 48:E7:29:BF',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadBackendData();
  }

  Future<void> _loadBackendData() async {
    try {
      final status = await ApiService.getEsp32Status();
      final alertRows = await ApiService.getAlertes();
      if (!mounted) return;
      setState(() {
        _isEspConnected = status['connecte'] == true;
        final ip = (status['ip'] ?? '').toString();
        if (ip.isNotEmpty) _espIp = ip;
        _sentAlerts
          ..clear()
          ..addAll(alertRows.map((a) => SentAlert(
                id: (a['id'] ?? '').toString(),
                title: (a['titre'] ?? 'Alerte').toString(),
                description: (a['description'] ?? '').toString(),
                time: (a['date'] ?? '').toString(),
                severity: (a['severity'] ?? 'info').toString(),
                rfidUid: (a['uid'] ?? '').toString(),
              )));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isEspConnected = false;
      });
    }
  }

  void _rebootEsp32() async {
    setState(() => _isRebootingEsp = true);
    HapticFeedback.heavyImpact();

    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;

    setState(() {
      _isRebootingEsp = false;
      _espUptimeHours = 0;
      _sentAlerts.insert(
        0,
        SentAlert(
          id: 'alt-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Redémarrage ESP32 effectué',
          description:
              'Le microcontrôleur ESP32 a été redémarré à distance avec succès.',
          time: 'À l\'instant',
          severity: 'info',
          rfidUid: 'ESP32-Command: SOFT_RESET',
        ),
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Text('ESP32 redémarré avec succès'),
          ],
        ),
        backgroundColor: AppColors.successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _openSentAlertsScreen() {
    Navigator.of(context).push(
      createSmoothRoute(
        SentAlertsScreen(
          alerts: _sentAlerts,
          onClearAll: () {
            setState(() => _sentAlerts.clear());
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.darkBlue, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Paramètres du Système',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.darkBlue,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Stack(
            alignment: Alignment.topRight,
            children: [
              IconButton(
                tooltip: 'Historique des alertes envoyées',
                onPressed: _openSentAlertsScreen,
                icon: const Icon(Icons.notifications_active_outlined,
                    color: AppColors.darkBlue),
              ),
              if (_sentAlerts.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.errorRed,
                      shape: BoxShape.circle,
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '${_sentAlerts.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFF1F5F9)),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          children: [
            // 1. ESP32 Hardware Status Card
            _buildEspStatusCard(),
            const SizedBox(height: 20),

            // 2. Door & Relay Security Settings
            _buildSectionHeader('Contrôle de la Porte & Gâche', Icons.door_sliding_rounded),
            const SizedBox(height: 10),
            _buildDoorSettingsCard(),
            const SizedBox(height: 20),

            // 3. Alerts & Buzzer Notifications
            _buildSectionHeader('Alertes & Sécurité', Icons.security_rounded),
            const SizedBox(height: 10),
            _buildAlertSettingsCard(),
            const SizedBox(height: 20),

            // 4. App Preferences (Dark Mode & UI)
            _buildSectionHeader('Préférences de l\'Application', Icons.palette_outlined),
            const SizedBox(height: 10),
            _buildAppPreferencesCard(),
            const SizedBox(height: 20),

            // 5. Sent Alerts Shortcut Card
            _buildSentAlertsShortcut(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.tealAccent),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.darkBlue,
            letterSpacing: 0.1,
          ),
        ),
      ],
    );
  }

  Widget _buildEspStatusCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.darkBlue,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkBlue.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.developer_board_rounded,
                  color: AppColors.tealAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ESP32 Controller',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Firmware : $_espFirmware',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Status Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: _isEspConnected
                      ? AppColors.successGreen.withValues(alpha: 0.25)
                      : AppColors.errorRed.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isEspConnected
                        ? AppColors.tealAccent
                        : AppColors.errorRed,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isEspConnected
                            ? AppColors.tealAccent
                            : AppColors.errorRed,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _isEspConnected ? 'EN LIGNE' : 'HORS LIGNE',
                      style: TextStyle(
                        color: _isEspConnected
                            ? AppColors.tealAccent
                            : const Color(0xFFFCA5A5),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 16),

          // Telemetry Grid
          Row(
            children: [
              Expanded(
                child: _buildEspMetricItem(
                  icon: Icons.wifi_rounded,
                  label: 'Signal WiFi',
                  value: '$_espRssi dBm (Stable)',
                ),
              ),
              Expanded(
                child: _buildEspMetricItem(
                  icon: Icons.lan_outlined,
                  label: 'Adresse IP Locale',
                  value: _espIp,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildEspMetricItem(
                  icon: Icons.timer_outlined,
                  label: 'Temps de Fonctionnement',
                  value: '$_espUptimeHours heures',
                ),
              ),
              Expanded(
                child: _buildEspMetricItem(
                  icon: Icons.nfc_rounded,
                  label: 'Module RC522 SPI',
                  value: 'Prêt & Actif',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Action Button
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: _isRebootingEsp ? null : _rebootEsp32,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(
                    color: AppColors.tealAccent.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _isRebootingEsp
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.restart_alt_rounded,
                      size: 18, color: AppColors.tealAccent),
              label: Text(
                _isRebootingEsp
                    ? 'Redémarrage en cours...'
                    : 'Redémarrer le microcontrôleur ESP32',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEspMetricItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: AppColors.tealAccent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildDoorSettingsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Durée d\'ouverture',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkBlue,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Délai de ré-enclenchement',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.slateText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: AppColors.tealAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_doorOpenDuration.toInt()} sec',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0D9488),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.tealAccent,
              inactiveTrackColor: const Color(0xFFE2E8F0),
              thumbColor: AppColors.darkBlue,
              overlayColor: AppColors.tealAccent.withValues(alpha: 0.2),
              trackHeight: 4,
            ),
            child: Slider(
              value: _doorOpenDuration,
              min: 2,
              max: 20,
              divisions: 18,
              onChanged: (val) {
                setState(() => _doorOpenDuration = val);
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rapide (2s)',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.slateText.withValues(alpha: 0.8),
                ),
              ),
              Text(
                'Long (20s)',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.slateText.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlertSettingsCard() {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Push Notifications
          SwitchListTile(
            value: _pushNotifications,
            activeColor: AppColors.tealAccent,
            title: const Text(
              'Alertes Push Mobiles',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
              ),
            ),
            subtitle: const Text(
              'Recevoir instantanément les notifications sur smartphone',
              style: TextStyle(fontSize: 11.5, color: AppColors.slateText),
            ),
            secondary: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.notifications_active_rounded,
                  color: Color(0xFF2563EB), size: 20),
            ),
            onChanged: (val) {
              setState(() => _pushNotifications = val);
            },
          ),
          const Divider(height: 1, indent: 64, color: Color(0xFFF1F5F9)),

          // Buzzer Hardware
          SwitchListTile(
            value: _buzzerActive,
            activeColor: AppColors.tealAccent,
            title: const Text(
              'Buzzer Sonore (ESP32)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
              ),
            ),
            subtitle: const Text(
              'Bip sonore lors des accès validés ou refusés',
              style: TextStyle(fontSize: 11.5, color: AppColors.slateText),
            ),
            secondary: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.volume_up_rounded,
                  color: AppColors.successGreen, size: 20),
            ),
            onChanged: (val) {
              setState(() => _buzzerActive = val);
            },
          ),
          const Divider(height: 1, indent: 64, color: Color(0xFFF1F5F9)),

          // Refused attempts alarm
          SwitchListTile(
            value: _alertRefusedAttempts,
            activeColor: AppColors.tealAccent,
            title: const Text(
              'Alerte Tentatives Refusées',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
              ),
            ),
            subtitle: Text(
              'Déclencher une alerte critique après $_maxRefusedBeforeAlert rejets consécutifs',
              style:
                  const TextStyle(fontSize: 11.5, color: AppColors.slateText),
            ),
            secondary: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: AppColors.errorRed, size: 20),
            ),
            onChanged: (val) {
              setState(() => _alertRefusedAttempts = val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAppPreferencesCard() {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        value: _darkMode,
        activeColor: AppColors.tealAccent,
        title: const Text(
          'Mode Sombre (Dark Mode)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.darkBlue,
          ),
        ),
        subtitle: const Text(
          'Activer le thème nuit pour économiser la batterie',
          style: TextStyle(fontSize: 11.5, color: AppColors.slateText),
        ),
        secondary: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.dark_mode_rounded,
              color: AppColors.darkBlue, size: 20),
        ),
        onChanged: (val) {
          setState(() => _darkMode = val);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(val
                  ? 'Mode sombre activé (simulation)'
                  : 'Mode clair activé'),
              duration: const Duration(seconds: 1),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSentAlertsShortcut() {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: _openSentAlertsScreen,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.outgoing_mail,
              color: Color(0xFFD97706), size: 22),
        ),
        title: const Text(
          'Historique des Alertes Envoyées',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: AppColors.darkBlue,
          ),
        ),
        subtitle: Text(
          '${_sentAlerts.length} alertes consignées par le contrôleur',
          style: const TextStyle(fontSize: 12, color: AppColors.slateText),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 14,
          color: Color(0xFFCBD5E1),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// DEDICATED SENT ALERTS SCREEN
// -------------------------------------------------------------
class SentAlertsScreen extends StatelessWidget {
  final List<SentAlert> alerts;
  final VoidCallback onClearAll;

  const SentAlertsScreen({
    super.key,
    required this.alerts,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.darkBlue, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Alertes Envoyées',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.darkBlue,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (alerts.isNotEmpty)
            TextButton(
              onPressed: () {
                onClearAll();
                Navigator.of(context).pop();
              },
              child: const Text(
                'Effacer',
                style: TextStyle(
                  color: AppColors.errorRed,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFF1F5F9)),
        ),
      ),
      body: alerts.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_off_outlined,
                      size: 40,
                      color: AppColors.slateText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucune alerte envoyée',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tous les paramètres de sécurité sont nominaux.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.slateText,
                    ),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: alerts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final alert = alerts[index];
                Color badgeBg;
                Color badgeColor;
                IconData icon;

                switch (alert.severity) {
                  case 'critical':
                    badgeBg = const Color(0xFFFEF2F2);
                    badgeColor = AppColors.errorRed;
                    icon = Icons.error_outline_rounded;
                    break;
                  case 'warning':
                    badgeBg = const Color(0xFFFFFBEB);
                    badgeColor = const Color(0xFFD97706);
                    icon = Icons.warning_amber_rounded;
                    break;
                  default:
                    badgeBg = const Color(0xFFEFF6FF);
                    badgeColor = const Color(0xFF2563EB);
                    icon = Icons.info_outline_rounded;
                }

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: alert.severity == 'critical'
                          ? const Color(0xFFFECACA)
                          : AppColors.borderGray,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x04000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: badgeColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    alert.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  alert.time,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slateText,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              alert.description,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.slateText,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                alert.rfidUid,
                                style: const TextStyle(
                                  fontFamily: 'Courier',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.darkBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
