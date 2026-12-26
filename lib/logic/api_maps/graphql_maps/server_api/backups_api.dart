part of 'server_api.dart';

mixin BackupsApi on GraphQLApiMap {
  Future<List<Backup>> getBackups() async {
    final client = await getClient();
    return requireServerApiData(await client.query$AllBackupSnapshots())
        .backup
        .allSnapshots
        .map(Backup.fromGraphQL)
        .toList();
  }

  Future<BackupConfiguration> getBackupsConfiguration() async {
    final client = await getClient();
    return BackupConfiguration.fromGraphQL(
      requireServerApiData(
        await client.query$BackupConfiguration(
          Options$Query$BackupConfiguration(context: sensitiveGraphQLContext),
        ),
      ).backup.configuration,
    );
  }

  Future<ServerMutationResult<void>> forceBackupListReload() async {
    final client = await getClient();
    final response = await client.mutate$ForceSnapshotsReload(
      Options$Mutation$ForceSnapshotsReload(
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.forceSnapshotsReload,
    );
  }

  Future<ServerMutationResult<ServerJob>> startBackup(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$StartBackup(
      Options$Mutation$StartBackup(
        variables: Variables$Mutation$StartBackup(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.startBackup,
      decodePayload: (mutation) =>
          mutation.job == null ? null : ServerJob.fromGraphQL(mutation.job!),
    );
  }

  Future<ServerMutationResult<BackupConfiguration>> setAutobackupPeriod({
    int? period,
  }) async {
    final client = await getClient();
    final response = await client.mutate$SetAutobackupPeriod(
      Options$Mutation$SetAutobackupPeriod(
        variables: Variables$Mutation$SetAutobackupPeriod(period: period),
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.setAutobackupPeriod,
      decodePayload: (mutation) => mutation.configuration == null
          ? null
          : BackupConfiguration.fromGraphQL(mutation.configuration!),
    );
  }

  Future<ServerMutationResult<BackupConfiguration>> setAutobackupQuotas(
    AutobackupQuotas quotas,
  ) async {
    final client = await getClient();
    final response = await client.mutate$setAutobackupQuotas(
      Options$Mutation$setAutobackupQuotas(
        variables: Variables$Mutation$setAutobackupQuotas(
          quotas: Input$AutobackupQuotasInput(
            last: quotas.last,
            daily: quotas.daily,
            weekly: quotas.weekly,
            monthly: quotas.monthly,
            yearly: quotas.yearly,
          ),
        ),
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.setAutobackupQuotas,
      decodePayload: (mutation) => mutation.configuration == null
          ? null
          : BackupConfiguration.fromGraphQL(mutation.configuration!),
    );
  }

  Future<ServerMutationResult<BackupConfiguration>> removeRepository() async {
    final client = await getClient();
    final response = await client.mutate$RemoveRepository(
      Options$Mutation$RemoveRepository(
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.removeRepository,
      decodePayload: (mutation) => mutation.configuration == null
          ? null
          : BackupConfiguration.fromGraphQL(mutation.configuration!),
    );
  }

  Future<ServerMutationResult<BackupConfiguration>> initializeRepository(
    InitializeRepositoryInput input,
  ) async {
    final client = await getClient();
    final response = await client.mutate$InitializeRepository(
      Options$Mutation$InitializeRepository(
        variables: Variables$Mutation$InitializeRepository(
          repository: Input$InitializeRepositoryInput(
            locationId: input.locationId,
            locationName: input.locationName,
            login: input.login,
            password: input.password,
            provider: input.provider.toGraphQL(),
          ),
        ),
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.initializeRepository,
      decodePayload: (mutation) => mutation.configuration == null
          ? null
          : BackupConfiguration.fromGraphQL(mutation.configuration!),
    );
  }

  Future<ServerMutationResult<ServerJob>> restoreBackup(
    String snapshotId,
    BackupRestoreStrategy strategy,
  ) async {
    final client = await getClient();
    final response = await client.mutate$RestoreBackup(
      Options$Mutation$RestoreBackup(
        variables: Variables$Mutation$RestoreBackup(
          snapshotId: snapshotId,
          strategy: strategy.toGraphQL,
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.restoreBackup,
      decodePayload: (mutation) =>
          mutation.job == null ? null : ServerJob.fromGraphQL(mutation.job!),
    );
  }

  Future<ServerMutationResult<void>> forgetSnapshot(String snapshotId) async {
    final client = await getClient();
    final response = await client.mutate$ForgetSnapshot(
      Options$Mutation$ForgetSnapshot(
        variables: Variables$Mutation$ForgetSnapshot(snapshotId: snapshotId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.backup.forgetSnapshot,
    );
  }
}
