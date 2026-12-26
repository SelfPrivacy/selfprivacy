import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/buttons/flash_fab.dart';
import 'package:selfprivacy/ui/organisms/drawers/support_drawer.dart';
import 'package:selfprivacy/ui/router/root_destinations.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/breakpoints.dart';

part 'bottom_tab_bar.dart';
part 'navigation_drawer.dart';
part 'navigation_rail.dart';
part 'root_app_bar.dart';
part 'subroute_selector.dart';

class RootScaffoldWithSubrouteSelector extends StatelessWidget {
  const RootScaffoldWithSubrouteSelector({
    required this.child,
    required this.destinations,
    this.showNavigation = true,
    this.showBottomBar = true,
    this.showFab = true,
    this.jobsButton,
    this.activeRouter,
    super.key,
  });

  final Widget child;
  final bool showNavigation;
  final bool showBottomBar;
  final List<RouteDestination> destinations;
  final bool showFab;
  final Widget? jobsButton;
  final StackRouter? activeRouter;

  @override
  Widget build(final BuildContext context) => Scaffold(
    appBar: showNavigation && Breakpoints.mediumAndUp.isActive(context)
        ? _RootAppBar(
            title: getRouteTitle(
              (activeRouter ?? context.router).current.name,
            ).tr(context: context),
            router: activeRouter,
          )
        : null,
    endDrawer: const SupportDrawer(),
    endDrawerEnableOpenDragGesture: false,
    body: Offstage(
      offstage: !showNavigation,
      child: Row(
        children: [
          if (showNavigation && Breakpoints.medium.isActive(context))
            _NavigationRail(
              subroutes: destinations,
              showFab: showFab,
              jobsButton: jobsButton,
            )
          else if (showNavigation && Breakpoints.large.isActive(context))
            _NavigationDrawer(
              subroutes: destinations,
              showFab: showFab,
              jobsButton: jobsButton,
            ),
          Expanded(child: child),
        ],
      ),
    ),
    bottomNavigationBar: showNavigation
        ? _BottomTabBar(
            key: const ValueKey('bottomBar'),
            subroutes: destinations,
            hidden: !(Breakpoints.small.isActive(context) && showBottomBar),
          )
        : null,
    floatingActionButton:
        showNavigation &&
            showFab &&
            Breakpoints.small.isActive(context) &&
            showBottomBar
        ? jobsButton ?? const BrandFab()
        : null,
  );
}
