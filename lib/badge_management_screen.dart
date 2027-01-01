import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'services/api_service.dart';
import 'time_slots_screen.dart';

class RfidBadge {
  final String id;
  String nom;
  String prenom;
  int? age;
  String role;
  String departement;
  final String uid;
  bool isActive;

  RfidBadge({
    required this.id,
    required this.nom,
    this.prenom = '',
    this.age,
    this.role = 'Membre',
    this.departement = '',
    required this.uid,
    this.isActive = true,
  });

  String get userName {
    final full = '$prenom $nom'.trim();
    return full.isEmpty ? 'Carte inconnue' : full;
  }

  factory RfidBadge.fromJson(Map<String, dynamic> json) {
    return RfidBadge(
      id: (json['id'] ?? json['uid'] ?? '').toString(),
      nom: (json['nom'] ?? 'Carte inconnue').toString(),
      prenom: (json['prenom'] ?? '').toString(),
      age: json['age'] is int ? json['age'] as int : int.tryParse('${json['age']}'),
      role: (json['role'] ?? 'Non attribue').toString(),
      departement: (json['departement'] ?? '').toString(),
      uid: (json['uid'] ?? '').toString(),
      isActive: json['autorise'] == true,
    );
  }
}

class BadgeManagementScreen extends StatefulWidget {
  const BadgeManagementScreen({super.key});

  @override
  State<BadgeManagementScreen> createState() => _BadgeManagementScreenState();
}

