import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/cubit/server_installation/domain_setup_cubit.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/atoms/cards/outlined_card.dart';
import 'package:selfprivacy/ui/layouts/responsive_layout_with_infobox.dart';

void _showDomainAccessDeniedDialog(
  BuildContext context,
  DomainAccessDenied state,
) {
  unawaited(
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        // Temporary porkbun hardcode, as the installer will be refactored in the future
        title: Text(
          dialogContext.tr('initializing.porkbun_domain_not_opted_in_title'),
        ),
        content: Text(
          dialogContext.tr('initializing.porkbun_domain_not_opted_in'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              unawaited(context.read<DomainSetupCubit>().load());
            },
            child: Text(dialogContext.tr('basis.got_it')),
          ),
        ],
      ),
    ),
  );
}

class DomainPicker extends StatefulWidget {
  const DomainPicker({super.key});

  @override
  State<DomainPicker> createState() => _DomainPickerState();
}

class _DomainPickerState extends State<DomainPicker> {
  String? selectedDomain;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<DomainSetupCubit, DomainSetupState>(
        listener: (context, state) {
          if (state is DomainAccessDenied) {
            _showDomainAccessDeniedDialog(context, state);
          }
        },
        builder: _buildContent,
      );

  Widget _buildContent(BuildContext context, DomainSetupState state) =>
      ResponsiveLayoutWithInfobox(
        topChild: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (state is MoreThenOne)
                  ? context.tr('initializing.multiple_domains_found')
                  : context.tr('initializing.use_this_domain'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Text(
              (state is MoreThenOne)
                  ? context.tr('initializing.multiple_domains_found_text')
                  : context.tr('initializing.use_this_domain_text'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        primaryColumn: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (state is Empty)
              Text(
                context.tr('initializing.no_connected_domains'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (state is Loading)
              Text(
                state.type == LoadingTypes.loadingDomain
                    ? context.tr('initializing.loading_domain_list')
                    : context.tr('basis.saving'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (state is MoreThenOne)
              RadioGroup<String>(
                groupValue: selectedDomain,
                onChanged: (String? value) {
                  setState(() {
                    selectedDomain = value;
                  });
                },
                child: Column(
                  children: [
                    ...state.domains.map(
                      (domain) => Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedCard(
                              borderColor: domain == selectedDomain
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                              borderWidth: domain == selectedDomain ? 3 : 1,
                              child: InkResponse(
                                highlightShape: BoxShape.rectangle,
                                onTap: () => setState(() {
                                  selectedDomain = domain;
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Radio<String>(value: domain),
                                      Expanded(
                                        child: Text(
                                          domain,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyLarge,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Button to select and save domain
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (state is MoreThenOne)
              BrandButton.filled(
                onPressed:
                    (selectedDomain != null &&
                        state.domains.contains(selectedDomain))
                    ? () => context.read<DomainSetupCubit>().saveDomain(
                        selectedDomain!,
                      )
                    : null,
                child: Text(context.tr('initializing.use_this_domain')),
              ),
            if (state is Loaded) ...[
              Row(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      state.domain,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ],
            if (state is Empty) ...[
              const SizedBox(height: 30),
              BrandButton.filled(
                onPressed: () => context.read<DomainSetupCubit>().load(),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.refresh, color: Colors.white),
                    const SizedBox(width: 10),
                    Text(
                      context.tr('domain.update_list'),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ],
            if (state is Loaded) ...[
              const SizedBox(height: 32),
              BrandButton.filled(
                onPressed: () =>
                    context.read<DomainSetupCubit>().saveDomain(state.domain),
                title: context.tr('initializing.save_domain'),
              ),
            ],
          ],
        ),
      );
}
