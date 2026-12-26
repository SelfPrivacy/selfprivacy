import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/update_channels.dart';
import 'package:selfprivacy/ui/atoms/not_applied_label.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/radio_selection_card.dart';
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:selfprivacy/ui/molecules/info_box/info_box.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

@RoutePage()
class SelectUpdateChannelPage extends StatefulWidget {
  const SelectUpdateChannelPage({super.key});

  @override
  State<SelectUpdateChannelPage> createState() =>
      _SelectUpdateChannelPageState();
}

class _SelectUpdateChannelPageState extends State<SelectUpdateChannelPage> {
  String? _selectedId;
  String? _previousPendingId;
  bool _edited = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    unawaited(context.read<ServerSettingsBloc>().refresh());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<ServerSettingsBloc>().state;
    final data = state.channels.data;
    final pendingId = state.pending<ChangeUpdateChannelJob>()?.channelId;
    if (_previousPendingId != null &&
        _previousPendingId != pendingId &&
        _selectedId == _previousPendingId &&
        data != null &&
        (data.currentChannel.id == _selectedId ||
            data.channels.any((final channel) => channel.id == _selectedId))) {
      _edited = false;
    }
    _previousPendingId = pendingId;
    if (data != null && !_edited) {
      _selectedId = pendingId ?? data.currentChannel.id;
      _edited = pendingId != null;
    }
  }

  UpdateChannel? _selection(final ServerSettingsState state) {
    final snapshot = state.channels;
    if (!state.canEditChannels) {
      return null;
    }
    final data = snapshot.data;
    if (data == null ||
        _selectedId ==
            (state.pending<ChangeUpdateChannelJob>()?.channelId ??
                data.currentChannel.id)) {
      return null;
    }
    if (_selectedId == data.currentChannel.id) {
      return data.currentChannel;
    }
    return data.channels
        .where((final channel) => channel.id == _selectedId)
        .firstOrNull;
  }

  Future<void> _add() async {
    final state = context.read<ServerSettingsBloc>().state;
    final selected = _selection(state);
    if (selected == null || _confirming) {
      return;
    }
    if (state.channels.data?.currentChannel.id == 'custom' &&
        selected.id != 'custom') {
      setState(() => _confirming = true);
      final confirmed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (final dialogContext) => AlertDialog(
          constraints: const BoxConstraints(maxWidth: 560),
          title: Text(
            dialogContext.tr(
              'server.update_channel.confirm_switch',
              namedArgs: {'channel': selected.name},
            ),
          ),
          content: Text(
            dialogContext.tr('server.update_channel.custom_warning'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.tr('basis.cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.tr('service_page.create_job')),
            ),
          ],
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() => _confirming = false);
      if (confirmed != true) {
        return;
      }
    }
    final bloc = context.read<ServerSettingsBloc>();
    final currentSelection = _selection(bloc.state);
    if (currentSelection?.id == selected.id) {
      bloc.add(UpdateChannelSelected(currentSelection!));
      unawaited(context.router.maybePop());
    }
  }

  @override
  Widget build(final BuildContext context) {
    final bloc = context.watch<ServerSettingsBloc>();
    final state = bloc.state;
    final snapshot = state.channels;
    final data = snapshot.data;
    final pendingId = state.pending<ChangeUpdateChannelJob>()?.channelId;
    final error = snapshot.lastError != null;
    final noAlternatives =
        data != null &&
        !data.channels.any(
          (final channel) => channel.id != data.currentChannel.id,
        );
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
          heroIcon: Icons.system_update_alt,
          heroTitle: context.tr('server.update_channel.title'),
          heroSubtitle: context.tr('server.update_channel.hint'),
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
                  if (data == null && !error)
                    Skeletonizer(
                      child: Column(
                        children: List.generate(
                          2,
                          (final index) => const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: RadioSelectionCard(
                              isSelected: false,
                              title: 'Update channel',
                              subtitle: 'System updates for your server',
                              onTap: null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (error && data == null)
                    StatusCard.loadError(
                      context: context,
                      title: context.tr('server.update_channel.error'),
                      onRetry: () => unawaited(bloc.refresh()),
                      retrying: snapshot.isRefreshing,
                    ),
                  if (data != null &&
                      (snapshot.freshness == Freshness.stale || error))
                    StatusCard.stale(
                      context: context,
                      onRefresh: () => unawaited(bloc.refresh()),
                      refreshing: snapshot.isRefreshing,
                    ),
                  if (pendingId != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: NotAppliedLabel(),
                    ),
                  if (data != null &&
                      _selectedId != data.currentChannel.id &&
                      !data.channels.any(
                        (final channel) => channel.id == _selectedId,
                      ))
                    StatusCard(
                      icon: Icons.warning_amber_outlined,
                      message: context.tr('server.update_channel.unavailable'),
                    ),
                  for (final channel in [
                    if (data != null &&
                        !data.channels.any(
                          (final channel) =>
                              channel.id == data.currentChannel.id,
                        ))
                      data.currentChannel,
                    ...?data?.channels,
                  ]) ...[
                    RadioSelectionCard(
                      isSelected: _selectedId == channel.id,
                      title: channel.id == 'custom'
                          ? context.tr('server.update_channel.custom')
                          : channel.name,
                      subtitle: channel.id == 'custom'
                          ? channel.updateUrl
                          : channel.description,
                      onTap: !state.canEditChannels
                          ? null
                          : () => setState(() {
                              _selectedId = channel.id;
                              _edited = true;
                            }),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (noAlternatives)
                    InfoBox(text: context.tr('server.update_channel.empty'))
                  else
                    FilledButton(
                      onPressed: _selection(state) == null || _confirming
                          ? null
                          : _add,
                      child: Text(
                        (pendingId == null
                                ? 'service_page.create_job'
                                : 'service_page.update_job')
                            .tr(context: context),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
