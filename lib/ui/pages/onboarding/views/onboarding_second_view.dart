import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/pages/onboarding/views/onboarding_view.dart';

class OnboardingSecondView extends StatelessWidget {
  const OnboardingSecondView({required this.onProceed, super.key});

  final VoidCallback onProceed;

  @override
  Widget build(final BuildContext context) => OnboardingView(
    buttonTitle: 'basis.got_it',
    onProceed: onProceed,
    children: [
      Text(
        context.tr('onboarding.page2_title'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_text'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_server_provider_title'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_server_provider_text'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_dns_provider_title'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_dns_provider_text'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_backup_provider_title'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Gap(16),
      Text(
        context.tr('onboarding.page2_backup_provider_text'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ],
  );
}
