part of 'root_scaffold_with_subroute_selector.dart';

abstract class SubrouteSelector extends StatelessWidget {
  const SubrouteSelector({required this.subroutes, super.key});

  final List<RouteDestination> subroutes;

  int getActiveIndex(BuildContext context) {
    final router = context.router;
    final sectionRouter =
        router.innerRouterOf<StackRouter>(RootRoute.name) ?? router;
    int activeIndex = subroutes.indexWhere(
      (destination) => sectionRouter.isRouteActive(destination.route.routeName),
    );

    final prevActiveIndex = subroutes.indexWhere(
      (destination) => sectionRouter.stack.any(
        (route) => route.name == destination.route.routeName,
      ),
    );

    if (activeIndex == -1) {
      activeIndex = prevActiveIndex != -1 ? prevActiveIndex : 0;
    }

    return activeIndex;
  }

  ValueSetter<int> openSubpage(BuildContext context) => (index) async {
    final router = context.router;
    final route = subroutes[index].route;
    if (router.routeCollection.containsKey(route.routeName)) {
      await router.replaceAll([route]);
      return;
    }
    final server = router.innerRouterOf<StackRouter>(RootRoute.name);
    if (server == null) {
      await router.navigate(RootRoute(children: [route]));
      return;
    }
    router.popUntilRouteWithName(RootRoute.name);
    await server.replaceAll([route]);
  };
}
