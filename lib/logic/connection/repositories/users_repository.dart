import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/connection/cache/domain_reader.dart';
import 'package:selfprivacy/logic/connection/cache/domain_store.dart';
import 'package:selfprivacy/logic/connection/sync/server_command_coordinator.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';

class UsersRepository {
  UsersRepository({required this.commands, required this.reader}) {
    if (!commands.owns(store)) {
      throw ArgumentError('User store belongs to another connection.');
    }
  }

  final ServerCommandCoordinator commands;
  final DomainReader<List<User>> reader;
  DomainStore<List<User>> get store => reader.store;
  final Map<String, User> _known = {};
  int _knownReadRevision = 0;

  CachedValue<List<User>> get value => reader.value;
  Stream<CachedValue<List<User>>> get changes => reader.changes;
  List<User> get knownUsers {
    _clearReconciled();
    return List.unmodifiable(value.data ?? _known.values);
  }

  void _clearReconciled() {
    if (_knownReadRevision != store.readRevision) {
      _known.clear();
      _knownReadRevision = store.readRevision;
    }
  }

  Future<RefreshResult> refresh({bool force = false}) =>
      reader.refresh(force: force);

  Future<ServerMutationResult<User>> createUser(User user) => _upsert(
    (api) =>
        knownUsers.any(
          (current) => current.login == user.login && current.isFoundOnServer,
        )
        ? Future.value(_rejected<User>('users.user_already_exists'))
        : api.createUser(user.login, user.displayName, user.directmemberof),
  );

  ServerMutationResult<T> _rejected<T>(String message) => ServerMutationResult(
    outcome: ServerMutationOutcome.rejected,
    payload: const ServerMutationPayload.notExpected(),
    message: message,
  );
  Future<ServerMutationResult<User>> updateUser(User user) => _upsert(
    (api) => api.updateUser(user.login, user.displayName, user.directmemberof),
  );
  Future<ServerMutationResult<User>> addSshKey(User user, String key) =>
      _upsert((api) => api.addSshKey(user.login, key));
  Future<ServerMutationResult<User>> deleteSshKey(User user, String key) =>
      _upsert((api) => api.removeSshKey(user.login, key));

  Future<ServerMutationResult<User>> _upsert(
    Future<ServerMutationResult<User>> Function(ServerApi) send,
  ) => commands.mutate(
    domains: [store],
    send: send,
    applyConfirmed: (result) {
      final user = result.payload.value;
      if (user == null) {
        return [];
      }
      _clearReconciled();
      final applied = store.patch(
        (users) => List.unmodifiable([
          for (final current in users)
            if (current.login != user.login) current else user,
          if (!users.any((current) => current.login == user.login)) user,
        ]),
      );
      if (!applied) {
        _known[user.login] = user;
      }
      return applied ? [store] : [];
    },
  );

  Future<ServerMutationResult<void>> deleteUser(User user) => commands.mutate(
    domains: [store],
    send: (api) => user.type == UserType.root
        ? Future.value(_rejected<void>('users.user_delete_protected'))
        : api.deleteUser(user.login),
    applyConfirmed: (_) {
      _clearReconciled();
      _known.remove(user.login);
      return store.patch(
            (users) => List.unmodifiable(
              users.where((current) => current.login != user.login),
            ),
          )
          ? [store]
          : [];
    },
  );

  Future<ServerMutationResult<void>> deleteEmailPassword(
    User user,
    String uuid,
  ) => commands.mutate(
    domains: [store],
    send: (api) => api.deleteEmailPassword(user.login, uuid),
    applyConfirmed: (_) {
      _clearReconciled();
      var covered = false;
      User removeCredential(User current) {
        if (current.login != user.login ||
            current.emailPasswordMetadata == null) {
          return current;
        }
        covered = true;
        return current.copyWith(
          emailPasswordMetadata: current.emailPasswordMetadata!
              .where((metadata) => metadata.uuid != uuid)
              .toList(),
        );
      }

      final known = _known[user.login];
      if (known != null) {
        _known[user.login] = removeCredential(known);
      }
      covered = false;
      store.patch((users) => List.unmodifiable(users.map(removeCredential)));
      return covered ? [store] : [];
    },
  );

  Future<ServerMutationResult<String>> generatePasswordResetLink(User user) =>
      commands.mutate(
        domains: [store],
        send: (api) => user.type == UserType.root
            ? Future.value(_rejected<String>('users.user_modify_protected'))
            : api.generatePasswordResetLink(user.login),
        applyConfirmed: (_) => [store],
      );
}
