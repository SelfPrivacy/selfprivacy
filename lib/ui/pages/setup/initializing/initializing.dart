import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/cubit/server_installation/domain_setup_cubit.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/forms/ssh_key_form.dart';
import 'package:selfprivacy/logic/providers/providers_controller.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/atoms/buttons/outlined_button.dart';
import 'package:selfprivacy/ui/atoms/progress_indicators/progress_bar.dart';
import 'package:selfprivacy/ui/atoms/timer/brand_timer.dart';
import 'package:selfprivacy/ui/forms/ssh_key_form_view.dart';
import 'package:selfprivacy/ui/layouts/responsive_layout_with_infobox.dart';
import 'package:selfprivacy/ui/organisms/drawers/progress_drawer.dart';
import 'package:selfprivacy/ui/organisms/drawers/support_drawer.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/broken_domain_outlined_card.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/dns_provider_picker.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/domain_picker.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/server_provider_picker.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/server_type_picker.dart';
import 'package:selfprivacy/ui/pages/setup/initializing/stalled_certificate_card.dart';
import 'package:selfprivacy/ui/pages/setup/recovering/recovery_routing.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/breakpoints.dart';
import 'package:selfprivacy/utils/network_utils.dart';

@RoutePage()
class InitializingPage extends StatelessWidget {
  const InitializingPage({super.key});

