import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'login_screen.dart';
import 'badge_management_screen.dart';
import 'settings_screen.dart';
import 'services/api_service.dart';

enum AccessStatus { accepted, refused }

class AccessEvent {
  final String id;
  final String badgeName;
  final String role;
  final String dateTime;
  final String timeOnly;
  final AccessStatus status;
  final String rfidUid;
  final String readerLocation;
  final String labZone;
  final double latitude;
  final double longitude;

  const AccessEvent({
    required this.id,
    required this.badgeName,
    required this.role,
    required this.dateTime,
    required this.timeOnly,
    required this.status,
    required this.rfidUid,
    required this.readerLocation,
    required this.labZone,
    required this.latitude,
    required this.longitude,
  });
}

class AccessHistoryScreen extends StatefulWidget {
  const AccessHistoryScreen({super.key});

  @override
  State<AccessHistoryScreen> createState() => _AccessHistoryScreenState();
}

class _AccessHistoryScreenState extends State<AccessHistoryScreen>
    with TickerProviderStateMixin {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  int _acceptedCount = 12;
  int _refusedCount = 2;
  String _selectedFilter = 'Tous';

  late final AnimationController _pulseController;
  late final AnimationController _headerEntranceController;

  final List<AccessEvent> _events = [
    const AccessEvent(
      id: '1',
      badgeName: 'Badge de Farah',
      role: 'Chercheuse IoT',
      dateTime: "Aujourd'hui, 14:32",
      timeOnly: '14:32',
      status: AccessStatus.accepted,
      rfidUid: 'A1:B2:C3:D4',
      readerLocation: 'Porte Principale',
      labZone: 'Laboratoire A - Systèmes IoT',
      latitude: 36.8065,
      longitude: 10.1815,
    ),
    const AccessEvent(
      id: '2',
      badgeName: 'Badge Visiteur #04',
      role: 'Accès temporaire expiré',
      dateTime: "Aujourd'hui, 14:15",
      timeOnly: '14:15',
      status: AccessStatus.refused,
      rfidUid: 'FF:12:09:4E',
      readerLocation: 'Sas de Sécurité',
      labZone: 'Laboratoire B - Salle Serveurs',
      latitude: 36.8069,
      longitude: 10.1818,
    ),
    const AccessEvent(
      id: '3',
      badgeName: 'Badge de Youssef',
      role: 'Ingénieur Embarqué',
      dateTime: "Aujourd'hui, 13:48",
      timeOnly: '13:48',
      status: AccessStatus.accepted,
      rfidUid: '7B:3D:88:10',
      readerLocation: 'Porte Latérale Ouest',
      labZone: 'Laboratoire A - Systèmes IoT',
      latitude: 36.8063,
      longitude: 10.1812,
    ),
    const AccessEvent(
      id: '4',
      badgeName: 'Badge Inconnu (7E:9A)',
      role: 'Carte non enregistrée',
      dateTime: "Aujourd'hui, 11:20",
      timeOnly: '11:20',
      status: AccessStatus.refused,
      rfidUid: '7E:9A:41:B3',
      readerLocation: 'Porte Blindée',
      labZone: 'Laboratoire C - Haute Tension',
      latitude: 36.8072,
      longitude: 10.1822,
    ),
    const AccessEvent(
      id: '5',
      badgeName: 'Badge de Amira',
      role: 'Responsable Sécurité',
      dateTime: "Aujourd'hui, 09:05",
      timeOnly: '09:05',
      status: AccessStatus.accepted,
      rfidUid: '3C:61:D2:55',
      readerLocation: 'Porte Principale',
      labZone: 'Laboratoire A - Systèmes IoT',
      latitude: 36.8065,
      longitude: 10.1815,
    ),
  ];

  final List<AccessEvent> _simulatedPool = [
    const AccessEvent(
      id: 'sim1',
      badgeName: 'Badge de Karim',
      role: 'Technicien Réseau',
      dateTime: "À l'instant, 15:42",
      timeOnly: '15:42',
      status: AccessStatus.accepted,
      rfidUid: '9D:44:1B:72',
      readerLocation: 'Porte Nord',
      labZone: 'Laboratoire B - Salle Serveurs',
      latitude: 36.8068,
      longitude: 10.1819,
    ),
    const AccessEvent(
      id: 'sim2',
      badgeName: 'Badge Stagiaire #12',
      role: 'Zone non autorisée',
      dateTime: "À l'instant, 15:50",
      timeOnly: '15:50',
      status: AccessStatus.refused,
      rfidUid: '2A:7F:90:11',
      readerLocation: 'Sas Haute Sécurité',
      labZone: 'Laboratoire C - Haute Tension',
      latitude: 36.8073,
      longitude: 10.1824,
    ),
    const AccessEvent(
      id: 'sim3',
      badgeName: 'Badge de Salma',
      role: 'Lead Firmware',
      dateTime: "À l'instant, 16:01",
      timeOnly: '16:01',
      status: AccessStatus.accepted,
      rfidUid: '5E:10:C4:88',
      readerLocation: 'Porte Principale',
      labZone: 'Laboratoire A - Systèmes IoT',
      latitude: 36.8065,
      longitude: 10.1815,
    ),
  ];
  int _simIndex = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _headerEntranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();

    _loadHistorique();
  }

  Future<void> _loadHistorique() async {
    try {
      final rows = await ApiService.getHistorique(limit: 100);
      if (!mounted) return;
      final loaded = rows.map((r) {
        final isAcc = (r['resultat'] ?? '').toString().toUpperCase() == 'ACCEPTE';
        final dateStr = (r['date'] ?? '').toString();
        final timeStr = (r['heure'] ?? '').toString().isNotEmpty
            ? r['heure'].toString()
            : (dateStr.length >= 16 ? dateStr.substring(11, 16) : '00:00');
        return AccessEvent(
          id: (r['id'] ?? dateStr).toString(),
          badgeName: (r['nom'] ?? 'Inconnu').toString(),
          role: (r['role'] ?? 'Non attribue').toString(),
          dateTime: dateStr,
          timeOnly: timeStr,
          status: isAcc ? AccessStatus.accepted : AccessStatus.refused,
          rfidUid: (r['uid'] ?? '').toString(),
          readerLocation: (r['point_acces'] ?? 'Porte Principale').toString(),
          labZone: (r['lab_zone'] ?? 'Laboratoire A - Systemes IoT').toString(),
          latitude: (r['latitude'] is num)
              ? (r['latitude'] as num).toDouble()
              : 36.8065,
          longitude: (r['longitude'] is num)
              ? (r['longitude'] as num).toDouble()
              : 10.1815,
        );
      }).toList();

      setState(() {
        _events
          ..clear()
          ..addAll(loaded);
        _acceptedCount =
            _events.where((e) => e.status == AccessStatus.accepted).length;
        _refusedCount =
            _events.where((e) => e.status == AccessStatus.refused).length;
      });
    } catch (_) {
      // Backend hors-ligne : on garde les donnees locales
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _headerEntranceController.dispose();
    super.dispose();
  }

  List<AccessEvent> get _filteredEvents {
    if (_selectedFilter == 'Acceptés') {
      return _events.where((e) => e.status == AccessStatus.accepted).toList();
    } else if (_selectedFilter == 'Refusés') {
      return _events.where((e) => e.status == AccessStatus.refused).toList();
    }
    return _events;
  }

  void _simulateNewScan() {
    HapticFeedback.lightImpact();
    final template = _simulatedPool[_simIndex % _simulatedPool.length];
    _simIndex++;

    final newEvent = AccessEvent(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      badgeName: template.badgeName,
      role: template.role,
      dateTime: "À l'instant",
      timeOnly:
          "${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}",
      status: template.status,
      rfidUid: template.rfidUid,
      readerLocation: template.readerLocation,
      labZone: template.labZone,
      latitude: template.latitude,
      longitude: template.longitude,
    );

    setState(() {
      _events.insert(0, newEvent);
      if (newEvent.status == AccessStatus.accepted) {
        _acceptedCount++;
      } else {
        _refusedCount++;
      }
      if (_selectedFilter == 'Tous') {
        _listKey.currentState?.insertItem(
          0,
          duration: const Duration(milliseconds: 450),
        );
      }
    });
  }

  void _openBadgeManagement() {
    Navigator.of(context).push(
      createSmoothRoute(const BadgeManagementScreen()),
    );
  }

  void _showEventDetails(AccessEvent event) {
    HapticFeedback.mediumImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Détails du scan',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (context, anim1, anim2) {
        return _EventDetailPopup(event: event);
      },
      transitionBuilder: (context, anim, secAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
        );
        return ScaleTransition(
          scale: Tween<double>(begin: 0.85, end: 1.0).animate(curved),
          child: FadeTransition(
            opacity: anim,
            child: child,
          ),
        );
      },
    );
  }

  void _showProfileSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderGray,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.darkBlue,
                  child: Icon(Icons.admin_panel_settings_rounded,
                      color: AppColors.tealAccent),
                ),
                title: Text(
                  'Administrateur LabGuard',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkBlue,
                  ),
                ),
                subtitle: Text('admin@labguard.io • Contrôleur RFID en ligne'),
              ),
              const Divider(color: Color(0xFFF1F5F9)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined,
                    color: AppColors.darkBlue),
                title: const Text(
                  'Gestion des badges RFID',
                  style: TextStyle(
                    color: AppColors.darkBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openBadgeManagement();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.settings_outlined,
                    color: AppColors.darkBlue),
                title: const Text(
                  'Paramètres & ESP32',
                  style: TextStyle(
                    color: AppColors.darkBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    createSmoothRoute(const SettingsScreen()),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.logout_rounded, color: AppColors.errorRed),
                title: const Text(
                  'Se déconnecter',
                  style: TextStyle(
                    color: AppColors.errorRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).pushReplacement(
                    createSmoothRoute(const LoginScreen()),
                  );
                },
              ),
            ],
          ),
        );
      },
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
        titleSpacing: 16,
        title: Row(
          children: [
            const Text(
              'Historique',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.darkBlue,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final scale =
                    1.0 + (0.6 * math.sin(_pulseController.value * math.pi));
                final opacity =
                    (1.0 - _pulseController.value).clamp(0.0, 0.6);
                return SizedBox(
                  width: 14,
                  height: 14,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.successGreen
                                .withValues(alpha: opacity),
                          ),
                        ),
                      ),
                      Container(
                        width: 6.5,
                        height: 6.5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.successGreen,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openBadgeManagement,
            tooltip: 'Gestion des badges',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF0FDFA),
              side: BorderSide(
                  color: AppColors.tealAccent.withValues(alpha: 0.35)),
            ),
            icon: const Icon(
              Icons.badge_outlined,
              color: AppColors.darkBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: IconButton(
              onPressed: _showProfileSheet,
              tooltip: 'Profil',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFF8FAFC),
                side: const BorderSide(color: AppColors.borderGray),
              ),
              icon: const Icon(
                Icons.manage_accounts_outlined,
                color: AppColors.darkBlue,
                size: 20,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFF1F5F9)),
        ),
      ),
      body: Column(
        children: [
          FadeTransition(
            opacity: _headerEntranceController,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.15),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: _headerEntranceController,
                curve: Curves.easeOutCubic,
              )),
              child: Container(
                color: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryMetric(
                        dotColor: AppColors.successGreen,
                        label: 'Acceptés',
                        count: _acceptedCount,
                        countColor: const Color(0xFF15803D),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 38,
                      color: const Color(0xFFF1F5F9),
                    ),
                    Expanded(
                      child: _SummaryMetric(
                        dotColor: AppColors.errorRed,
                        label: 'Refusés',
                        count: _refusedCount,
                        countColor: AppColors.errorRed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),

          // Filters Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: ['Tous', 'Acceptés', 'Refusés'].map((label) {
                final isSelected = _selectedFilter == label;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.darkBlue,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedFilter = label);
                      }
                    },
                    backgroundColor: Colors.white,
                    selectedColor: AppColors.darkBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.darkBlue
                            : AppColors.borderGray,
                      ),
                    ),
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 4),

          // Logs List rendered as cards
          Expanded(
            child: _selectedFilter == 'Tous'
                ? AnimatedList(
                    key: _listKey,
                    initialItemCount: _events.length,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
                            .copyWith(bottom: 88),
                    itemBuilder: (context, index, animation) {
                      final event = _events[index];
                      return SizeTransition(
                        sizeFactor: CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ),
                        child: FadeTransition(
                          opacity: animation,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _AccessLogCard(
                              event: event,
                              onTap: () => _showEventDetails(event),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
                            .copyWith(bottom: 88),
                    itemCount: _filteredEvents.length,
                    itemBuilder: (context, index) {
                      final event = _filteredEvents[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AccessLogCard(
                          event: event,
                          onTap: () => _showEventDetails(event),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _simulateNewScan,
        backgroundColor: AppColors.darkBlue,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.nfc_rounded,
            color: AppColors.tealAccent, size: 20),
        label: const Text(
          'Simuler scan RFID',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final Color dotColor;
  final String label;
  final int count;
  final Color countColor;

  const _SummaryMetric({
    required this.dotColor,
    required this.label,
    required this.count,
    required this.countColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.slateText,
          ),
        ),
        const SizedBox(width: 10),
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: count, end: count),
          duration: const Duration(milliseconds: 350),
          builder: (context, value, _) {
            return Text(
              '$value',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: countColor,
              ),
            );
          },
        ),
      ],
    );
  }
}

// History Item as an Elevated Card
class _AccessLogCard extends StatelessWidget {
  final AccessEvent event;
  final VoidCallback onTap;

  const _AccessLogCard({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isAccepted = event.status == AccessStatus.accepted;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAccepted
              ? AppColors.borderGray
              : const Color(0xFFFCA5A5).withValues(alpha: 0.5),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Icon Avatar
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isAccepted
                        ? const Color(0xFFF0FDF4)
                        : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isAccepted
                          ? const Color(0xFFBBF7D0)
                          : const Color(0xFFFECACA),
                    ),
                  ),
                  child: Icon(
                    isAccepted
                        ? Icons.badge_outlined
                        : Icons.gpp_bad_rounded,
                    color: isAccepted
                        ? AppColors.successGreen
                        : AppColors.errorRed,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),

                // Center Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.badgeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              event.labZone.split(' - ').first,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              event.readerLocation,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.slateText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 13,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            event.timeOnly,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slateText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '• ${event.rfidUid}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Courier',
                                fontSize: 10.5,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Pill & Chevron
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _StatusPill(isAccepted: isAccepted),
                    const SizedBox(height: 8),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: Color(0xFFCBD5E1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Modern Animated Popup Dialog with Analog Clock & Realistic Radar Mini-Map
class _EventDetailPopup extends StatelessWidget {
  final AccessEvent event;

  const _EventDetailPopup({required this.event});

  @override
  Widget build(BuildContext context) {
    final isAccepted = event.status == AccessStatus.accepted;

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width * 0.90,
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                decoration: BoxDecoration(
                  color: isAccepted
                      ? const Color(0xFF0F2537)
                      : const Color(0xFF7F1D1D),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isAccepted
                            ? Icons.verified_user_rounded
                            : Icons.warning_amber_rounded,
                        color: isAccepted
                            ? AppColors.tealAccent
                            : const Color(0xFFFCA5A5),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.badgeName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            event.role,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              // Content Body (Scrollable if screen is small)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clock UI & RFID UID Row
                      Row(
                        children: [
                          // Analog Clock Widget
                          _AnalogClockWidget(timeStr: event.timeOnly),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.access_time_filled_rounded,
                                      size: 16,
                                      color: AppColors.darkBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      event.dateTime,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.darkBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.nfc_rounded,
                                          size: 14, color: AppColors.slateText),
                                      const SizedBox(width: 6),
                                      Text(
                                        event.rfidUid,
                                        style: const TextStyle(
                                          fontFamily: 'Courier',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.darkBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _StatusPill(isAccepted: isAccepted),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Divider(color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 12),

                      // Location & Lab Information
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.pin_drop_rounded,
                                color: AppColors.tealAccent,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Emplacement du scan',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.darkBlue,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.darkBlue,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              event.labZone.split(' - ').first,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${event.readerLocation} (${event.labZone})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.slateText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Radar / Interactive Mini Map with coordinates
                      _RadarMiniMapWidget(
                        labZone: event.labZone,
                        latitude: event.latitude,
                        longitude: event.longitude,
                        isAccepted: isAccepted,
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Fermer les détails',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Analog Clock Graphic with Real Hands
class _AnalogClockWidget extends StatelessWidget {
  final String timeStr; // e.g., "14:32"

  const _AnalogClockWidget({required this.timeStr});

  @override
  Widget build(BuildContext context) {
    int hour = 12;
    int minute = 0;
    try {
      final parts = timeStr.split(':');
      hour = int.parse(parts[0]) % 12;
      minute = int.parse(parts[1]);
    } catch (_) {}

    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.darkBlue, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _ClockPainter(hour: hour, minute: minute),
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  final int hour;
  final int minute;

  _ClockPainter({required this.hour, required this.minute});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Center pivot
    final pivotPaint = Paint()
      ..color = AppColors.tealAccent
      ..style = PaintingStyle.fill;

    // Hour hand
    final hourAngle =
        ((hour + (minute / 60)) * (math.pi / 6)) - (math.pi / 2);
    final hourHandPaint = Paint()
      ..color = AppColors.darkBlue
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final hourEnd = Offset(
      center.dx + (radius * 0.48 * math.cos(hourAngle)),
      center.dy + (radius * 0.48 * math.sin(hourAngle)),
    );
    canvas.drawLine(center, hourEnd, hourHandPaint);

    // Minute hand
    final minAngle = (minute * (math.pi / 30)) - (math.pi / 2);
    final minHandPaint = Paint()
      ..color = AppColors.tealAccent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final minEnd = Offset(
      center.dx + (radius * 0.72 * math.cos(minAngle)),
      center.dy + (radius * 0.72 * math.sin(minAngle)),
    );
    canvas.drawLine(center, minEnd, minHandPaint);

    canvas.drawCircle(center, 3.5, pivotPaint);
  }

  @override
  bool shouldRepaint(covariant _ClockPainter oldDelegate) =>
      oldDelegate.hour != hour || oldDelegate.minute != minute;
}

// Mini Map Graphic with Radar Grid & GPS Coordinates
class _RadarMiniMapWidget extends StatelessWidget {
  final String labZone;
  final double latitude;
  final double longitude;
  final bool isAccepted;

  const _RadarMiniMapWidget({
    required this.labZone,
    required this.latitude,
    required this.longitude,
    required this.isAccepted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // Grid and radar lines
            CustomPaint(
              size: const Size(double.infinity, 140),
              painter: _MapGridPainter(),
            ),

            // Beacon Marker
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isAccepted
                          ? AppColors.tealAccent.withValues(alpha: 0.25)
                          : AppColors.errorRed.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: isAccepted
                            ? AppColors.tealAccent
                            : AppColors.errorRed,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: isAccepted
                                ? AppColors.tealAccent
                                : AppColors.errorRed,
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      labZone,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // GPS Lat / Long Badge
            Positioned(
              left: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.satellite_alt_rounded,
                      color: AppColors.tealAccent,
                      size: 12,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'GPS: ${latitude.toStringAsFixed(4)}° N, ${longitude.toStringAsFixed(4)}° E',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontFamily: 'Courier',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 1;

    // Draw grid
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Concentric radar circles
    final circlePaint = Paint()
      ..color = const Color(0xFF334155).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, 28, circlePaint);
    canvas.drawCircle(center, 54, circlePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatusPill extends StatelessWidget {
  final bool isAccepted;

  const _StatusPill({required this.isAccepted});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isAccepted ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isAccepted ? 'Accepté' : 'Refusé',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isAccepted ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
        ),
      ),
    );
  }
}
