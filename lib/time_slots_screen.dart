import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';

class TimeRange {
  TimeOfDay start;
  TimeOfDay end;

  TimeRange({
    this.start = const TimeOfDay(hour: 8, minute: 0),
    this.end = const TimeOfDay(hour: 18, minute: 0),
  });

  String formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class DaySchedule {
  final String shortLabel; // L, M, M, J, V, S, D
  final String fullName;   // Lundi, Mardi, etc.
  bool isActive;
  final List<TimeRange> ranges;

  DaySchedule({
    required this.shortLabel,
    required this.fullName,
    required this.isActive,
    required this.ranges,
  });
}

class TimeSlotsScreen extends StatefulWidget {
  final String badgeTitle;
  final String badgeUid;

  const TimeSlotsScreen({
    super.key,
    this.badgeTitle = 'Badge de Farah',
    this.badgeUid = 'A1:B2:C3:D4',
  });

  @override
  State<TimeSlotsScreen> createState() => _TimeSlotsScreenState();
}

class _TimeSlotsScreenState extends State<TimeSlotsScreen> {
  bool _isSaving = false;

  // Lundi à Vendredi actifs par défaut ; Samedi (S) et Dimanche (D) grisés/inactifs
  late final List<DaySchedule> _weekDays = [
    DaySchedule(
      shortLabel: 'L',
      fullName: 'Lundi',
      isActive: true,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'M',
      fullName: 'Mardi',
      isActive: true,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'M',
      fullName: 'Mercredi',
      isActive: true,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'J',
      fullName: 'Jeudi',
      isActive: true,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'V',
      fullName: 'Vendredi',
      isActive: true,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'S',
      fullName: 'Samedi',
      isActive: false,
      ranges: [TimeRange()],
    ),
    DaySchedule(
      shortLabel: 'D',
      fullName: 'Dimanche',
      isActive: false,
      ranges: [TimeRange()],
    ),
  ];

  void _toggleDay(DaySchedule day) {
    HapticFeedback.selectionClick();
    setState(() {
      day.isActive = !day.isActive;
      if (day.isActive && day.ranges.isEmpty) {
        day.ranges.add(TimeRange());
      }
    });
  }

