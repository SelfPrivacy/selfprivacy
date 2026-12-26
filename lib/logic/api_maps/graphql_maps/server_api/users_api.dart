part of 'server_api.dart';

mixin UsersApi on GraphQLApiMap {
  Future<List<User>> getAllUsers() async {
    final client = await getClient();
    final data = requireServerApiData(await client.query$AllUsers());
    final users = data.users.allUsers.map(User.fromGraphQL).toList();
    final rootUser = data.users.rootUser;
    if (rootUser != null) {
      users.add(User.fromGraphQL(rootUser));
    }
    return users;
  }

  Future<List<String>> getAllGroups() async {
    final client = await getClient();
    return requireServerApiData(await client.query$AllGroups()).groups.allGroups
        .map((group) => group.name)
        .toList();
  }

  Future<User?> getUser(String login) async {
    QueryResult<Query$GetUser> response;
    try {
      final GraphQLClient client = await getClient();
      final variables = Variables$Query$GetUser(username: login);
      response = await client.query$GetUser(
        Options$Query$GetUser(variables: variables),
      );

      final responseUser = response.parsedData?.users.getUser;
      return responseUser == null ? null : User.fromGraphQL(responseUser);
    } catch (_) {
      return null;
    }
  }

  Future<ServerMutationResult<User>> createUser(
    String username,
    String? displayName,
    List<String>? directMemberOf,
  ) async {
    final client = await getClient();
    final response = await client.mutate$CreateUser(
      Options$Mutation$CreateUser(
        variables: Variables$Mutation$CreateUser(
          user: Input$UserMutationInput(
            username: username,
            displayName: displayName,
            directmemberof: directMemberOf,
          ),
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.createUser,
      decodePayload: (mutation) =>
          mutation.user == null ? null : User.fromGraphQL(mutation.user!),
    );
  }

  Future<ServerMutationResult<User>> updateUser(
    String username,
    String? displayName,
    List<String>? directMemberOf,
  ) async {
    final client = await getClient();
    final response = await client.mutate$UpdateUser(
      Options$Mutation$UpdateUser(
        variables: Variables$Mutation$UpdateUser(
          user: Input$UserMutationInput(
            username: username,
            displayName: displayName,
            directmemberof: directMemberOf,
          ),
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.updateUser,
      decodePayload: (mutation) =>
          mutation.user == null ? null : User.fromGraphQL(mutation.user!),
    );
  }

  Future<ServerMutationResult<void>> deleteUser(String username) async {
    final client = await getClient();
    final response = await client.mutate$DeleteUser(
      Options$Mutation$DeleteUser(
        variables: Variables$Mutation$DeleteUser(username: username),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.deleteUser,
    );
  }

  Future<ServerMutationResult<User>> addSshKey(
    String username,
    String sshKey,
  ) async {
    final client = await getClient();
    final response = await client.mutate$AddSshKey(
      Options$Mutation$AddSshKey(
        variables: Variables$Mutation$AddSshKey(
          sshInput: Input$SshMutationInput(username: username, sshKey: sshKey),
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.addSshKey,
      decodePayload: (mutation) =>
          mutation.user == null ? null : User.fromGraphQL(mutation.user!),
    );
  }

  Future<ServerMutationResult<User>> removeSshKey(
    String username,
    String sshKey,
  ) async {
    final client = await getClient();
    final response = await client.mutate$RemoveSshKey(
      Options$Mutation$RemoveSshKey(
        variables: Variables$Mutation$RemoveSshKey(
          sshInput: Input$SshMutationInput(username: username, sshKey: sshKey),
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.removeSshKey,
      decodePayload: (mutation) =>
          mutation.user == null ? null : User.fromGraphQL(mutation.user!),
    );
  }

  Future<ServerMutationResult<String>> generatePasswordResetLink(
    String username,
  ) async {
    final client = await getClient();
    final response = await client.mutate$GeneratePasswordResetLink(
      Options$Mutation$GeneratePasswordResetLink(
        variables: Variables$Mutation$GeneratePasswordResetLink(
          username: username,
        ),
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.users.generatePasswordResetLink,
      decodePayload: (mutation) => nonEmptySecret(mutation.passwordResetLink),
    );
  }

  Future<ServerMutationResult<void>> deleteEmailPassword(
    String username,
    String uuid,
  ) async {
    final client = await getClient();
    final response = await client.mutate$DeleteEmailPassword(
      Options$Mutation$DeleteEmailPassword(
        variables: Variables$Mutation$DeleteEmailPassword(
          username: username,
          uuid: uuid,
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.emailPasswordMetadataMutations.deleteEmailPassword,
    );
  }
}
