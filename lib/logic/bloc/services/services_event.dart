part of 'services_bloc.dart';

sealed class const ServicesEvent() extends Equatable;

class const _ServicesObserved(this.observation) extends ServicesEvent {
  final CachedValue<List<Service>>? observation;

  @override
  List<Object?> get props => [observation];
}

class const ServicesReload() extends ServicesEvent {
  @override
  List<Object?> get props => [];
}

class const ServiceRestart(this.service) extends ServicesEvent {
  final Service service;

  @override
  List<Object?> get props => [service];
}

class ServicesMove(Map<String, String> destinations) extends ServicesEvent {
  this : destinations = Map.unmodifiable(destinations);

  final Map<String, String> destinations;

  @override
  List<Object?> get props => [destinations];
}
