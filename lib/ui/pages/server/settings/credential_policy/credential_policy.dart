import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/credential_policy.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/ui/atoms/not_applied_label.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/radio_selection_card.dart';
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:selfprivacy/ui/molecules/info_box/info_box.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

@RoutePage()
class CredentialPolicyPage extends StatefulWidget {
  const CredentialPolicyPage({super.key});

  @override
  State<CredentialPolicyPage> createState() => _CredentialPolicyPageState();
}

class _CredentialPolicyPageState extends State<CredentialPolicyPage> {
  CredentialPolicy? _selected;
  CredentialPolicy? _previousPending;

  @override
  void initState() {
    super.initState();
    unawaited(context.read<ServerSettingsBloc>().refresh());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pending = context
        .watch<ServerSettingsBloc>()
        .state
        .pending<ChangeCredentialPolicyJob>()
        ?.policy;
    if (_previousPending != pending && _selected == _previousPending) {
      _selected = null;
    }
    _previousPending = pending;
  }

  @override
  Widget build(final BuildContext context) {
    final bloc = context.watch<ServerSettingsBloc>();
    final state = bloc.state;
    final snapshot = state.policy;
    final current = snapshot.data;
    final pending = state.pending<ChangeCredentialPolicyJob>()?.policy;
    final selected = _selected ?? pending ?? current;
    final selection =
        selected == CredentialPolicy.attestedPasskey && current != selected
        ? current
        : selected;
    final canQueue =
        state.canEditPolicy &&
        selection != null &&
        selection != CredentialPolicy.unknown &&
        selection != (pending ?? current);
    final scrollBehavior = ScrollConfiguration.of(context);
    return RefreshIndicator(
      onRefresh: bloc.refresh,
      child: ScrollConfiguration(
        behavior: scrollBehavior.copyWith(
          physics: AlwaysScrollableScrollPhysics(
            parent: scrollBehavior.getScrollPhysics(context),
          ),
        ),
        child: BrandHeroScreen(
          heroIcon: Icons.security_outlined,
          heroTitle: context.tr('server.credential_policy.title'),
          heroSubtitle: context.tr('server.credential_policy.hint'),
          children: [
            if (snapshot.support == DomainSupport.unsupported)
              StatusCard(
                icon: Icons.info_outline,
                message: context.tr('basis.feature_unsupported'),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state is ServerSettingsApplying)
                    StatusCard(
                      icon: Icons.pending_actions_outlined,
                      message: context.tr('data_status.applying'),
                      onTap: () =>
                          unawaited(showModalJobsSheet(context: context)),
                      isNavigation: true,
                    ),
                  if (current != null &&
                      (snapshot.freshness == Freshness.stale ||
                          snapshot.lastError != null))
                    StatusCard.stale(
                      context: context,
                      onRefresh: () => unawaited(bloc.refresh()),
                      refreshing: snapshot.isRefreshing,
                    ),
                  if (current == null && snapshot.lastError != null)
                    StatusCard.loadError(
                      context: context,
                      title: context.tr('server.credential_policy.error'),
                      onRetry: () => unawaited(bloc.refresh()),
                      retrying: snapshot.isRefreshing,
                    ),
                  if (current == CredentialPolicy.unknown)
                    StatusCard(
                      icon: Icons.info_outline,
                      title: context.tr('server.credential_policy.unknown'),
                      message: context.tr(
                        'server.credential_policy.unknown_hint',
                      ),
                    ),
                  if (pending != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: NotAppliedLabel(),
                    ),
                  if (current != null || snapshot.lastError == null)
                    Skeletonizer(
                      enabled: current == null,
                      child: Column(
                        children: [
                          for (final policy in CredentialPolicy.values.where(
                            (final value) =>
                                value != CredentialPolicy.unknown &&
                                (value != CredentialPolicy.attestedPasskey ||
                                    current ==
                                        CredentialPolicy.attestedPasskey),
                          ))
                            RadioSelectionCard(
                              title: policy.translationKey.tr(context: context),
                              subtitle: context.tr(
                                '${policy.translationKey}_hint',
                              ),
                              isSelected: selection == policy,
                              onTap: state.canEditPolicy && current != null
                                  ? () => setState(() => _selected = policy)
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: canQueue
                        ? () {
                            bloc.add(CredentialPolicySelected(selection));
                            unawaited(context.router.maybePop());
                          }
                        : null,
                    child: Text(
                      context.tr(
                        pending == null
                            ? 'service_page.create_job'
                            : 'service_page.update_job',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  InfoBox(
                    text: context.tr('server.credential_policy.warning'),
                    isWarning: true,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
