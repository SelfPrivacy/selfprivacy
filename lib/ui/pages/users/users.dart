import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/outdated_server_checker/outdated_server_checker_bloc.dart';
import 'package:selfprivacy/logic/bloc/users/users_bloc.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/atoms/buttons/outlined_button.dart';
import 'package:selfprivacy/ui/atoms/icons/brand_icons.dart';
import 'package:selfprivacy/ui/molecules/cards/server_outdated_card.dart';
import 'package:selfprivacy/ui/molecules/list_items/user_list_item.dart';
import 'package:selfprivacy/ui/molecules/placeholders/empty_page_placeholder.dart';
import 'package:selfprivacy/ui/organisms/headers/brand_header.dart';
import 'package:selfprivacy/ui/router/router.dart';
import 'package:selfprivacy/utils/breakpoints.dart';
import 'package:skeletonizer/skeletonizer.dart';

@RoutePage()
class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  @override
  Widget build(final BuildContext context) {
    final bool isReady =
        context.watch<AppReadinessCubit>().state is ServerConfigured;
    Widget child;

    if (!isReady) {
      child = EmptyPagePlaceholder(
        showReadyCard: true,
        title: context.tr('users.nobody_here'),
        description: context.tr('basis.please_connect'),
        iconData: BrandIcons.users,
      );
    } else {
      child = BlocBuilder<UsersBloc, UsersState>(
        builder: (final BuildContext context, final UsersState state) {
          final OutdatedServerCheckerState outdatedServerCheckerState = context
              .watch<OutdatedServerCheckerBloc>()
              .state;

          final users = state.orderedUsers;
          final isLoading =
              users.isEmpty &&
              (state is UsersRefreshing || state is UsersInitial);
          final fakeUsers = List.generate(7, (final int index) => User.fake());
          if (state is UsersError) {
            return const _UsersNotLoaded();
          }
          if (users.isEmpty && state is UsersLoaded) {
            return const _NoUsers();
          }
          return RefreshIndicator(
            onRefresh: () async {
              await context.read<UsersBloc>().refresh();
            },
            child: Column(
              children: [
                if (outdatedServerCheckerState
                    is OutdatedServerCheckerOutdated) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ServerOutdatedCard(
                      requiredVersion: outdatedServerCheckerState
                          .requiredVersion
                          .toString(),
                      currentVersion: outdatedServerCheckerState.currentVersion
                          .toString(),
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Skeletonizer(
                    enabled: isLoading,
                    enableSwitchAnimation: true,
                    child: FilledButton.tonal(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.person_add_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text(context.tr('users.new_user')),
                        ],
                      ),
                      onPressed: () async {
                        await context.pushRoute(NewUserRoute());
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: isLoading ? fakeUsers.length : users.length,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemBuilder:
                        (final BuildContext context, final int index) =>
                            Skeletonizer(
                              enabled: isLoading,
                              enableSwitchAnimation: true,
                              child: UserListItem(
                                user: isLoading
                                    ? fakeUsers[index]
                                    : users[index],
                                isPrimaryUser: isLoading
                                    ? index == 0
                                    : users[index].type == UserType.primary,
                              ),
                            ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: Breakpoints.small.isActive(context)
          ? BrandHeader(title: context.tr('basis.users'))
          : null,
      body: child,
    );
  }
}

class _UsersNotLoaded extends StatelessWidget {
  const _UsersNotLoaded();

  @override
  Widget build(final BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      await context.read<UsersBloc>().refresh();
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyPagePlaceholder(
              title: context.tr('users.could_not_fetch_users'),
              description: context.tr('users.could_not_fetch_description'),
              iconData: BrandIcons.users,
            ),
            const SizedBox(height: 16),
            BrandOutlinedButton(
              onPressed: () async {
                await context.read<UsersBloc>().refresh();
              },
              title: context.tr('users.refresh_users'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NoUsers extends StatelessWidget {
  const _NoUsers();

  @override
  Widget build(final BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          EmptyPagePlaceholder(
            title: context.tr('users.nobody_here'),
            iconData: BrandIcons.users,
          ),
          const SizedBox(height: 16),
          BrandButton.filled(
            onPressed: () async {
              await context.pushRoute(NewUserRoute());
            },
            title: context.tr('users.add_new_user'),
          ),
        ],
      ),
    ),
  );
}
