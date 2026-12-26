import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/models/backup.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/quota_selection_tile.dart';

class ChangeRotationQuotasModal extends StatefulWidget {
  const ChangeRotationQuotasModal({required this.scrollController, super.key});

  final ScrollController scrollController;

  @override
  State<ChangeRotationQuotasModal> createState() =>
      _ChangeRotationQuotasModalState();
}

enum QuotaUnits { last, daily, weekly, monthly, yearly }

class _ChangeRotationQuotasModalState extends State<ChangeRotationQuotasModal> {
  AutobackupQuotas selectedQuotas = const AutobackupQuotas(
    last: 3,
    daily: 7,
    weekly: 4,
    monthly: 6,
    yearly: -1,
  );

  // Set initial period to the one currently set
  @override
  void initState() {
    super.initState();
    selectedQuotas =
        context.read<BackupsBloc>().state.autobackupQuotas ?? selectedQuotas;
  }

  String _generateSubtitle(
    final BuildContext context,
    final int value,
    final QuotaUnits unit,
  ) {
    switch (unit) {
      case QuotaUnits.last:
        return value == -1
            ? context.tr('backup.quota_subtitles.last_infinite')
            : context.plural('backup.quota_subtitles.last', value);
      case QuotaUnits.daily:
        if (selectedQuotas.last == -1) {
          return context.tr('backup.quota_subtitles.no_effect');
        }
        return value == -1
            ? context.tr('backup.quota_subtitles.daily_infinite')
            : context.plural('backup.quota_subtitles.daily', value);
      case QuotaUnits.weekly:
        if (selectedQuotas.last == -1 || selectedQuotas.daily == -1) {
          return context.tr('backup.quota_subtitles.no_effect');
        }
        return value == -1
            ? context.tr('backup.quota_subtitles.weekly_infinite')
            : context.plural('backup.quota_subtitles.weekly', value);
      case QuotaUnits.monthly:
        if (selectedQuotas.last == -1 || selectedQuotas.daily == -1) {
          return context.tr('backup.quota_subtitles.no_effect');
        }
        return value == -1
            ? context.tr('backup.quota_subtitles.monthly_infinite')
            : context.plural('backup.quota_subtitles.monthly', value);
      case QuotaUnits.yearly:
        if (selectedQuotas.last == -1 || selectedQuotas.daily == -1) {
          return context.tr('backup.quota_subtitles.no_effect');
        }
        return value == -1
            ? context.tr('backup.quota_subtitles.yearly_infinite')
            : context.plural('backup.quota_subtitles.yearly', value);
    }
  }

  @override
  Widget build(final BuildContext context) {
    final AutobackupQuotas? initialAutobackupQuotas = context
        .watch<BackupsBloc>()
        .state
        .autobackupQuotas;
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 16),
        Text(
          context.tr('backup.rotation_quotas_title'),
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('backup.quotas_only_applied_to_autobackups'),
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        // Accordions for each quota type. When tapped allows to enter a new int value
        // for the quota.
        QuotaSelectionTile(
          title: context.tr('backup.quota_titles.last'),
          subtitle: _generateSubtitle(
            context,
            selectedQuotas.last,
            QuotaUnits.last,
          ),
          value: selectedQuotas.last,
          min: 1,
          max: 30,
          callback: (final double value) {
            setState(() {
              if (value == 31) {
                selectedQuotas = selectedQuotas.copyWith(last: -1);
                return;
              }
              selectedQuotas = selectedQuotas.copyWith(last: value.toInt());
            });
          },
        ),
        QuotaSelectionTile(
          title: context.tr('backup.quota_titles.daily'),
          subtitle: _generateSubtitle(
            context,
            selectedQuotas.daily,
            QuotaUnits.daily,
          ),
          value: selectedQuotas.daily,
          min: 0,
          max: 30,
          callback: (final double value) {
            setState(() {
              if (value == 31) {
                selectedQuotas = selectedQuotas.copyWith(daily: -1);
                return;
              }
              selectedQuotas = selectedQuotas.copyWith(daily: value.toInt());
            });
          },
        ),
        QuotaSelectionTile(
          title: context.tr('backup.quota_titles.weekly'),
          subtitle: _generateSubtitle(
            context,
            selectedQuotas.weekly,
            QuotaUnits.weekly,
          ),
          value: selectedQuotas.weekly,
          min: 0,
          max: 15,
          callback: (final double value) {
            setState(() {
              if (value == 16) {
                selectedQuotas = selectedQuotas.copyWith(weekly: -1);
                return;
              }
              selectedQuotas = selectedQuotas.copyWith(weekly: value.toInt());
            });
          },
        ),
        QuotaSelectionTile(
          title: context.tr('backup.quota_titles.monthly'),
          subtitle: _generateSubtitle(
            context,
            selectedQuotas.monthly,
            QuotaUnits.monthly,
          ),
          value: selectedQuotas.monthly,
          min: 0,
          max: 24,
          callback: (final double value) {
            setState(() {
              if (value == 25) {
                selectedQuotas = selectedQuotas.copyWith(monthly: -1);
                return;
              }
              selectedQuotas = selectedQuotas.copyWith(monthly: value.toInt());
            });
          },
        ),
        QuotaSelectionTile(
          title: context.tr('backup.quota_titles.yearly'),
          subtitle: _generateSubtitle(
            context,
            selectedQuotas.yearly,
            QuotaUnits.yearly,
          ),
          value: selectedQuotas.yearly,
          min: 0,
          max: 5,
          callback: (final double value) {
            setState(() {
              if (value == 6) {
                selectedQuotas = selectedQuotas.copyWith(yearly: -1);
                return;
              }
              selectedQuotas = selectedQuotas.copyWith(yearly: value.toInt());
            });
          },
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: selectedQuotas == initialAutobackupQuotas
              ? null
              : () {
                  context.read<BackupsBloc>().add(
                    SetAutobackupQuotas(selectedQuotas),
                  );
                  Navigator.of(context).pop();
                },
          child: Text(context.tr('backup.set_rotation_quotas')),
        ),
      ],
    );
  }
}