  @override
  Widget build(final BuildContext context) {
    final cubit = context.watch<ServerInstallationCubit>();

    if (cubit.state is ServerInstallationRecovery) {
      return const RecoveryRoutingPage();
    } else {
      Widget? actualInitializingPage;
      if (cubit.state is! ServerInstallationFinished) {
        actualInitializingPage = [
          () => _stepServerProviderToken(cubit),
          () => _stepServerType(cubit),
          () => _stepDnsProviderToken(cubit),
          () => _stepDomain(cubit),
          () => _stepServer(cubit),
          () => _stepCheck(context, cubit),
          () => _stepCheck(context, cubit),
          () => _stepCheck(context, cubit),
          () => _stepCheck(context, cubit),
        ][cubit.state.progress.index]();
      }

      const steps = [
        'initializing.steps.hosting',
        'initializing.steps.server_type',
        'initializing.steps.dns_provider',
        'initializing.steps.domain',
        'initializing.steps.server',
        'initializing.steps.dns_setup',
        'initializing.steps.nixos_installation',
        'initializing.steps.server_reboot',
        'initializing.steps.final_checks',
      ];

      return BlocListener<ServerInstallationCubit, ServerInstallationState>(
        listener: (final context, final state) {
          if (cubit.state is ServerInstallationFinished) {
            context.router.popUntilRoot();
          }
        },
        child: Scaffold(
          endDrawer: const SupportDrawer(),
          endDrawerEnableOpenDragGesture: false,
          appBar: Breakpoints.large.isActive(context)
              ? null
              : AppBar(
                  actions: [
                    if (cubit.state is ServerInstallationFinished)
                      IconButton(
                        icon: const Icon(Icons.check),
                        onPressed: () {
                          context.router.popUntilRoot();
                        },
                      ),
                    const SizedBox.shrink(),
                  ],
                  title: Text(context.tr('more_page.configuration_wizard')),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(28),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: ProgressBar(
                        steps: 8,
                        activeIndex: cubit.state.progressBar,
                      ),
                    ),
                  ),
                ),
          body: LayoutBuilder(
            builder: (final context, final constraints) => Row(
              children: [
                if (Breakpoints.large.isActive(context))
                  ProgressDrawer(
                    steps: steps,
                    currentStep: cubit.state.progress.index,
                    title: context.tr('more_page.configuration_wizard'),
                    constraints: constraints,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (cubit.state is ServerInstallationEmpty ||
                            cubit.state is ServerInstallationNotFinished &&
                                cubit.state.progress ==
                                    ServerSetupProgress.nothingYet)
                          Container(
                            alignment: Alignment.center,
                            child: BrandButton.filled(
                              title: context.tr('basis.connect_to_existing'),
                              onPressed: () async {
                                await context.router.replace(
                                  const RecoveryRoutingRoute(),
                                );
                              },
                            ),
                          ),
                        // const SizedBox(height: 8),
                        BrandOutlinedButton(
                          child: Text(
                            cubit.state is ServerInstallationFinished
                                ? context.tr('basis.close')
                                : context.tr('basis.later'),
                          ),
                          onPressed: () {
                            context.router.popUntilRoot();
                          },
                        ),
                      ],
                    ),
                  ),
                SizedBox(
                  width:
                      constraints.maxWidth -
                      (Breakpoints.large.isActive(context) ? 300 : 0),
                  height: constraints.maxHeight,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Padding(
                          padding: Breakpoints.large.isActive(context)
                              ? const EdgeInsets.all(16)
                              : const EdgeInsets.fromLTRB(16, 0, 16, 0),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: actualInitializingPage,
                          ),
                        ),
                        if (!Breakpoints.large.isActive(context))
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                alignment: Alignment.center,
                                child: BrandButton.text(
                                  title:
                                      cubit.state is ServerInstallationFinished
                                      ? context.tr('basis.close')
                                      : context.tr('basis.later'),
                                  onPressed: () {
                                    context.router.popUntilRoot();
                                  },
                                ),
                              ),
                              if (cubit.state is ServerInstallationEmpty ||
                                  cubit.state is ServerInstallationNotFinished)
                                Container(
                                  alignment: Alignment.center,
                                  child: BrandButton.text(
                                    title: context.tr(
                                      'basis.connect_to_existing',
                                    ),
                                    onPressed: () async {
                                      await context.router.replace(
                                        const RecoveryRoutingRoute(),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Widget _stepServerProviderToken(
    final ServerInstallationCubit serverInstallationCubit,
  ) => ServerProviderPicker(serverInstallationCubit: serverInstallationCubit);

  Widget _stepServerType(
    final ServerInstallationCubit serverInstallationCubit,
  ) => ServerTypePicker(serverInstallationCubit: serverInstallationCubit);

  Widget _stepDnsProviderToken(
    final ServerInstallationCubit initializingCubit,
  ) => DnsProviderPicker(serverInstallationCubit: initializingCubit);

  Widget _stepDomain(final ServerInstallationCubit initializingCubit) =>
      BlocProvider(
        create: (final context) {
          final cubit = DomainSetupCubit(initializingCubit);
          unawaited(cubit.load());
          return cubit;
        },
        child: const DomainPicker(),
      );

  Widget _stepServer(final ServerInstallationCubit appConfigCubit) {
    final bool isLoading =
        (appConfigCubit.state as ServerInstallationNotFinished).isLoading;
    final bool hasSshKey =
        (appConfigCubit.state as ServerInstallationNotFinished).customSshKey !=
        null;
    return Builder(
      builder: (final context) => ResponsiveLayoutWithInfobox(
        topChild: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('initializing.final'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('initializing.create_server'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        primaryColumn: Column(
          children: [
            BrandButton.filled(
              onPressed: isLoading
                  ? null
                  : appConfigCubit.createServerAndSetDnsRecords,
              title: isLoading
                  ? context.tr('basis.loading')
                  : context.tr('initializing.create_server'),
            ),
            const SizedBox(height: 16),
            if (getIt<DeveloperSettingsModel>().allowCustomSshKeyDuringSetup)
              Column(
                children: [
                  Text(context.tr('developer_settings.title')),
                  BrandOutlinedButton(
                    title: hasSshKey
                        ? context.tr('developer_settings.root_ssh_key_added')
                        : context.tr('developer_settings.add_root_ssh_key'),
                    onPressed: () async {
                      await showModalBottomSheet<String?>(
                        context: context,
                        isScrollControlled: true,
                        useRootNavigator: true,
                        builder: (final BuildContext context) => Padding(
                          padding: MediaQuery.of(context).viewInsets,
                          child: AddSshKey(appConfigCubit),
                        ),
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepCheck(
    final BuildContext context,
    final ServerInstallationCubit appConfigCubit,
  ) {
    assert(
      appConfigCubit.state is ServerInstallationNotFinished,
      'wrong state',
    );
    final state = appConfigCubit.state as TimerState;
    late int doneCount;
    late String? text;
    if (state.isServerRebooted) {
      text = context.tr('initializing.server_rebooted');
      doneCount = 3;
    } else if (state.isCertificateVerified) {
      text = context.tr('initializing.certificate_issued');
      doneCount = 2;
    } else if (state.isWaitingForCertificate) {
      text = context.tr('initializing.waiting_for_certificate');
      doneCount = 1;
    } else if (state.isServerStarted) {
      text = context.tr('initializing.server_started');
      doneCount = 1;
    } else if (state.isServerCreated) {
      text = context.tr('initializing.server_created');
      doneCount = 0;
    }
    return Builder(
      builder: (final context) => SizedBox(
        width: double.infinity,
        child: ResponsiveLayoutWithInfobox(
          topChild: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'initializing.checks',
                  namedArgs: {'done': doneCount.toString(), 'total': '4'},
                ),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (text != null)
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
          primaryColumn: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 128),
              const SizedBox(height: 10),
              if (doneCount == 0 && state.dnsMatches != null)
                Column(
                  children: state.dnsMatches!.entries.map((final entry) {
                    final String domain = entry.key;
                    if (entry.value == DnsRecordStatus.nonexistent) {
                      return BrokenDomainOutlinedCard(
                        domain: domain,
                        dnsProvider: ProvidersController.currentDnsProvider!,
                      );
                    }
                    return Row(
                      children: [
                        if (entry.value == DnsRecordStatus.ok)
                          const Icon(Icons.check, color: Colors.green),
                        if (entry.value == DnsRecordStatus.waiting)
                          const Icon(Icons.schedule, color: Colors.amber),
                        const SizedBox(width: 10),
                        Text(domain),
                      ],
                    );
                  }).toList(),
                ),
              if (state.isCertificateStalled) const StalledCertificateCard(),
              const SizedBox(height: 10),
              if (!state.isLoading)
                Row(
                  children: [
                    Text(
                      context.tr('initializing.until_the_next_check'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    BrandTimer(
                      startDateTime: state.timerStart!,
                      duration: state.duration!,
                    ),
                  ],
                ),
              if (state.isLoading)
                Text(
                  context.tr('initializing.check'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddSshKey extends StatefulWidget {
  const AddSshKey(this.serverInstallationCubit, {super.key});

  final ServerInstallationCubit serverInstallationCubit;

  @override
  State<AddSshKey> createState() => _AddSshKeyState();
}

class _AddSshKeyState extends State<AddSshKey> {
  late final SshKeyForm form = SshKeyForm(
    onSubmit: (final key) async {
      await widget.serverInstallationCubit.setCustomSshKey(key);
      if (mounted) {
        Navigator.pop(context);
      }
    },
  );

  @override
  void dispose() {
    form.form.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 38),
    child: SshKeyFormView(sshKeyForm: form),
  );
}
