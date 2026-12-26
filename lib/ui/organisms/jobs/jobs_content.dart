import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/brand_theme.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/client_jobs_cubit.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/operations_cubit.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/helpers/modals.dart';
import 'package:selfprivacy/ui/molecules/cards/server_job_card.dart';
import 'package:selfprivacy/ui/organisms/jobs/operation_card.dart';

class JobsContent extends StatefulWidget {
  const JobsContent({required this.controller, super.key});
  final ScrollController controller;

  @override
  State<JobsContent> createState() => _JobsContentState();
}

class _JobsContentState extends State<JobsContent> {
  final _focusedCard = GlobalKey();
  int? _focusId;
  DialogRoute<void>? _rebootConfirmation;

  @override
  void dispose() {
    final confirmation = _rebootConfirmation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (confirmation?.isActive ?? false) {
        confirmation!.navigator?.removeRoute(confirmation);
      }
    });
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final jobs = context.watch<ServerJobsBloc>().state;
    final draft = context.watch<JobsCubit>().state.draft;
    final history = context.watch<OperationsCubit>().state;
    if (_focusId != history.focusId) {
      _focusId = history.focusId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _focusedCard.currentContext;
        if (mounted && target != null) {
          unawaited(Scrollable.ensureVisible(target));
        }
      });
    }
    final operations = history.operations.reversed.toList();
    final grouped = {for (final operation in operations) ...operation.jobIds};
    final standalone = jobs.serverJobList.where(
      (final job) => !grouped.contains(job.uid),
    );
    final busy = history.hasPendingConfiguration;
    Widget inset(final Widget child) =>
        Padding(padding: paddingH16V0, child: child);
    return ListView(
      controller: widget.controller,
      padding: EdgeInsets.zero,
      children: [
        const Gap(16),
        inset(
          Center(
            child: Text(
              context.tr('jobs.title'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ),
        if (draft.isNotEmpty) ...[
          const Gap(16),
          Padding(
            padding: paddingH16V0.add(const EdgeInsets.all(8)),
            child: Text(
              context.tr('operations.drafts'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final job in draft)
            inset(
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: Text(job.title),
                  trailing: IconButton(
                    tooltip: context.tr('basis.remove'),
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        context.read<JobsCubit>().removeJob(job.id),
                  ),
                ),
              ),
            ),
          const Gap(16),
          inset(
            BrandButton.filled(
              title: context.tr('jobs.start'),
              onPressed: busy || jobs.hasJobsBlockingRebuild
                  ? null
                  : () => context.read<JobsCubit>().applyAll(),
            ),
          ),
        ],
        if (operations.isNotEmpty) ...[
          const Gap(16),
          Padding(
            padding: paddingH16V0.add(const EdgeInsets.all(8)),
            child: Text(
              context.tr('operations.title'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final operation in operations)
            _DismissibleHistoryCard(
              key: ValueKey(operation.id),
              enabled:
                  !operation.status.isPending &&
                  !history.removing.contains(operation.id),
              remove: () =>
                  context.read<OperationsCubit>().remove(operation.id),
              child: KeyedSubtree(
                key: history.focusId == operation.id ? _focusedCard : null,
                child: OperationCard(
                  key: ValueKey(
                    '${operation.id}/${history.focusId == operation.id}',
                  ),
                  operation: operation,
                  expanded: history.focusId == operation.id,
                  removing: history.removing.contains(operation.id),
                  jobs: jobs.serverJobList
                      .where((final job) => operation.jobIds.contains(job.uid))
                      .toList(),
                  onCancel: () =>
                      context.read<OperationsCubit>().cancel(operation.id),
                  onRemove: () =>
                      context.read<OperationsCubit>().remove(operation.id),
                ),
              ),
            ),
        ],
        if (standalone.isNotEmpty) ...[
          const Gap(16),
          Padding(
            padding: paddingH16V0.add(const EdgeInsets.all(8)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    context.tr('jobs.server_jobs'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('operations.remove_finished_jobs'),
                  icon: const Icon(Icons.clear_all),
                  onPressed: standalone.any(_finished)
                      ? () {
                          for (final job in standalone.where(_finished)) {
                            unawaited(
                              context.read<ServerJobsBloc>().remove(job.uid),
                            );
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
          for (final job in standalone)
            _DismissibleHistoryCard(
              key: ValueKey(job.uid),
              enabled: _finished(job),
              remove: () => context.read<ServerJobsBloc>().remove(job.uid),
              child: ServerJobCard(
                serverJob: job,
                onRemove: _finished(job)
                    ? () => context.read<ServerJobsBloc>().remove(job.uid)
                    : null,
              ),
            ),
        ],
        if (draft.isEmpty && operations.isEmpty && standalone.isEmpty) ...[
          const Gap(64),
          inset(Center(child: Text(context.tr('jobs.empty')))),
          const Gap(64),
        ],
        if (draft.isEmpty &&
            !busy &&
            context.watch<AppReadinessCubit>().state is ServerConfigured) ...[
          const Gap(16),
          inset(
            BrandButton.filled(
              onPressed: () => context.read<JobsCubit>().upgradeServer(),
              title: context.tr('jobs.upgrade_server'),
            ),
          ),
          const Gap(8),
          inset(
            BrandButton.text(
              title: context.tr('jobs.reboot_server'),
              onPressed: () => _rebootConfirmation = showPopUpAlert(
                context: context,
                alertTitle: 'jobs.reboot_server'.tr(),
                description: 'modals.are_you_sure'.tr(),
                actionButtonTitle: 'modals.reboot'.tr(),
                actionButtonOnPressed: () =>
                    context.read<JobsCubit>().rebootServer(),
              ),
            ),
          ),
        ],
        const Gap(24),
      ],
    );
  }
}

class _DismissibleHistoryCard extends StatefulWidget {
  const _DismissibleHistoryCard({
    required this.enabled,
    required this.remove,
    required this.child,
    required super.key,
  });

  final bool enabled;
  final Future<bool> Function() remove;
  final Widget child;

  @override
  State<_DismissibleHistoryCard> createState() =>
      _DismissibleHistoryCardState();
}

class _DismissibleHistoryCardState extends State<_DismissibleHistoryCard>
    with AutomaticKeepAliveClientMixin {
  bool _dismissed = false;
  DismissUpdateDetails? _swipe;

  @override
  bool get wantKeepAlive => _dismissed;

  Future<void> _dismiss() async {
    setState(() {
      _dismissed = true;
      _swipe = null;
    });
    updateKeepAlive();
    final removed = await widget.remove();
    if (mounted && !removed) {
      setState(() => _dismissed = false);
      updateKeepAlive();
    }
  }

  @override
  Widget build(final BuildContext context) {
    super.build(context);
    if (_dismissed) {
      return const SizedBox.shrink();
    }
    final swipe = _swipe;
    final reveal = Curves.easeOut.transform(swipe?.progress ?? 0);

    return Stack(
      children: [
        if (swipe != null && reveal > 0)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(
                context,
              ).colorScheme.errorContainer.withValues(alpha: reveal),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: swipe.direction == DismissDirection.startToEnd
                      ? AlignmentDirectional.centerStart
                      : AlignmentDirectional.centerEnd,
                  child: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
          ),
        Dismissible(
          key: widget.key!,
          direction: widget.enabled
              ? DismissDirection.horizontal
              : DismissDirection.none,
          onUpdate: (final details) => setState(() => _swipe = details),
          onDismissed: (_) => unawaited(_dismiss()),
          child: Padding(padding: paddingH16V0, child: widget.child),
        ),
      ],
    );
  }
}

bool _finished(final ServerJob job) =>
    job.status == JobStatusEnum.finished || job.status == JobStatusEnum.error;
