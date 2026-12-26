import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/connection/server_connection.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/cubit/client_jobs/client_jobs_cubit.dart';
import 'package:selfprivacy/ui/layouts/root_scaffold_with_subroute_selector/root_scaffold_with_subroute_selector.dart';
import 'package:selfprivacy/ui/molecules/buttons/flash_fab.dart';
import 'package:selfprivacy/ui/router/root_destinations.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/breakpoints.dart';
import 'package:selfprivacy/utils/show_jobs_modal.dart';

@RoutePage()
class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  bool _hasShownNavigation = false;

  @override
  Widget build(final BuildContext context) => AutoRouter(
    builder: (final context, final child) {
      final shell = context.router;
      final hub = getIt<ServerConnectionHub>();
      return StreamBuilder<void>(
        stream: hub.changes,
        builder: (final context, _) => ListenableBuilder(
          listenable: Listenable.merge([shell.root, shell.navigationHistory]),
          builder: (final context, _) {
            final server = shell.innerRouterOf<StackRouter>(RootRoute.name);
            final isServerPage = shell.current.name == RootRoute.name;
            final activeRouter = isServerPage ? server ?? shell : shell;
            final showBottomBar =
                isServerPage &&
                rootDestinations.any(
                  (final destination) =>
                      destination.route.routeName == activeRouter.current.name,
                );
            final serverContext = server?.navigatorKey.currentContext;
            final connection = hub.active;
            final jobsAvailable =
                connection != null &&
                serverContext != null &&
                identical(
                  serverContext.read<ServerConnection?>(),
                  connection,
                ) &&
                (!isServerPage ||
                    context.watch<AppReadinessCubit>().state
                        is ServerConfigured);
            if (!_hasShownNavigation && shell.hasEntries) {
              final hasServerRoute = shell.stack.any(
                (final page) => page.name == RootRoute.name,
              );
              _hasShownNavigation =
                  (!isServerPage || (server?.hasEntries ?? false)) &&
                  (!hasServerRoute || connection == null || jobsAvailable);
              if (!_hasShownNavigation &&
                  (server?.hasEntries ?? false) &&
                  serverContext == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_hasShownNavigation) {
                    setState(() {});
                  }
                });
              }
            }
            return RootScaffoldWithSubrouteSelector(
              destinations: rootDestinations,
              activeRouter: activeRouter,
              showNavigation: _hasShownNavigation,
              showBottomBar: showBottomBar,
              showFab: jobsAvailable,
              jobsButton: jobsAvailable
                  ? BlocProvider.value(
                      key: ObjectKey(connection),
                      value: serverContext.read<JobsCubit>(),
                      child: BrandFab(
                        extended: Breakpoints.large.isActive(context),
                        elevation: Breakpoints.medium.isActive(context)
                            ? 0
                            : null,
                        onPressed: () {
                          if (serverContext.mounted &&
                              identical(hub.active, connection)) {
                            unawaited(
                              showModalJobsSheet(context: serverContext),
                            );
                          }
                        },
                      ),
                    )
                  : null,
              child: child,
            );
          },
        ),
      );
    },
  );
}
