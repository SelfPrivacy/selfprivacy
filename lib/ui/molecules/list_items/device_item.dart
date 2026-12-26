import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/connection/lifecycle/token_rotation.dart';
import 'package:selfprivacy/logic/models/json/api_token.dart';

class DeviceItem extends StatelessWidget {
  const DeviceItem({
    required this.device,
    this.pending = false,
    this.enabled = true,
    this.onRevoke,
    this.onRotate,
    this.rotationStatus = RotationStatus.idle,
    this.onCancelRotation,
    super.key,
  });

  final ApiToken device;
  final bool pending;
  final bool enabled;
  final VoidCallback? onRevoke;
  final VoidCallback? onRotate;
  final RotationStatus rotationStatus;
  final VoidCallback? onCancelRotation;

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: enabled && !pending,
    trailing: rotationStatus == RotationStatus.waiting
        ? TextButton(
            onPressed: onCancelRotation,
            child: Text(context.tr('basis.cancel')),
          )
        : pending || rotationStatus == RotationStatus.rotating
        ? SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: rotationStatus == RotationStatus.rotating
                  ? context.tr('devices.rotation.running')
                  : context.tr(
                      'devices.main_screen.revoking',
                      args: [device.name],
                    ),
            ),
          )
        : null,
    title: Text(device.name),
    subtitle: Text(switch (rotationStatus) {
      RotationStatus.waiting => context.tr('devices.rotation.waiting'),
      RotationStatus.rotating => context.tr('devices.rotation.running'),
      RotationStatus.suppressed => context.tr('devices.rotation.suppressed'),
      RotationStatus.idle => context.tr(
        'devices.main_screen.access_granted_on',
        args: [DateFormat.yMMMMd().format(device.date)],
      ),
    }),
    onTap: !enabled || pending || rotationStatus != RotationStatus.idle
        ? null
        : device.isCaller
        ? () => _showTokenRefreshDialog(context, device)
        : onRevoke == null
        ? null
        : () => _showConfirmationDialog(context, device),
  );

  Future _showConfirmationDialog(BuildContext context, ApiToken device) =>
      showDialog(
        useRootNavigator: false,
        context: context,
        builder: (context) => AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.link_off_outlined),
              const SizedBox(height: 16),
              Text(
                context.tr('devices.revoke_device_alert.header'),
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.tr(
                  'devices.revoke_device_alert.description',
                  args: [device.name],
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              child: Text(context.tr('devices.revoke_device_alert.no')),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(
                context.tr('devices.revoke_device_alert.yes'),
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
              onPressed: () {
                onRevoke?.call();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      );

  Future _showTokenRefreshDialog(BuildContext context, ApiToken device) =>
      showDialog(
        useRootNavigator: false,
        context: context,
        builder: (context) => AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.update_outlined),
              const SizedBox(height: 16),
              Text(
                context.tr('devices.refresh_token_alert.header'),
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.tr(
                  'devices.refresh_token_alert.description',
                  args: [device.name],
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              child: Text(context.tr('devices.refresh_token_alert.no')),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(context.tr('devices.refresh_token_alert.yes')),
              onPressed: () {
                onRotate?.call();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      );
}
