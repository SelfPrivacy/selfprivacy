part of 'server_api.dart';

mixin ServicesApi on GraphQLApiMap {
  Future<List<Service>> getAllServices() async {
    final client = await getClient();
    return requireServerApiData(
      await client.query$AllServices(
        Options$Query$AllServices(context: sensitiveGraphQLContext),
      ),
    ).services.allServices.map(Service.fromGraphQL).toList();
  }

  Future<ServerMutationResult<void>> enableService(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$EnableService(
      Options$Mutation$EnableService(
        variables: Variables$Mutation$EnableService(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.enableService,
    );
  }

  Future<ServerMutationResult<void>> disableService(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$DisableService(
      Options$Mutation$DisableService(
        variables: Variables$Mutation$DisableService(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.disableService,
    );
  }

  Future<ServerMutationResult<void>> stopService(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$StopService(
      Options$Mutation$StopService(
        variables: Variables$Mutation$StopService(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.stopService,
    );
  }

  Future<ServerMutationResult<void>> startService(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$StartService(
      Options$Mutation$StartService(
        variables: Variables$Mutation$StartService(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.startService,
    );
  }

  Future<ServerMutationResult<void>> restartService(String serviceId) async {
    final client = await getClient();
    final response = await client.mutate$RestartService(
      Options$Mutation$RestartService(
        variables: Variables$Mutation$RestartService(serviceId: serviceId),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.restartService,
    );
  }

  Future<ServerMutationResult<ServerJob>> moveService(
    String serviceId,
    String destination,
  ) async {
    final client = await getClient();
    final response = await client.mutate$MoveService(
      Options$Mutation$MoveService(
        variables: Variables$Mutation$MoveService(
          input: Input$MoveServiceInput(
            serviceId: serviceId,
            location: destination,
          ),
        ),
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.moveService,
      decodePayload: (mutation) =>
          mutation.job == null ? null : ServerJob.fromGraphQL(mutation.job!),
    );
  }

  Future<ServerMutationResult<void>> setServiceConfiguration(
    String serviceId,
    Map<String, dynamic> settings,
  ) async {
    final client = await getClient();
    final response = await client.mutate$SetServiceConfiguration(
      Options$Mutation$SetServiceConfiguration(
        variables: Variables$Mutation$SetServiceConfiguration(
          input: Input$SetServiceConfigurationInput(
            serviceId: serviceId,
            configuration: settings,
          ),
        ),
        context: sensitiveGraphQLContext,
        errorPolicy: ErrorPolicy.all,
        fetchPolicy: FetchPolicy.noCache,
      ),
    );
    return decodeServerMutation(
      response,
      select: (data) => data.services.setServiceConfiguration,
    );
  }
}
