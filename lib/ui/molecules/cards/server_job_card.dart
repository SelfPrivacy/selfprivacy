import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/ui/atoms/icons/job_icon.dart';
import 'package:selfprivacy/ui/atoms/progress_indicators/brand_linear_indicator.dart';

class ServerJobCard extends StatelessWidget {
  const ServerJobCard({required this.serverJob, this.onRemove, super.key});

  final ServerJob serverJob;
  final VoidCallback? onRemove;

  @override
  Widget build(final BuildContext context) {
    Color color;
    IconData icon;

    color = getJobColor(serverJob.status, context);
    icon = getJobIcon(serverJob.status);

    final String? statusString =
        serverJob.error ?? serverJob.result ?? serverJob.statusText;
    final progress = serverJob.progress ?? 0;
    final indeterminate =
        (serverJob.typeId == 'system.nixos.rebuild' ||
            serverJob.typeId == 'system.nixos.upgrade') &&
        serverJob.status == JobStatusEnum.running &&
        progress == 0;
    final trackColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    return GestureDetector(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 16),
                    child: Icon(icon, color: color),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          serverJob.name,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        Text(
                          serverJob.description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: context.tr('basis.remove'),
                      onPressed: onRemove,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (indeterminate)
                LinearProgressIndicator(
                  color: color,
                  backgroundColor: trackColor,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                )
              else
                BrandLinearIndicator(
                  value: progress / 100.0,
                  color: color,
                  backgroundColor: trackColor,
                  height: 8,
                ),
              const SizedBox(height: 8),
              if (statusString != null)
                Text(
                  statusString,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
