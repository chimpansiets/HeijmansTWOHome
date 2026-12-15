import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/notification_scheduler_service.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/backup_restore_helper.dart';
import '../widgets/weather_settings_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.controller,
    this.backupHelper = const BackupRestoreHelper(),
  });

  final HomeController controller;
  final BackupRestoreHelper backupHelper;

  Future<void> _editBasicInfo(BuildContext context) async {
    final profile = controller.profile;
    final nameCtrl = TextEditingController(text: profile.homeName);
    final addressCtrl = TextEditingController(text: profile.address);

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Woninggegevens'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Naam woning'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: addressCtrl,
              decoration: const InputDecoration(labelText: 'Adres / kavel'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () async {
              await controller.updateProfile(
                profile.copyWith(
                  homeName: nameCtrl.text.trim().isEmpty
                      ? profile.homeName
                      : nameCtrl.text.trim(),
                  address: addressCtrl.text.trim().isEmpty
                      ? profile.address
                      : addressCtrl.text.trim(),
                ),
              );
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Opslaan'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    addressCtrl.dispose();
  }

  Future<void> _pickDeliveryDate(BuildContext context) async {
    final profile = controller.profile;
    final picked = await showDatePicker(
      context: context,
      initialDate: profile.deliveryDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null) {
      await controller.updateProfile(profile.copyWith(deliveryDate: picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = controller.profile;
    final dateFmt = DateFormat('d MMMM yyyy', 'nl_NL');
    final usesWaterHardness = profile.hasWaterSoftener || profile.hasQuooker;

    return Scaffold(
      appBar: AppBar(title: const Text('Mijn Woning')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Woningprofiel basis
          const _SectionHeader(
            title: 'Woningprofiel',
            subtitle: 'Startpunt voor planning, bouwstof-fase en garantie',
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.home_outlined,
                    color: AppTheme.forestPrimary,
                  ),
                  title: Text(
                    profile.homeName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(profile.address),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _editBasicInfo(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.calendar_today_outlined,
                    color: AppTheme.forestPrimary,
                  ),
                  title: const Text('Opleverdatum'),
                  subtitle: Text(
                    '${dateFmt.format(profile.deliveryDate)}${profile.isInConstructionDustPhase() ? ' • Bouwstof-fase actief' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickDeliveryDate(context),
                ),
              ],
            ),
          ),

          // Standaard in Heijmans TWO
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Standaard in je Heijmans TWO woning',
            subtitle: 'Altijd actief in je onderhoudsplan en woningdossier',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _StandardChip(
                    icon: Icons.thermostat_rounded,
                    label: 'All-electric warmtepomp',
                  ),
                  _StandardChip(
                    icon: Icons.air_rounded,
                    label: 'WTW-ventilatiesysteem',
                  ),
                  _StandardChip(
                    icon: Icons.solar_power_rounded,
                    label: 'Zonnepanelen & omvormer',
                  ),
                  _StandardChip(
                    icon: Icons.shield_outlined,
                    label: 'Veiligheid & meterkast',
                  ),
                ],
              ),
            ),
          ),

          // Optionele keuzes & meerwerk
          const SizedBox(height: 22),
          _SectionHeader(
            title: 'Jouw keuzes & meerwerk',
            subtitle:
                '${controller.evaluatedTasks.length} onderhoudstaken actief op basis van jouw keuzes',
          ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Quooker'),
                  subtitle: const Text('Via keukenleverancier gekozen'),
                  value: profile.hasQuooker,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(
                      hasQuooker: v,
                      hasQuookerCube: v ? profile.hasQuookerCube : false,
                    ),
                  ),
                ),
                if (profile.hasQuooker) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Quooker CUBE (gekoeld & bruisend)'),
                    subtitle: const Text('Activeert 3.500 L verbruikstrigger'),
                    value: profile.hasQuookerCube,
                    onChanged: (v) => controller.updateProfile(
                      profile.copyWith(hasQuookerCube: v),
                    ),
                  ),
                ],
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Waterontharder'),
                  value: profile.hasWaterSoftener,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(hasWaterSoftener: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Groendak / Sedumdak'),
                  value: profile.hasSedumRoof,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(hasSedumRoof: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Garagedeur'),
                  value: profile.hasGarageDoor,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(hasGarageDoor: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('VvE (MJOP elke 5 jaar)'),
                  value: profile.hasVve,
                  onChanged: (v) =>
                      controller.updateProfile(profile.copyWith(hasVve: v)),
                ),
              ],
            ),
          ),

          // Dynamische intervallen
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Omgeving & dynamische intervallen',
            subtitle:
                'De app schaalt filter-, ontkalkings- en buitenintervallen automatisch mee',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nabij drukke weg of snelweg'),
                    subtitle: const Text(
                      'WTW-filtervervanging schaalt automatisch naar 4x per jaar',
                    ),
                    value: profile.nearBusyRoad,
                    onChanged: (v) => controller.updateProfile(
                      profile.copyWith(nearBusyRoad: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Veel bomen rondom de woning'),
                    subtitle: Text(
                      profile.hasSedumRoof
                          ? 'Extra check in november voor sedumdak en 2x per jaar dakgoten'
                          : '2x per jaar dakgoten reinigen',
                    ),
                    value: profile.manyTreesNearby,
                    onChanged: (v) => controller.updateProfile(
                      profile.copyWith(manyTreesNearby: v),
                    ),
                  ),
                  if (usesWaterHardness) ...[
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Lokale waterhardheid',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${profile.waterHardnessDh.toStringAsFixed(1)} °dH (${profile.waterHardnessLabel})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestPrimary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: profile.waterHardnessDh,
                      min: 2,
                      max: 16,
                      divisions: 28,
                      activeColor: AppTheme.forestPrimary,
                      onChanged: (value) {
                        controller.updateProfile(
                          profile.copyWith(waterHardnessDh: value),
                        );
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Beïnvloedt het zoutverbruik van de waterontharder en eventuele Quooker-filters.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Weer-triggers (Open-Meteo)
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Weer-triggers (Open-Meteo)',
            subtitle:
                'Automatische meldingen bij storm/sneeuw, nachtvorst en droogte',
          ),
          WeatherSettingsCard(controller: controller),

          // Meldingsvoorkeuren & Agenda-export
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Meldingen & agenda',
            subtitle: 'Slimme herinneringen zonder notificatiemoeheid',
          ),
          Card(
            child: Column(
              children: [
                _NotificationStatusTile(controller: controller),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Seizoensbundeling (Voorjaar & Najaar)'),
                  subtitle: const Text(
                    'Groepeer losse buiten- en installatietaken in twee rondes',
                  ),
                  value: profile.bundleSeasonalReminders,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(bundleSeasonalReminders: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Maandelijkse rookmelder-check'),
                  subtitle: const Text('Elke 1e maandag van de maand'),
                  value: profile.monthlySmokeAlarmReminder,
                  onChanged: (v) => controller.updateProfile(
                    profile.copyWith(monthlySmokeAlarmReminder: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Garantie-herinnering vooraf'),
                  subtitle: Text(
                    '${profile.warrantyLeadDays} dagen vóór vervaldatum',
                  ),
                  trailing: DropdownButton<int>(
                    value: profile.warrantyLeadDays,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 14, child: Text('14 dagen')),
                      DropdownMenuItem(value: 30, child: Text('30 dagen')),
                      DropdownMenuItem(value: 60, child: Text('60 dagen')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        controller.updateProfile(
                          profile.copyWith(warrantyLeadDays: v),
                        );
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (controller.notificationPermissionStatus ==
                          NotificationPermissionStatus.granted) ...[
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            await controller.sendTestNotification();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Testmelding verstuurd.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                          ),
                          label: const Text('Testmelding sturen'),
                        ),
                        const SizedBox(height: 10),
                      ] else if (controller.notificationPermissionStatus !=
                          NotificationPermissionStatus.unsupported) ...[
                        FilledButton.icon(
                          onPressed: () async {
                            final status = await controller
                                .requestNotificationPermissionAndSync();
                            if (!context.mounted) return;
                            if (status == NotificationPermissionStatus.denied) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Meldingen staan uit. Zet ze aan in de apparaatinstellingen.',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Instellingen',
                                    onPressed: () =>
                                        controller.openNotificationSettings(),
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.notifications_outlined),
                          label: const Text('Meldingen inschakelen'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      OutlinedButton.icon(
                        onPressed: () async {
                          await controller.exportFullScheduleToCalendar();
                        },
                        icon: const Icon(Icons.event_available_outlined),
                        label: const Text(
                          'Exporteer planning naar agenda (.ics)',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Back-up & Herstel
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Back-up & Herstel',
            subtitle: 'Exporteer of herstel al je woninggegevens als JSON-bestand',
          ),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.download_outlined,
                    color: AppTheme.forestPrimary,
                  ),
                  title: const Text('Back-up exporteren (JSON)'),
                  subtitle: const Text(
                    'Bewaar profiel, historie, taken en dossier op je apparaat of in de cloud',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => backupHelper.exportBackup(context, controller),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.upload_file_outlined,
                    color: AppTheme.forestPrimary,
                  ),
                  title: const Text('Back-up herstellen'),
                  subtitle: const Text(
                    'Importeer een eerder opgeslagen .json back-upbestand',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => backupHelper.importBackupWithConfirmation(
                    context,
                    controller,
                  ),
                ),
                const Divider(height: 1),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Text(
                    'JSON bevat alle gegevens en historie; PDF/foto-bijlagen blijven op dit apparaat.',
                    style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => controller.reopenOnboarding(),
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Welkomstflow opnieuw doorlopen'),
          ),
        ],
      ),
    );
  }
}

class _NotificationStatusTile extends StatelessWidget {
  const _NotificationStatusTile({required this.controller});

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.notificationPermissionStatus;
    final scheduledCount = controller.scheduledNotifications.length;

    final (IconData icon, Color color, String subtitle) = switch (status) {
      NotificationPermissionStatus.granted => (
        Icons.notifications_active_rounded,
        AppTheme.statusOk,
        '$scheduledCount herinneringen ingepland op dit apparaat',
      ),
      NotificationPermissionStatus.denied => (
        Icons.notifications_off_outlined,
        AppTheme.statusSoon,
        'Apparaatmeldingen zijn uitgeschakeld. Schakel ze in via Instellingen of exporteer je planning als .ics.',
      ),
      NotificationPermissionStatus.unknown => (
        Icons.notifications_none_rounded,
        AppTheme.forestPrimary,
        'Geef toestemming om lokale herinneringen voor onderhoud en garantie te ontvangen.',
      ),
      NotificationPermissionStatus.unsupported => (
        Icons.info_outline_rounded,
        AppTheme.inkMuted,
        'Apparaatmeldingen zijn op dit platform niet actief. Gebruik agenda-export (.ics) voor herinneringen.',
      ),
    };

    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Row(
        children: [
          const Text(
            'Meldingsstatus',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              status.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
      ),
      trailing: status == NotificationPermissionStatus.denied
          ? TextButton(
              onPressed: () => controller.openNotificationSettings(),
              child: const Text('Instellingen'),
            )
          : null,
    );
  }
}

class _StandardChip extends StatelessWidget {
  const _StandardChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12.5, color: AppTheme.inkMuted),
          ),
        ],
      ),
    );
  }
}
