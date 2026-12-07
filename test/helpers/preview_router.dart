import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:mocktail/mocktail.dart';

class PreviewRouter extends Mock implements StackRouter {
  @override
  final pagelessRoutesObserver = PagelessRoutesObserver();

  Widget wrap(final Widget child) => RouterScope(
    controller: this,
    stateHash: 0,
    inheritableObserversBuilder: () => const [],
    child: StackRouterScope(controller: this, stateHash: 0, child: child),
  );

  @override
  bool canPop({
    final bool ignoreChildRoutes = false,
    final bool ignoreParentRoutes = false,
    final bool ignorePagelessRoutes = false,
  }) => true;
  @override
  Future<bool> maybePop<T extends Object?>([final T? result]) async => false;
  @override
  Future<bool> maybePopTop<T extends Object?>([final T? result]) =>
      maybePop(result);
}
