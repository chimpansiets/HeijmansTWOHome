import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/home_profile.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/weather_settings_card.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});

  final HomeController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  late HomeProfile _draft;
  late TextEditingController _nameController;
  late TextEditingController _addressController;
  int _step = 0;

  static const _totalSteps = 3;

  @override
  void initState() {
    super.initState();
    _draft = widget.controller.profile;
    _nameController = TextEditingController(text: _draft.homeName);
    _addressController = TextEditingController(text: _draft.address);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _syncTextFields() {
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    _draft = _draft.copyWith(
      homeName: name.isEmpty ? 'Heijmans TWO Home' : name,
      address: address.isEmpty ? 'Nieuwbouwwoning' : address,
    );
  }

  Future<void> _goToStep(int next) async {
    _syncTextFields();
    setState(() => _step = next);
    await _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _pickDeliveryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.deliveryDate,
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null) {
      setState(() {
        _draft = _draft.copyWith(deliveryDate: picked);
      });
    }
  }

  Future<void> _finish() async {
    _syncTextFields();
    await widget.controller.completeOnboarding(_draft);
  }

  @override
  Widget build(BuildContext context) {
    final activeTaskCount = widget.controller.previewTaskCountFor(_draft);

    return Scaffold(
      backgroundColor: AppTheme.warmCanvas,
      body: SafeArea(
        child: Column(
          children: [
            // Progress header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Stap ${_step + 1} van $_totalSteps',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.forestPrimary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '$activeTaskCount taken actief',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (_step + 1) / _totalSteps,
                      minHeight: 6,
                      backgroundColor: AppTheme.inkDark.withValues(alpha: 0.08),
                      color: AppTheme.forestPrimary,
                    ),
                  ),
                ],
              ),
            ),

            // Step pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildStepWelcome(),
                  _buildStepOptions(),
                  _buildStepEnvironment(activeTaskCount),
                ],
              ),
            ),

            // Bottom navigation bar
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                color: AppTheme.cardSurface,
                border: Border(
                  top: BorderSide(
                    color: AppTheme.inkDark.withValues(alpha: 0.07),
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _goToStep(_step - 1),
                        child: const Text('Vorige'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _step < _totalSteps - 1
                          ? () => _goToStep(_step + 1)
                          : _finish,
                      child: Text(
                        _step < _totalSteps - 1
                            ? 'Volgende'
                            : 'Start mijn woningapp',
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
  }

  Widget _buildStepWelcome() {
    final dateFmt = DateFormat('d MMMM yyyy', 'nl_NL');
    final inDustPhase = _draft.isInConstructionDustPhase();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isToday =
        _draft.deliveryDate.year == today.year &&
        _draft.deliveryDate.month == today.month &&
        _draft.deliveryDate.day == today.day;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.forestPrimary, Color(0xFF2B665B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.home_rounded, color: Colors.white, size: 34),
              SizedBox(height: 12),
              Text(
                'Welkom in je nieuwe Heijmans TWO woning',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'In 3 korte stappen stemmen we het onderhoudsplan en woningdossier af op jouw keuzes. Je kunt alles later altijd aanpassen.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Jouw woning',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppTheme.inkDark,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Naam woning',
            prefixIcon: Icon(Icons.home_outlined),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Adres of kavel (optioneel)',
            prefixIcon: Icon(Icons.place_outlined),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: AppTheme.forestPrimary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Opleverdatum woning',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${dateFmt.format(_draft.deliveryDate)}${inDustPhase ? ' • Bouwstof-fase actief' : ''}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.forestPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _pickDeliveryDate,
                      child: const Text('Wijzig'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Vandaag'),
                      selected: isToday,
                      onSelected: (_) => setState(() {
                        _draft = _draft.copyWith(deliveryDate: today);
                      }),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.edit_calendar_outlined, size: 16),
                      label: const Text('Andere datum kiezen...'),
                      onPressed: _pickDeliveryDate,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Alle onderhoudsintervallen, garantieperiodes en de 6 maanden bouwstof-fase worden vanaf deze datum gepland.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      color: AppTheme.forestPrimary,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Standaard in je Heijmans TWO woning',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Deze onderdelen heeft elke Heijmans TWO woning en staan automatisch voor je klaar — daar hoef je niets voor te kiezen:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.inkMuted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    _IncludedChip(
                      icon: Icons.thermostat_rounded,
                      label: 'Warmtepomp',
                    ),
                    _IncludedChip(
                      icon: Icons.air_rounded,
                      label: 'WTW-ventilatie',
                    ),
                    _IncludedChip(
                      icon: Icons.solar_power_rounded,
                      label: 'Zonnepanelen & omvormer',
                    ),
                    _IncludedChip(
                      icon: Icons.home_repair_service_rounded,
                      label: 'Gebouwschil & tuin',
                    ),
                    _IncludedChip(
                      icon: Icons.shield_outlined,
                      label: 'Veiligheid & meterkast',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepOptions() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const Text(
          'Welke extra keuzes heb jij?',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.inkDark,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Geef aan wat bij jouw keuken, dak of meerwerk van toepassing is. Onderdelen die je niet kiest laten we weg uit je onderhoudslijst en dossier.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppTheme.inkMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        _OptionTile(
          icon: Icons.water_drop_rounded,
          title: 'Quooker',
          subtitle:
              'Kokendwaterkraan gekozen bij de keukenleverancier (perlator, HiTAC-filter & reservoir).',
          selected: _draft.hasQuooker,
          onTap: () => setState(() {
            final next = !_draft.hasQuooker;
            _draft = _draft.copyWith(
              hasQuooker: next,
              hasQuookerCube: next ? _draft.hasQuookerCube : false,
            );
          }),
        ),
        if (_draft.hasQuooker) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _OptionTile(
              icon: Icons.bubble_chart_outlined,
              title: 'Inclusief Quooker CUBE',
              subtitle:
                  'Gekoeld & bruisend water (activeert 3.500 L filtermeter & CO₂-melding).',
              selected: _draft.hasQuookerCube,
              onTap: () => setState(() {
                _draft = _draft.copyWith(
                  hasQuookerCube: !_draft.hasQuookerCube,
                );
              }),
            ),
          ),
        ],
        const SizedBox(height: 10),
        _OptionTile(
          icon: Icons.opacity_rounded,
          title: 'Waterontharder',
          subtitle:
              'Zoutniveau controleren, regeneratiezout bijvullen en periodiek harscleaner.',
          selected: _draft.hasWaterSoftener,
          onTap: () => setState(() {
            _draft = _draft.copyWith(
              hasWaterSoftener: !_draft.hasWaterSoftener,
            );
          }),
        ),
        const SizedBox(height: 10),
        _OptionTile(
          icon: Icons.eco_rounded,
          title: 'Groendak / Sedumdak',
          subtitle:
              'Sedum op berging, uitbouw of dak (2x/jaar wieden, bemesten & afvoeren checken).',
          selected: _draft.hasSedumRoof,
          onTap: () => setState(() {
            _draft = _draft.copyWith(hasSedumRoof: !_draft.hasSedumRoof);
          }),
        ),
        const SizedBox(height: 10),
        _OptionTile(
          icon: Icons.garage_outlined,
          title: 'Garagedeur',
          subtitle: 'Jaarlijks smeren met teflonspray en rubbers controleren.',
          selected: _draft.hasGarageDoor,
          onTap: () => setState(() {
            _draft = _draft.copyWith(hasGarageDoor: !_draft.hasGarageDoor);
          }),
        ),
        const SizedBox(height: 10),
        _OptionTile(
          icon: Icons.apartment_rounded,
          title: 'VvE / Gezamenlijk MJOP',
          subtitle:
              'Alleen nodig bij een VvE (herziening Meerjarenonderhoudsplan elke 5 jaar).',
          selected: _draft.hasVve,
          onTap: () => setState(() {
            _draft = _draft.copyWith(hasVve: !_draft.hasVve);
          }),
        ),
      ],
    );
  }

  Widget _buildStepEnvironment(int activeTaskCount) {
    final usesWaterHardness = _draft.hasWaterSoftener || _draft.hasQuooker;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const Text(
          'Jouw omgeving & planning',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.inkDark,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Op basis van je woonomgeving schalen we de onderhoudsfrequenties automatisch slim bij.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppTheme.inkMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Nabij drukke weg of snelweg'),
                subtitle: const Text(
                  'WTW-filterset wordt 4x per jaar i.p.v. 2x per jaar ingepland',
                ),
                value: _draft.nearBusyRoad,
                onChanged: (v) =>
                    setState(() => _draft = _draft.copyWith(nearBusyRoad: v)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Veel bomen rondom de woning'),
                subtitle: Text(
                  _draft.hasSedumRoof
                      ? '2x per jaar dakgoten reinigen + extra november-check voor sedumdak'
                      : '2x per jaar dakgoten & hemelwaterafvoeren reinigen',
                ),
                value: _draft.manyTreesNearby,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(manyTreesNearby: v),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Seizoensbundeling (Voorjaar & Najaar)'),
                subtitle: const Text(
                  'Groepeer losse buiten- en installatietaken in twee overzichtelijke rondes',
                ),
                value: _draft.bundleSeasonalReminders,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(bundleSeasonalReminders: v),
                ),
              ),
            ],
          ),
        ),
        if (usesWaterHardness) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Lokale waterhardheid',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${_draft.waterHardnessDh.toStringAsFixed(1)} °dH (${_draft.waterHardnessLabel})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestPrimary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _draft.waterHardnessDh,
                    min: 2,
                    max: 16,
                    divisions: 28,
                    activeColor: AppTheme.forestPrimary,
                    onChanged: (v) => setState(
                      () => _draft = _draft.copyWith(waterHardnessDh: v),
                    ),
                  ),
                  const Text(
                    'Stemmen we af op je waterontharder en/of Quooker-filters.',
                    style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        OnboardingWeatherCard(
          controller: widget.controller,
          draft: _draft,
          onChanged: (updated) => setState(() => _draft = updated),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.forestPrimary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppTheme.forestPrimary.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.forestPrimary,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jouw plan is klaar ($activeTaskCount taken)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Je keuzes worden direct opgeslagen op dit apparaat en zijn altijd te wijzigen via het Woning-tabje.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IncludedChip extends StatelessWidget {
  const _IncludedChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.warmCanvas,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.forestPrimary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.forestPrimary.withValues(alpha: 0.06)
          : AppTheme.cardSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppTheme.forestPrimary
                  : AppTheme.inkDark.withValues(alpha: 0.08),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.forestPrimary.withValues(alpha: 0.14)
                      : AppTheme.warmCanvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: selected ? AppTheme.forestPrimary : AppTheme.inkMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected
                    ? AppTheme.forestPrimary
                    : AppTheme.inkMuted.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
