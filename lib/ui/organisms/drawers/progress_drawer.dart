import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

class const ProgressDrawer({
  required this.steps,
  required this.currentStep,
  required this.constraints,
  required this.trailing,
  required this.title,
  super.key,
}) extends StatelessWidget {
  /// A [Drawer] that displays a list of steps and the current step.
  /// Used in setup wizards. The [trailing] widget is displayed at the bottom.
  /// The [steps] are translated using [EasyLocalization].
  this;

  final List<String> steps;
  final int currentStep;
  final Widget trailing;
  final BoxConstraints constraints;
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    height: constraints.maxHeight,
    child: Drawer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Flexible(
                fit: .tight,
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      ...steps.map((step) {
                        final index = steps.indexOf(step);
                        return _StepIndicator(
                          title: step.tr(context: context),
                          isCurrent: index == currentStep,
                          isCompleted: index < currentStep,
                        );
                      }),
                    ],
                  ),
                ),
              ),
              // const Spacer(),
              Padding(padding: const EdgeInsets.only(top: 8), child: trailing),
            ],
          ),
        ),
      ),
    ),
  );
}

class const _StepIndicator({
  required this.title,
  required this.isCompleted,
  required this.isCurrent,
}) extends StatelessWidget {
  final String title;
  final bool isCompleted;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) => ListTile(
    selected: isCurrent,
    leading: isCurrent
        ? const _StepCurrentIcon()
        : isCompleted
        ? const _StepCompletedIcon()
        : const _StepPendingIcon(),
    title: Text(title),
    textColor: Theme.of(context).colorScheme.onSurfaceVariant,
    iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

class const _StepCompletedIcon() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Icon(Icons.check_circle);
}

class const _StepPendingIcon() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Icon(Icons.circle_outlined);
}

class const _StepCurrentIcon() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Icon(Icons.build_circle_outlined);
}
