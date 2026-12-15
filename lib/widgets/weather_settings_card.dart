import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/home_profile.dart';
import '../models/weather_alert.dart';
import '../services/open_meteo_service.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

class WeatherSettingsCard extends StatefulWidget {
  const WeatherSettingsCard({super.key, required this.controller});

  final HomeController controller;

  @override
  State<WeatherSettingsCard> createState() => _WeatherSettingsCardState();
}

class _WeatherSettingsCardState extends State<WeatherSettingsCard> {
  late final TextEditingController _queryController;
  List<WeatherLocationCandidate> _candidates = const [];
  bool _isSearching = false;
  String? _searchFeedback;

  @override
  void initState() {
    super.initState();
    final profile = widget.controller.profile;
    _queryController = TextEditingController(
      text: profile.postcode ?? profile.locationName ?? '',
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.length < 2) {
      setState(() {
        _candidates = const [];
        _searchFeedback = 'Vul een Nederlandse postcode of plaatsnaam in.';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchFeedback = null;
      _candidates = const [];
    });

    try {
      final results = await widget.controller.searchWeatherLocations(query);
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _candidates = results;
        _searchFeedback = results.isEmpty
            ? 'Geen Nederlandse locatie gevonden voor "$query".'
            : null;
      });
    } on OpenMeteoException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _candidates = const [];
        _searchFeedback = e.message;
      });
    }
  }

  Future<void> _selectCandidate(WeatherLocationCandidate candidate) async {
    final raw = _queryController.text.trim();
    final isPostcodeQuery = RegExp(r'^\d{4}\s*[a-zA-Z]{0,2}$').hasMatch(raw);
    final postcodeToSave = isPostcodeQuery
        ? raw.toUpperCase()
        : candidate.postcode;

    setState(() {
      _candidates = const [];
      _searchFeedback = null;
      _queryController.text = postcodeToSave ?? candidate.name;
    });

    await widget.controller.setWeatherLocation(
      postcode: postcodeToSave,
      locationName: candidate.name,
      latitude: candidate.latitude,
      longitude: candidate.longitude,
      enableAlerts: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final profile = controller.profile;
    final snapshot = controller.weatherSnapshot;
    final timeFmt = DateFormat('d MMM HH:mm', 'nl_NL');

    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              key: const ValueKey('weather_alerts_switch'),
              title: const Text('Automatische weer-triggers'),
              subtitle: const Text(
                'Storm/sneeuw, nachtvorst en droogte via Open-Meteo (geen API-sleutel)',
              ),
              value: profile.weatherAlertsEnabled,
              onChanged: (v) => controller.setWeatherAlertsEnabled(v),
            ),
            if (profile.weatherAlertsEnabled) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (profile.hasWeatherLocation) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.warmCanvas,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              color: AppTheme.forestPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _formatLocationLabel(profile),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AppTheme.inkDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    snapshot != null
                                        ? 'Laatst gecontroleerd: ${timeFmt.format(snapshot.fetchedAt)}'
                                        : 'Nog niet gecontroleerd',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('weather_location_input'),
                            controller: _queryController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _search(),
                            decoration: const InputDecoration(
                              labelText: 'Postcode of plaats',
                              hintText: 'Bijv. 3511 AB of Utrecht',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const ValueKey('weather_location_search_btn'),
                          onPressed: _isSearching ? null : _search,
                          child: _isSearching
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Zoek locatie'),
                        ),
                      ],
                    ),
                    if (_searchFeedback != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _searchFeedback!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.terracottaAccent,
                        ),
                      ),
                    ],
                    if (_candidates.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Kies je locatie:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ..._candidates.map(
                        (candidate) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _selectCandidate(candidate),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.warmCanvas,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppTheme.forestPrimary.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.place_outlined,
                                    size: 18,
                                    color: AppTheme.forestPrimary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      candidate.displayLabel,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                        color: AppTheme.inkDark,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 18,
                                    color: AppTheme.forestPrimary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (controller.lastWeatherError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        controller.lastWeatherError!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.terracottaAccent,
                        ),
                      ),
                    ],
                    if (profile.hasWeatherLocation) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('weather_refresh_now_btn'),
                          onPressed: controller.isRefreshingWeather
                              ? null
                              : () => controller.refreshWeatherAlerts(
                                    force: true,
                                  ),
                          icon: controller.isRefreshingWeather
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Nu controleren'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatLocationLabel(HomeProfile profile) {
    final name = profile.locationName ?? 'Locatie ingesteld';
    final pc = profile.postcode;
    if (pc != null && pc.trim().isNotEmpty) {
      return '$name (${pc.trim()})';
    }
    return name;
  }
}

