import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/forms/telemetry_form.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/telemetry_settings.dart';
import 'package:selfprivacy/ui/atoms/cards/filled_card.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_title.dart';
import 'package:selfprivacy/ui/atoms/not_applied_label.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/molecules/cards/status_card.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

@RoutePage()
class TelemetryPage extends StatefulWidget {
  const TelemetryPage({super.key});
  @override
  State<TelemetryPage> createState() => _TelemetryPageState();
}

class _TelemetryPageState extends State<TelemetryPage> {
  TelemetryForm? _form;
  TelemetrySettings? _loaded;
  TelemetryUpdate? _pending;

  void _synchronize(final ServerSettingsState state) {
    final data = state.telemetry.data;
    final pending = state.pending<ChangeTelemetrySettingsJob>()?.settings;
    if (data != null &&
        (_form == null ||
            (_form!.form.pristine &&
                (data != _loaded || pending != _pending)))) {
      _form?.dispose();
      _loaded = data;
      _pending = pending;
      _form = TelemetryForm(data, pending: pending);
    }
    _form?.setEditable(editable: state.canEditTelemetry);
  }

  @override
  void initState() {
    super.initState();
    final bloc = context.read<ServerSettingsBloc>();
    _synchronize(bloc.state);
    unawaited(bloc.refresh());
  }