  Future<void> _pickTime({
    required TimeRange range,
    required bool isStart,
  }) async {
    final initial = isStart ? range.start : range.end;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Heure de début (De)' : 'Heure de fin (À)',
      cancelText: 'Annuler',
      confirmText: 'Valider',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppColors.darkBlue,
                onPrimary: Colors.white,
                secondary: AppColors.tealAccent,
                surface: Colors.white,
              ),
            ),
            child: child!,
          ),
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          range.start = picked;
        } else {
          range.end = picked;
        }
      });
    }
  }

  void _addRangeToDay(DaySchedule day) {
    HapticFeedback.lightImpact();
    setState(() {
      day.ranges.add(
        TimeRange(
          start: const TimeOfDay(hour: 19, minute: 0),
          end: const TimeOfDay(hour: 21, minute: 0),
        ),
      );
    });
  }

  void _removeRangeFromDay(DaySchedule day, int index) {
    HapticFeedback.lightImpact();
    setState(() {
      day.ranges.removeAt(index);
    });
  }

  Future<void> _saveSchedule() async {
    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);

    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.tealAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Plages horaires enregistrées pour ${widget.badgeTitle}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.darkBlue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final activeDays = _weekDays.where((d) => d.isActive).toList();

    return Scaffold(
      backgroundColor: AppColors.lightGrayBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.darkBlue,
            size: 20,
          ),
          tooltip: 'Retour',
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Plages horaires - ${widget.badgeTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'UID : ${widget.badgeUid} • ${activeDays.length} jour${activeDays.length > 1 ? 's' : ''} actif${activeDays.length > 1 ? 's' : ''}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.slateText,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.borderGray),
        ),
      ),
      body: Column(
        children: [
          // --- SÉLECTEUR DE JOURS (L, M, M, J, V, S, D) ---
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jours autorisés',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slateText,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: _weekDays.map((day) {
                    return _DayToggleChip(
                      label: day.shortLabel,
                      isActive: day.isActive,
                      onTap: () => _toggleDay(day),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: AppColors.borderGray),

          // --- CARTES DE PLAGES HORAIRES PAR JOUR ACTIF ---
          Expanded(
            child: activeDays.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderGray),
                            ),
                            child: const Icon(
                              Icons.event_busy_rounded,
                              color: AppColors.slateText,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Aucun jour sélectionné',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkBlue,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Activez au moins un jour de la semaine ci-dessus pour définir des horaires d\'accès.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.slateText,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: activeDays.length,
                    itemBuilder: (context, index) {
                      final day = activeDays[index];
                      return _DayTimeRangeCard(
                        day: day,
                        onPickStart: (range) =>
                            _pickTime(range: range, isStart: true),
                        onPickEnd: (range) =>
                            _pickTime(range: range, isStart: false),
                        onAddRange: () => _addRangeToDay(day),
                        onRemoveRange: (rangeIndex) =>
                            _removeRangeFromDay(day, rangeIndex),
                      );
                    },
                  ),
          ),

          // --- BOUTON ENREGISTRER EN BAS ---
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(top: BorderSide(color: AppColors.borderGray)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkBlue.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveSchedule,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkBlue,
                    foregroundColor: Colors.white,
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _isSaving
                        ? const SizedBox(
                            key: ValueKey('saving'),
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.tealAccent),
                            ),
                          )
                        : const Row(
                            key: ValueKey('save-text'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_rounded,
                                  color: AppColors.tealAccent, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Enregistrer',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayToggleChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _DayToggleChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.lightBlueFill // Bleu clair distinct pour jour actif
              : const Color(0xFFF1F5F9), // Gris doux pour S et D inactifs
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: isActive
                ? const Color(0xFF7DD3FC)
                : const Color(0xFFE2E8F0),
            width: isActive ? 1.5 : 1.0,
          ),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: isActive
                ? AppColors.lightBlueText
                : const Color(0xFF94A3B8),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class _DayTimeRangeCard extends StatelessWidget {
  final DaySchedule day;
  final ValueChanged<TimeRange> onPickStart;
  final ValueChanged<TimeRange> onPickEnd;
  final VoidCallback onAddRange;
  final ValueChanged<int> onRemoveRange;

  const _DayTimeRangeCard({
    required this.day,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onAddRange,
    required this.onRemoveRange,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGray),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkBlue.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête du jour (ex: 'Lundi')
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.tealAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    day.fullName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkBlue,
                    ),
                  ),
                ],
              ),
              Text(
                '${day.ranges.length} plage${day.ranges.length > 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.slateText,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Liste des sélecteurs 'De : 08:00' et 'À : 18:00'
          ...List.generate(day.ranges.length, (i) {
            final range = day.ranges[i];
            return Padding(
              padding: EdgeInsets.only(bottom: i < day.ranges.length - 1 ? 10 : 0),
              child: Row(
                children: [
                  Expanded(
                    child: _TimeChipButton(
                      prefix: 'De :',
                      timeText: range.formatTime(range.start),
                      onTap: () => onPickStart(range),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                  Expanded(
                    child: _TimeChipButton(
                      prefix: 'À :',
                      timeText: range.formatTime(range.end),
                      onTap: () => onPickEnd(range),
                    ),
                  ),
                  if (day.ranges.length > 1) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => onRemoveRange(i),
                      tooltip: 'Supprimer cette plage',
                      style: IconButton.styleFrom(
                        foregroundColor: const Color(0xFFEF4444),
                        backgroundColor: const Color(0xFFFEF2F2),
                        minimumSize: const Size(34, 34),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 17),
                    ),
                  ],
                ],
              ),
            );
          }),

          const SizedBox(height: 10),

          // Bouton subtil 'Ajouter une plage'
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onAddRange,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF0D9488),
                backgroundColor: const Color(0xFFF0FDFA),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Ajouter une plage',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeChipButton extends StatelessWidget {
  final String prefix;
  final String timeText;
  final VoidCallback onTap;

  const _TimeChipButton({
    required this.prefix,
    required this.timeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderGray),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              prefix,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.slateText,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              timeText,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}