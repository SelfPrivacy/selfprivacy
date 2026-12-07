import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/logic/bloc/server_settings/server_settings_bloc.dart';

import 'preview_router.dart';

class SettingsPageScope extends StatefulWidget {
  const SettingsPageScope({
    required this.state,
    required this.child,
    this.onEvent,
    this.onRefresh,
    super.key,
  });

  final ServerSettingsState state;
  final Widget child;
  final ValueChanged<ServerSettingsEvent>? onEvent;
  final VoidCallback? onRefresh;

  @override
  State<SettingsPageScope> createState() => _SettingsPageScopeState();
}

class _SettingsPageScopeState extends State<SettingsPageScope> {
  late final _SettingsBloc bloc = _SettingsBloc(() => widget);
  final router = PreviewRouter();

  @override
  void didUpdateWidget(final SettingsPageScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state != oldWidget.state) {
      bloc.states.add(widget.state);
    }
  }

  @override
  Widget build(final BuildContext context) {
    final child = BlocProvider<ServerSettingsBloc>.value(
      value: bloc,
      child: widget.child,
    );
    return StackRouterScope.of(context) == null ? router.wrap(child) : child;
  }

  @override
  void dispose() {
    unawaited(bloc.states.close());
    router.pagelessRoutesObserver.dispose();
    super.dispose();
  }
}

class _SettingsBloc extends Mock implements ServerSettingsBloc {
  _SettingsBloc(this.scope);
  final SettingsPageScope Function() scope;
  final states = StreamController<ServerSettingsState>.broadcast();

  @override
  ServerSettingsState get state => scope().state;
  @override
  Stream<ServerSettingsState> get stream => states.stream;
  @override
  void add(final ServerSettingsEvent event) => scope().onEvent?.call(event);
  @override
  Future<void> refresh() => Future.microtask(scope().onRefresh ?? () {});
}