  @override
  void dispose() {
    _form?.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final bloc = context.read<ServerSettingsBloc>();
    final scrollBehavior = ScrollConfiguration.of(context);
    return BlocConsumer<ServerSettingsBloc, ServerSettingsState>(
      listener: (_, final state) => _synchronize(state),
      builder: (final context, final state) {
        final snapshot = state.telemetry;
        return RefreshIndicator(
          onRefresh: bloc.refresh,
          child: ScrollConfiguration(
            behavior: scrollBehavior.copyWith(
              physics: AlwaysScrollableScrollPhysics(
                parent: scrollBehavior.getScrollPhysics(context),
              ),
            ),
            child: BrandHeroScreen(
              heroIcon: Icons.monitor_heart_outlined,
              heroTitle: context.tr('server.telemetry.title'),
              heroSubtitle: context.tr('server.telemetry.hint'),
              children: [
                if (snapshot.support == DomainSupport.unsupported)
                  StatusCard(
                    icon: Icons.info_outline,
                    message: context.tr('basis.feature_unsupported'),
                  )
                else ...[
                  if (state is ServerSettingsApplying)
                    StatusCard(
                      icon: Icons.pending_actions_outlined,
                      message: context.tr('data_status.applying'),
                      onTap: () =>
                          unawaited(showModalJobsSheet(context: context)),
                      isNavigation: true,
                    ),
                  if (snapshot.data != null &&
                      (snapshot.freshness == Freshness.stale ||
                          snapshot.lastError != null))
                    StatusCard.stale(
                      context: context,
                      onRefresh: () => unawaited(bloc.refresh()),
                      refreshing: snapshot.isRefreshing,
                    ),
                  if (snapshot.data == null && snapshot.lastError != null)
                    StatusCard.loadError(
                      context: context,
                      title: context.tr('server.telemetry.error'),
                      onRetry: () => unawaited(bloc.refresh()),
                      retrying: snapshot.isRefreshing,
                    ),
                  if (state.pending<ChangeTelemetrySettingsJob>() != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: NotAppliedLabel(),
                    ),
                  if (_form case final form?)
                    legacy.reactiveForm(
                      key: ObjectKey(form),
                      formGroup: form.form,
                      child: ReactiveFormConsumer(
                        builder: (final context, final group, final child) =>
                            _fields(context, form, state),
                      ),
                    )
                  else if (snapshot.lastError == null)
                    Skeletonizer(
                      child: Column(
                        children: [
                          for (final key in [
                            'enable',
                            'endpoint',
                            'logs',
                            'metrics',
                          ])
                            ListTile(
                              title: Text(
                                context.tr('server.telemetry.fields.$key'),
                              ),
                              subtitle: Text(context.tr('basis.loading')),
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _error(
    final BuildContext context,
    final TelemetryForm form,
    final String error,
    final String key,
  ) => form.form.hasError(error)
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            key.tr(context: context),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        )
      : const SizedBox.shrink();

  Widget _fields(
    final BuildContext context,
    final TelemetryForm form,
    final ServerSettingsState state,
  ) {
    final dependent =
        state.canEditTelemetry && form.form.control('enable').value == true;
    final theme = Theme.of(context);
    final warningColor = theme.colorScheme.onTertiaryContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReactiveSwitchListTile.adaptive(
          key: const ValueKey('telemetry_enable'),
          formControlName: 'enable',
          title: Text(context.tr('server.telemetry.fields.enable')),
        ),
        FilledCard(
          key: const ValueKey('telemetry_privacy_warning'),
          tertiary: true,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber_outlined, color: warningColor),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        context.tr('server.telemetry.warning.title'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: warningColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('server.telemetry.warning.description'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: warningColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        SectionTitle(title: context.tr('server.telemetry.sections.data')),
        ListTile(
          key: const ValueKey('telemetry_api_traces'),
          leading: const Icon(Icons.account_tree_outlined),
          title: Text(context.tr('server.telemetry.fields.api_traces')),
          subtitle: Text(
            context.tr('server.telemetry.fields.api_traces_description'),
          ),
          enabled: dependent,
          trailing: Switch.adaptive(
            value: form.form.control('enable').value == true,
            onChanged: null,
          ),
        ),
        ReactiveSwitchListTile.adaptive(
          formControlName: 'logs',
          secondary: const Icon(Icons.article_outlined),
          title: Text(context.tr('server.telemetry.fields.logs')),
          subtitle: Text(
            context.tr('server.telemetry.fields.logs_description'),
          ),
        ),
        ReactiveSwitchListTile.adaptive(
          formControlName: 'metrics',
          secondary: const Icon(Icons.analytics_outlined),
          title: Text(context.tr('server.telemetry.fields.metrics')),
          subtitle: Text(
            context.tr('server.telemetry.fields.metrics_description'),
          ),
        ),
        ListTile(
          key: const ValueKey('telemetry_memory_tracing'),
          leading: const Icon(Icons.memory_outlined),
          title: Text(context.tr('server.telemetry.fields.memory_tracing')),
          enabled: dependent,
          trailing: Switch.adaptive(
            value: state.telemetry.data?.memoryTracingEnabled ?? false,
            onChanged: null,
          ),
          subtitle: Text(
            context.tr('server.telemetry.fields.memory_tracing_description'),
          ),
        ),
        SectionTitle(title: context.tr('server.telemetry.sections.connection')),
        const SizedBox(height: 16),
        ReactiveTextField<String>(
          formControlName: 'endpoint',
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.url,
          decoration: legacy.InputDecoration(
            border: const legacy.OutlineInputBorder(),
            labelText: context.tr('server.telemetry.fields.endpoint'),
            helperText: context.tr('server.telemetry.fields.endpoint_hint'),
            helperMaxLines: 3,
          ),
        ),
        _error(
          context,
          form,
          TelemetryForm.invalidEndpoint,
          'server.telemetry.validation.invalid_endpoint',
        ),
        const SizedBox(height: 16),
        for (var index = 0; index < form.headers.length; index++)
          _header(context, form, index, dependent),
        _error(
          context,
          form,
          TelemetryForm.invalidHeaderName,
          'server.telemetry.validation.invalid_header_name',
        ),
        _error(
          context,
          form,
          TelemetryForm.invalidHeaderValue,
          'server.telemetry.validation.invalid_header_value',
        ),
        OutlinedButton.icon(
          onPressed: dependent ? () => setState(form.addHeader) : null,
          icon: const Icon(Icons.add),
          label: Text(context.tr('server.telemetry.headers.add')),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed:
              state.canEditTelemetry && form.form.valid && form.hasChanges
              ? () {
                  final bloc = context.read<ServerSettingsBloc>();
                  if (!bloc.state.canEditTelemetry) {
                    return;
                  }
                  bloc.add(TelemetrySettingsSelected(form.value));
                  unawaited(context.router.maybePop());
                }
              : null,
          child: Text(
            (state.pending<ChangeTelemetrySettingsJob>() != null
                    ? 'service_page.update_job'
                    : 'service_page.create_job')
                .tr(context: context),
          ),
        ),
      ],
    );
  }

  Widget _header(
    final BuildContext context,
    final TelemetryForm form,
    final int index,
    final bool enabled,
  ) {
    final header = form.headers[index];
    final existing = header.control('existing').value == true;
    final removed = header.control('removed').value == true;
    return legacy.reactiveForm(
      key: ObjectKey(header),
      formGroup: header,
      child: FilledCard(
        mergeSemantics: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: existing
                        ? Text(
                            header.control('name').value as String,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: enabled && !removed
                                      ? null
                                      : Theme.of(context).disabledColor,
                                  decoration: removed
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          )
                        : ReactiveTextField<String>(
                            formControlName: 'name',
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: legacy.InputDecoration(
                              border: const legacy.OutlineInputBorder(),
                              labelText: context.tr(
                                'server.telemetry.headers.name',
                              ),
                            ),
                          ),
                  ),
                  IconButton(
                    onPressed: enabled
                        ? () => setState(
                            () => removed
                                ? form.restoreHeader(index)
                                : form.removeHeader(index),
                          )
                        : null,
                    tooltip:
                        (removed
                                ? 'server.telemetry.headers.undo_remove'
                                : 'server.telemetry.headers.remove')
                            .tr(context: context),
                    icon: Icon(
                      removed
                          ? Icons.undo
                          : existing
                          ? Icons.delete_outline
                          : Icons.close,
                    ),
                  ),
                ],
              ),
              if (removed)
                Text(context.tr('server.telemetry.headers.pending_removal'))
              else ...[
                const SizedBox(height: 16),
                ReactiveTextField<String>(
                  formControlName: 'value',
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: legacy.InputDecoration(
                    border: const legacy.OutlineInputBorder(),
                    labelText: context.tr('server.telemetry.headers.value'),
                    floatingLabelBehavior: legacy.FloatingLabelBehavior.always,
                    hintText: existing
                        ? context.tr('server.telemetry.headers.keep')
                        : null,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