class _BadgeManagementScreenState extends State<BadgeManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isOffline = false;

  List<RfidBadge> _badges = [];

  @override
  void initState() {
    super.initState();
    _loadBadges();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBadges() async {
    setState(() {
      _isLoading = true;
      _isOffline = false;
    });
    try {
      final data = await ApiService.getBadges();
      if (!mounted) return;
      setState(() {
        _badges = data.map(RfidBadge.fromJson).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isOffline = true;
        if (_badges.isEmpty) {
          _badges = [
            RfidBadge(
              id: 'offline-1',
              nom: 'Carte principale',
              role: 'Administrateur',
              uid: 'A3 F7 0B AD',
              isActive: true,
            ),
          ];
        }
      });
    }
  }

  int get _activeCount => _badges.where((b) => b.isActive).length;
  int get _blockedCount => _badges.where((b) => !b.isActive).length;

  List<RfidBadge> get _filteredBadges {
    if (_searchQuery.isEmpty) return _badges;
    final q = _searchQuery.toLowerCase();
    return _badges
        .where((b) =>
            b.userName.toLowerCase().contains(q) ||
            b.uid.toLowerCase().contains(q) ||
            b.role.toLowerCase().contains(q))
        .toList();
  }

  void _openTimeSlots(RfidBadge badge) {
    final parts = badge.userName.trim().split(' ');
    final shortName = parts.isNotEmpty ? parts.first : badge.uid;
    Navigator.of(context).push(
      createSmoothRoute(
        TimeSlotsScreen(
          badgeTitle: 'Badge de $shortName',
          badgeUid: badge.uid,
        ),
      ),
    );
  }

  Future<void> _toggleBadgeStatus(RfidBadge badge, bool newValue) async {
    HapticFeedback.selectionClick();
    final oldValue = badge.isActive;
    setState(() => badge.isActive = newValue);

    try {
      await ApiService.updateBadge(uid: badge.uid, autorise: newValue);
      if (!mounted) return;
      _showSnack(
        newValue ? 'Badge autorise : ${badge.userName}' : 'Badge bloque : ${badge.userName}',
        newValue ? AppColors.successGreen : AppColors.errorRed,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => badge.isActive = oldValue);
      _showSnack('Impossible de joindre le backend', AppColors.errorRed);
    }
  }

  Future<void> _showBadgeForm({RfidBadge? existing}) async {
    final isEdit = existing != null;
    final uidCtrl = TextEditingController(text: existing?.uid ?? '');
    final nomCtrl = TextEditingController(text: existing?.nom ?? '');
    final prenomCtrl = TextEditingController(text: existing?.prenom ?? '');
    final ageCtrl = TextEditingController(text: existing?.age?.toString() ?? '');
    final roleCtrl = TextEditingController(text: existing?.role ?? 'Membre');
    final deptCtrl = TextEditingController(text: existing?.departement ?? '');
    bool autorise = existing?.isActive ?? true;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderGray,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isEdit ? 'Modifier le badge' : 'Ajouter un badge RFID',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _field(uidCtrl, 'UID RFID (ex: A3 F7 0B AD)', Icons.nfc_rounded, enabled: !isEdit),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _field(prenomCtrl, 'Prenom', Icons.person_outline)),
                        const SizedBox(width: 10),
                        Expanded(child: _field(nomCtrl, 'Nom', Icons.badge_outlined)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: _field(ageCtrl, 'Age', Icons.cake_outlined, keyboardType: TextInputType.number),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: _field(roleCtrl, 'Role', Icons.work_outline),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _field(deptCtrl, 'Departement / Labo', Icons.apartment_rounded),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Badge autorise',
                        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkBlue),
                      ),
                      subtitle: Text(
                        autorise ? 'Acces accepte par la porte' : 'Acces bloque / refuse',
                        style: const TextStyle(fontSize: 12, color: AppColors.slateText),
                      ),
                      activeColor: AppColors.tealAccent,
                      value: autorise,
                      onChanged: (v) => setModalState(() => autorise = v),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                final uid = uidCtrl.text.trim();
                                final nom = nomCtrl.text.trim();
                                if (uid.isEmpty || nom.isEmpty) {
                                  _showSnack('UID et Nom sont obligatoires', AppColors.errorRed);
                                  return;
                                }
                                setModalState(() => saving = true);
                                try {
                                  final parsedAge = int.tryParse(ageCtrl.text.trim());
                                  if (isEdit) {
                                    await ApiService.updateBadge(
                                      uid: existing.uid,
                                      nom: nom,
                                      prenom: prenomCtrl.text.trim(),
                                      age: parsedAge,
                                      role: roleCtrl.text.trim(),
                                      departement: deptCtrl.text.trim(),
                                      autorise: autorise,
                                    );
                                  } else {
                                    await ApiService.createBadge(
                                      uid: uid,
                                      nom: nom,
                                      prenom: prenomCtrl.text.trim(),
                                      age: parsedAge,
                                      role: roleCtrl.text.trim(),
                                      departement: deptCtrl.text.trim(),
                                      autorise: autorise,
                                    );
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _loadBadges();
                                  _showSnack(
                                    isEdit ? 'Badge mis a jour !' : 'Badge enregistre dans MongoDB !',
                                    AppColors.successGreen,
                                  );
                                } catch (_) {
                                  setModalState(() => saving = false);
                                  _showSnack('Erreur de connexion au backend', AppColors.errorRed);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                isEdit ? 'Enregistrer' : 'Ajouter le badge',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool enabled = true,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.slateText),
        filled: true,
        fillColor: enabled ? const Color(0xFFF8FAFC) : const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderGray),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderGray),
        ),
      ),
    );
  }

  void _confirmDeleteBadge(RfidBadge badge) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Supprimer ce badge ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.darkBlue),
        ),
        content: Text(
          'Le badge de ${badge.userName} (${badge.uid}) sera supprime de MongoDB.',
          style: const TextStyle(fontSize: 14, color: AppColors.slateText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler', style: TextStyle(color: AppColors.slateText)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ApiService.deleteBadge(badge.uid);
                await _loadBadges();
                _showSnack('Badge supprime', AppColors.darkBlue);
              } catch (_) {
                _showSnack('Erreur suppression backend', AppColors.errorRed);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredBadges;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isDark ? Colors.white : AppColors.darkBlue,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Gestion des badges',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.darkBlue,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadBadges,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.darkBlue),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFF1F5F9)),
        ),
      ),
      body: Column(
        children: [
          if (_isOffline)
            Container(
              width: double.infinity,
              color: const Color(0xFFFEF2F2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: const Row(
                children: [
                  Icon(Icons.wifi_off_rounded, color: AppColors.errorRed, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Backend non joignable (verifiez ApiService.baseUrl)',
                      style: TextStyle(fontSize: 12, color: AppColors.errorRed, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    _miniStat('Autorises', _activeCount, AppColors.successGreen),
                    const SizedBox(width: 10),
                    _miniStat('Bloques', _blockedCount, AppColors.errorRed),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Rechercher par nom, role ou UID...',
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.slateText),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.borderGray),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.borderGray),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.tealAccent))
                : RefreshIndicator(
                    onRefresh: _loadBadges,
                    color: AppColors.tealAccent,
                    child: list.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text(
                                  'Aucun badge trouve',
                                  style: TextStyle(color: AppColors.slateText, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                            itemCount: list.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final badge = list[index];
                              return _buildBadgeCard(badge);
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showBadgeForm(),
        backgroundColor: AppColors.darkBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_card_rounded, color: AppColors.tealAccent),
        label: const Text('Nouveau badge', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _miniStat(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
            Text('$count', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeCard(RfidBadge badge) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: badge.isActive ? AppColors.borderGray : const Color(0xFFFECACA),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showBadgeForm(existing: badge),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: badge.isActive
                    ? const Color(0xFFF0FDFA)
                    : const Color(0xFFFEF2F2),
                child: Icon(
                  badge.isActive ? Icons.verified_user_rounded : Icons.block_rounded,
                  color: badge.isActive ? AppColors.tealAccent : AppColors.errorRed,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      badge.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${badge.role}${badge.age != null && badge.age! > 0 ? ' • ${badge.age} ans' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.slateText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      badge.uid,
                      style: const TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkBlue,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: badge.isActive,
                    activeColor: AppColors.tealAccent,
                    onChanged: (v) => _toggleBadgeStatus(badge, v),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => _openTimeSlots(badge),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.schedule_rounded, size: 18, color: AppColors.slateText),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _confirmDeleteBadge(badge),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.errorRed),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