/// Optional collapsed weather trigger setup card for Onboarding step 3.
class OnboardingWeatherCard extends StatefulWidget {
  const OnboardingWeatherCard({
    super.key,
    required this.controller,
    required this.draft,
    required this.onChanged,
  });

  final HomeController controller;
  final HomeProfile draft;
  final ValueChanged<HomeProfile> onChanged;

  @override
  State<OnboardingWeatherCard> createState() => _OnboardingWeatherCardState();
}

class _OnboardingWeatherCardState extends State<OnboardingWeatherCard> {
  late final TextEditingController _queryController;
  List<WeatherLocationCandidate> _candidates = const [];
  bool _isSearching = false;
  String? _searchFeedback;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: widget.draft.postcode ?? widget.draft.locationName ?? '',
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.length < 2) {
      setState(() {
        _candidates = const [];
        _searchFeedback = 'Vul een Nederlandse postcode of plaatsnaam in.';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchFeedback = null;
      _candidates = const [];
    });

    try {
      final results = await widget.controller.searchWeatherLocations(query);
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _candidates = results;
        _searchFeedback = results.isEmpty
            ? 'Geen Nederlandse locatie gevonden voor "$query".'
            : null;
      });
    } on OpenMeteoException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _candidates = const [];
        _searchFeedback = e.message;
      });
    }
  }

  void _selectCandidate(WeatherLocationCandidate candidate) {
    final raw = _queryController.text.trim();
    final isPostcodeQuery = RegExp(r'^\d{4}\s*[a-zA-Z]{0,2}$').hasMatch(raw);
    final postcodeToSave = isPostcodeQuery
        ? raw.toUpperCase()
        : candidate.postcode;

    setState(() {
      _candidates = const [];
      _searchFeedback = null;
      _queryController.text = postcodeToSave ?? candidate.name;
    });

    widget.onChanged(
      widget.draft.copyWith(
        postcode: postcodeToSave,
        locationName: candidate.name,
        latitude: candidate.latitude,
        longitude: candidate.longitude,
        weatherAlertsEnabled: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            title: const Text('Automatische weer-triggers (Open-Meteo)'),
            subtitle: const Text(
              'Optioneel: waarschuwing bij storm, nachtvorst of langdurige droogte',
            ),
            value: draft.weatherAlertsEnabled,
            onChanged: (v) =>
                widget.onChanged(draft.copyWith(weatherAlertsEnabled: v)),
          ),
          if (draft.weatherAlertsEnabled) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (draft.hasWeatherLocation) ...[
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppTheme.forestPrimary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            draft.postcode != null &&
                                    draft.postcode!.isNotEmpty
                                ? '${draft.locationName} (${draft.postcode})'
                                : (draft.locationName ?? 'Locatie ingesteld'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.forestPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _queryController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _search(),
                          decoration: const InputDecoration(
                            labelText: 'Postcode of plaats',
                            hintText: 'Bijv. 3511 AB of Utrecht',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _isSearching ? null : _search,
                        child: _isSearching
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Zoek locatie'),
                      ),
                    ],
                  ),
                  if (_searchFeedback != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _searchFeedback!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.terracottaAccent,
                      ),
                    ),
                  ],
                  if (_candidates.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ..._candidates.map(
                      (candidate) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.place_outlined,
                          size: 18,
                          color: AppTheme.forestPrimary,
                        ),
                        title: Text(candidate.displayLabel),
                        onTap: () => _selectCandidate(candidate),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
