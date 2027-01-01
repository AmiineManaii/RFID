import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'login_screen.dart';
import 'access_history_screen.dart';
import 'badge_management_screen.dart';
import 'settings_screen.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  // Door state
  bool _isDoorOpen = false;
  bool _isOperating = false;
  Timer? _autoCloseTimer;
  Timer? _alertPollTimer;
  String? _lastAlertId;

  // Selected Active RFID Badge
  int _selectedBadgeIndex = 0;
  final List<Map<String, dynamic>> _userBadges = [
    {
      'name': 'Farah Selmi',
      'role': 'Ingénieure Chercheuse IoT',
      'uid': 'A1 : B2 : C3 : D4',
      'cardId': 'CARD-9842-TN',
      'status': 'Actif',
      'department': 'Laboratoire Systèmes Embarqués',
      'gradient': [const Color(0xFF0F2537), const Color(0xFF1E3A8A)],
      'accent': AppColors.tealAccent,
    },
    {
      'name': 'Youssef Mansouri',
      'role': 'Technicien Systèmes Réseau',
      'uid': '7B : 3D : 88 : 10',
      'cardId': 'CARD-4412-TN',
      'status': 'Actif',
      'department': 'Infrastructure & Réseau',
      'gradient': [const Color(0xFF134E4A), const Color(0xFF0F766E)],
      'accent': const Color(0xFF2DD4BF),
    },
    {
      'name': 'Amira Trabelsi',
      'role': 'Superviseur de Sécurité',
      'uid': '3C : 61 : D2 : 55',
      'cardId': 'CARD-1190-TN',
      'status': 'Actif',
      'department': 'Contrôle d\'Accès & Sécurité',
      'gradient': [const Color(0xFF312E81), const Color(0xFF4338CA)],
      'accent': const Color(0xFF818CF8),
    },
  ];

  // Controllers for Animations
  late final AnimationController _doorAnimationController;
  late final Animation<double> _doorAngleAnimation;
  late final Animation<double> _glowPulseAnimation;

  late final AnimationController _rfidPulseController;
  late final AnimationController _cardTiltController;

  @override
  void initState() {
    super.initState();

    // Door swing and lock mechanics animation
    _doorAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _doorAngleAnimation = Tween<double>(begin: 0.0, end: -0.92).animate(
      CurvedAnimation(
        parent: _doorAnimationController,
        curve: Curves.easeInOutCubicEmphasized,
      ),
    );

    _glowPulseAnimation = Tween<double>(begin: 0.2, end: 1.0).animate(
      CurvedAnimation(
        parent: _doorAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    // RFID Reader radar pulse
    _rfidPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    // 3D subtle tilt for the RFID card
    _cardTiltController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _loadRealBadges();
    _startAlertPolling();
  }

  void _startAlertPolling() {
    _alertPollTimer?.cancel();
    _alertPollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final alerts = await ApiService.getAlertes(limit: 1);
        if (!mounted || alerts.isEmpty) return;
        final latest = alerts.first;
        final id = (latest['id'] ?? '').toString();
        if (id.isEmpty) return;
        if (_lastAlertId == null) {
          // Premier chargement : memorise l'ID sans notifier les anciennes alertes
          _lastAlertId = id;
        } else if (id != _lastAlertId) {
          _lastAlertId = id;
          NotificationService.showLocalAlert(
            context,
            title: (latest['titre'] ?? 'Alerte de securite').toString(),
            body: (latest['description'] ?? '').toString(),
            isCritical: (latest['severity'] ?? 'critical') == 'critical',
          );
        }
      } catch (_) {}
    });
  }

  Future<void> _loadRealBadges() async {
    try {
      final rows = await ApiService.getBadges();
      if (!mounted || rows.isEmpty) return;

      final gradients = [
        [const Color(0xFF0F2537), const Color(0xFF1E3A8A)],
        [const Color(0xFF134E4A), const Color(0xFF0F766E)],
        [const Color(0xFF312E81), const Color(0xFF4338CA)],
      ];
      final accents = [
        AppColors.tealAccent,
        const Color(0xFF2DD4BF),
        const Color(0xFF818CF8),
      ];

      final mapped = rows.asMap().entries.map((entry) {
        final i = entry.key;
        final b = entry.value;
        final prenom = (b['prenom'] ?? '').toString().trim();
        final nom = (b['nom'] ?? 'Carte inconnue').toString().trim();
        final fullName = '$prenom $nom'.trim();
        final autorise = b['autorise'] == true;
        return <String, dynamic>{
          'name': fullName.isEmpty ? 'Carte inconnue' : fullName,
          'role': (b['role'] ?? 'Membre').toString(),
          'uid': (b['uid'] ?? '').toString(),
          'cardId': (b['id'] ?? '').toString(),
          'status': autorise ? 'Actif' : 'Bloque',
          'department': (b['departement'] ?? '').toString(),
          'gradient': gradients[i % gradients.length],
          'accent': accents[i % accents.length],
        };
      }).toList();

      setState(() {
        _userBadges
          ..clear()
          ..addAll(mapped);
        if (_selectedBadgeIndex >= _userBadges.length) {
          _selectedBadgeIndex = 0;
        }
      });
    } catch (_) {
      // Backend hors-ligne : affiche une erreur discrete au besoin
    }
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _alertPollTimer?.cancel();
    _doorAnimationController.dispose();
    _rfidPulseController.dispose();
    _cardTiltController.dispose();
    super.dispose();
  }

  Future<void> _toggleDoor() async {
    if (_isOperating) return;

    setState(() => _isOperating = true);
    HapticFeedback.heavyImpact();

    final action = _isDoorOpen ? 'fermer' : 'ouvrir';
    final activeBadge = _userBadges.isNotEmpty
        ? _userBadges[_selectedBadgeIndex]
        : null;
    final activeUid = activeBadge?['uid']?.toString();
    final isBlocked = activeBadge != null &&
        activeBadge['status']?.toString().toLowerCase() != 'actif';

    if (action == 'ouvrir' && isBlocked) {
      setState(() => _isOperating = false);
      NotificationService.showLocalAlert(
        context,
        title: 'Ouverture refusee',
        body: 'Le badge ${activeUid ?? ''} est bloque ou inconnu.',
        isCritical: true,
      );
      return;
    }

    try {
      await ApiService.commanderPorte(action, uid: activeUid);
      if (!mounted) return;
      if (_isDoorOpen) {
        _autoCloseTimer?.cancel();
        await _doorAnimationController.reverse();
        if (!mounted) return;
        setState(() {
          _isDoorOpen = false;
          _isOperating = false;
        });
        _showSnack(
          'Commande envoyee : porte fermee sur ESP32',
          AppColors.darkBlue,
          Icons.lock_rounded,
        );
      } else {
        int durationSec = 5;
        try {
          final settings = await ApiService.getSettings();
          final d = settings['door_open_duration'];
          if (d is num && d > 0) durationSec = d.toInt();
        } catch (_) {}

        await _doorAnimationController.forward();
        if (!mounted) return;
        setState(() {
          _isDoorOpen = true;
          _isOperating = false;
        });
        _showSnack(
          'Porte ouverte — fermeture auto dans ${durationSec}s',
          AppColors.successGreen,
          Icons.lock_open_rounded,
        );

        _autoCloseTimer?.cancel();
        _autoCloseTimer = Timer(Duration(seconds: durationSec), () async {
          if (!mounted || !_isDoorOpen) return;
          try {
            await ApiService.commanderPorte('fermer');
          } catch (_) {}
          if (!mounted) return;
          await _doorAnimationController.reverse();
          if (!mounted) return;
          setState(() => _isDoorOpen = false);
          _showSnack(
            'Porte refermee automatiquement (${durationSec}s)',
            AppColors.darkBlue,
            Icons.lock_rounded,
          );
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isOperating = false);
      _showSnack(
        'Backend inaccessible (${ApiService.baseUrl}). Verifiez le Wi-Fi et le serveur.',
        AppColors.errorRed,
        Icons.wifi_off_rounded,
      );
    }
  }

  void _showSnack(String msg, Color color, IconData icon) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(milliseconds: 2200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeBadge = _userBadges[_selectedBadgeIndex];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 12,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.nfc_rounded,
              color: AppColors.tealAccent,
              size: 20,
            ),
            const SizedBox(width: 4),
            Text(
              'LabGuard',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkBlue,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Historique des accès',
            onPressed: () {
              Navigator.of(context).push(
                createSmoothRoute(const AccessHistoryScreen()),
              );
            },
            icon: const Icon(
              Icons.history_rounded,
              color: AppColors.darkBlue,
              size: 19,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              elevation: 1,
              shadowColor: Colors.black12,
              padding: EdgeInsets.zero,
              minimumSize: const Size(34, 34),
            ),
          ),
          const SizedBox(width: 5),
          IconButton(
            tooltip: 'Gestion des badges',
            onPressed: () {
              Navigator.of(context).push(
                createSmoothRoute(const BadgeManagementScreen()),
              );
            },
            icon: const Icon(
              Icons.badge_outlined,
              color: AppColors.darkBlue,
              size: 19,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              elevation: 1,
              shadowColor: Colors.black12,
              padding: EdgeInsets.zero,
              minimumSize: const Size(34, 34),
            ),
          ),
          const SizedBox(width: 5),
          IconButton(
            tooltip: 'Paramètres du système',
            onPressed: () {
              Navigator.of(context).push(
                createSmoothRoute(const SettingsScreen()),
              );
            },
            icon: const Icon(
              Icons.settings_outlined,
              color: AppColors.darkBlue,
              size: 19,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              elevation: 1,
              shadowColor: Colors.black12,
              padding: EdgeInsets.zero,
              minimumSize: const Size(34, 34),
            ),
          ),
          const SizedBox(width: 5),
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () {
              Navigator.of(context).pushReplacement(
                createSmoothRoute(const LoginScreen()),
              );
            },
            icon: const Icon(
              Icons.logout_rounded,
              color: AppColors.errorRed,
              size: 19,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              elevation: 1,
              shadowColor: Colors.black12,
              padding: EdgeInsets.zero,
              minimumSize: const Size(34, 34),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Badge Switcher pills
              _buildBadgeSelectorHeader(),
              const SizedBox(height: 16),

              // Realistic 3D RFID Card Component
              _buildRfidCard(activeBadge),
              const SizedBox(height: 28),

              // Interactive Animated Door Section
              _buildInteractiveDoorSection(),
              const SizedBox(height: 24),

              // Door Controller Action Button
              _buildDoorControlButton(),
              const SizedBox(height: 20),

              // Quick Info / Status telemetry
              _buildTelemetryGrid(activeBadge),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadgeSelectorHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Badge RFID Actif',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
              ),
            ),
            Text(
              'Choisir un porteur (${_selectedBadgeIndex + 1}/${_userBadges.length})',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.slateText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _userBadges.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final isSelected = index == _selectedBadgeIndex;
              final badge = _userBadges[index];
              return ChoiceChip(
                showCheckmark: false,
                avatar: CircleAvatar(
                  radius: 10,
                  backgroundColor: isSelected
                      ? AppColors.tealAccent
                      : const Color(0xFFCBD5E1),
                  child: Text(
                    badge['name'][0],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? AppColors.darkBlue : Colors.white,
                    ),
                  ),
                ),
                label: Text(
                  badge['name'],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.darkBlue,
                  ),
                ),
                selected: isSelected,
                selectedColor: AppColors.darkBlue,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.darkBlue
                        : AppColors.borderGray,
                    width: 1.2,
                  ),
                ),
                onSelected: (val) {
                  if (val) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedBadgeIndex = index);
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRfidCard(Map<String, dynamic> badge) {
    return AnimatedBuilder(
      animation: _cardTiltController,
      builder: (context, child) {
        // Subtle tilt oscillation for high-tech premium feel
        final tilt = math.sin(_cardTiltController.value * math.pi * 2) * 0.035;

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) // perspective
            ..rotateX(tilt * 0.4)
            ..rotateY(tilt),
          child: Container(
            height: 220,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: badge['gradient'] as List<Color>,
              ),
              boxShadow: [
                BoxShadow(
                  color: (badge['gradient'][0] as Color).withValues(alpha: 0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  // Decorative modern wave background
                  Positioned(
                    right: -40,
                    top: -40,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -10,
                    bottom: -50,
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.04),
                      ),
                    ),
                  ),

                  // Card Content
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Top row: Brand & NFC Indicator
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'LABGUARD RFID ACCESS',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedBuilder(
                              animation: _rfidPulseController,
                              builder: (context, _) {
                                final pulse = _rfidPulseController.value;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: (badge['accent'] as Color)
                                          .withValues(
                                              alpha: 0.4 + (0.5 * pulse)),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.wifi_tethering_rounded,
                                        size: 13,
                                        color: badge['accent'] as Color,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'RFID',
                                        style: TextStyle(
                                          color: badge['accent'] as Color,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),

                        // Middle: Smart Chip Visual & UID
                        Row(
                          children: [
                            // Golden Smart Chip
                            Container(
                              width: 44,
                              height: 34,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFFFDF78),
                                    Color(0xFFE5A823),
                                    Color(0xFFB37E00),
                                  ],
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  )
                                ],
                              ),
                              child: Stack(
                                children: [
                                  Center(
                                    child: Container(
                                      width: 28,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: const Color(0xFF7A5400)
                                              .withValues(alpha: 0.5),
                                          width: 0.8,
                                        ),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: Container(
                                      width: 1,
                                      height: 34,
                                      color: const Color(0xFF7A5400)
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  Center(
                                    child: Container(
                                      width: 44,
                                      height: 1,
                                      color: const Color(0xFF7A5400)
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            // Contactless wave graphic
                            Icon(
                              Icons.contactless_rounded,
                              color: Colors.white.withValues(alpha: 0.75),
                              size: 28,
                            ),
                            const Spacer(),
                            // RFID UID Pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                badge['uid'],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontFamily: 'Courier',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Bottom: Holder Full Name & Role
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    badge['name'],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    badge['role'],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.75),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.successGreen
                                    .withValues(alpha: 0.25),
                                border: Border.all(
                                  color: AppColors.tealAccent,
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.tealAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    badge['status'],
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInteractiveDoorSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderGray),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 350),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _isDoorOpen
                            ? AppColors.successGreen.withValues(alpha: 0.12)
                            : AppColors.darkBlue.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isDoorOpen
                            ? Icons.meeting_room_rounded
                            : Icons.door_front_door_rounded,
                        color: _isDoorOpen
                            ? AppColors.successGreen
                            : AppColors.darkBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Accès Labo Principal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkBlue,
                            ),
                          ),
                          Text(
                            'Gâche électrique RFID',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.slateText.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // State Pill
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _isDoorOpen
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isDoorOpen
                        ? AppColors.successGreen
                        : AppColors.borderGray,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isDoorOpen
                            ? AppColors.successGreen
                            : AppColors.slateText,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isDoorOpen ? 'OUVERTE' : 'VERROUILLÉE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _isDoorOpen
                            ? const Color(0xFF15803D)
                            : AppColors.slateText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 3D Door Visual Representation
          SizedBox(
            height: 190,
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Outer Door Frame
                  Container(
                    width: 160,
                    height: 190,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      border: Border.all(
                        color: const Color(0xFF94A3B8),
                        width: 5,
                      ),
                    ),
                  ),

                  // Room Inside (visible when door swings open)
                  Container(
                    width: 150,
                    height: 180,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: _isDoorOpen
                            ? [
                                const Color(0xFFCCFBF1),
                                const Color(0xFFF0FDFA),
                              ]
                            : [
                                const Color(0xFF1E293B),
                                const Color(0xFF0F172A),
                              ],
                      ),
                    ),
                    child: _isDoorOpen
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.successGreen,
                                  size: 38,
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'BIENVENUE',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.darkBlue,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                Text(
                                  'Accès accordé',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.slateText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : null,
                  ),

                  // The Animated Door Leaf (perspective hinge on right/left)
                  AnimatedBuilder(
                    animation: _doorAnimationController,
                    builder: (context, child) {
                      return Transform(
                        alignment: Alignment.centerLeft,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.002) // 3D Perspective
                          ..rotateY(_doorAngleAnimation.value),
                        child: Container(
                          width: 150,
                          height: 180,
                          margin: const EdgeInsets.only(top: 5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF1E293B),
                                Color(0xFF0F172A),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(4, 4),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Decorative Panels on the door
                              Positioned(
                                top: 18,
                                left: 16,
                                right: 16,
                                child: Container(
                                  height: 55,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFF334155),
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    color: const Color(0xFF1E293B)
                                        .withValues(alpha: 0.6),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.security_rounded,
                                      color: Color(0xFF475569),
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 20,
                                left: 16,
                                right: 16,
                                child: Container(
                                  height: 55,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFF334155),
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    color: const Color(0xFF1E293B)
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ),

                              // Electronic Door Handle & Lock Indicator
                              Positioned(
                                right: 12,
                                top: 90,
                                child: Column(
                                  children: [
                                    // Lock Status LED on handle
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _isDoorOpen
                                            ? AppColors.successGreen
                                            : AppColors.errorRed,
                                        boxShadow: [
                                          BoxShadow(
                                            color: _isDoorOpen
                                                ? AppColors.successGreen
                                                : AppColors.errorRed,
                                            blurRadius: 6,
                                            spreadRadius: 1,
                                          )
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    // Silver Metallic Handle
                                    Container(
                                      width: 10,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(5),
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Color(0xFFE2E8F0),
                                            Color(0xFF94A3B8),
                                            Color(0xFF64748B),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoorControlButton() {
    return AnimatedBuilder(
      animation: _doorAnimationController,
      builder: (context, _) {
        final isOpen = _isDoorOpen;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _isOperating ? null : _toggleDoor,
            borderRadius: BorderRadius.circular(18),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  colors: isOpen
                      ? [
                          const Color(0xFF0F172A),
                          const Color(0xFF1E293B),
                        ]
                      : [
                          const Color(0xFF0D9488),
                          AppColors.tealAccent,
                        ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: isOpen
                        ? Colors.black.withValues(alpha: 0.25)
                        : AppColors.tealAccent.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: _isOperating
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isOpen
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            isOpen
                                ? 'FERMER LA PORTE'
                                : 'OUVRIR LA PORTE (RFID)',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTelemetryGrid(Map<String, dynamic> badge) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderGray),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.security_update_good_rounded,
                    color: Color(0xFF2563EB),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Statut Système',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.slateText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _isDoorOpen ? 'Déverrouillé' : 'Sécurisé',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _isDoorOpen
                              ? AppColors.tealAccent
                              : AppColors.darkBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderGray),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.sensors_rounded,
                    color: AppColors.successGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lecteur RC522',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.slateText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'En ligne 13.56MHz',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
