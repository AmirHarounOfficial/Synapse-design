import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/pickup.dart';
import '../../../data/repositories/pickup_repository.dart';

/// Hand-over at a bus stop: scan the authorised person's QR, then release
/// the child or refuse.
sealed class HandoverState {
  const HandoverState();
}

class HandoverScanning extends HandoverState {
  const HandoverScanning();
}

class HandoverVerifying extends HandoverState {
  const HandoverVerifying();
}

/// The code matched an authorised person; waiting for Release or Deny.
class HandoverVerified extends HandoverState {
  const HandoverVerified(this.pickup, {this.busy = false, this.error});
  final Pickup pickup;
  final bool busy;
  final String? error;
}

/// The server refused the code (unknown, inactive or not one of my riders).
class HandoverRejected extends HandoverState {
  const HandoverRejected(this.message);
  final String message;
}

class HandoverReleased extends HandoverState {
  const HandoverReleased(this.pickup);
  final Pickup pickup;
}

class HandoverDenied extends HandoverState {
  const HandoverDenied(this.pickup);
  final Pickup pickup;
}

class HandoverCubit extends Cubit<HandoverState> {
  HandoverCubit(this._repo, {required this.routeId, this.stopName}) : super(const HandoverScanning());

  final PickupRepository _repo;
  final int routeId;
  final String? stopName;

  Future<void> scan(String token) async {
    if (state is! HandoverScanning) return;
    final code = token.trim();
    if (code.isEmpty) return;
    emit(const HandoverVerifying());
    try {
      final pickup = await _repo.scan(code, busRouteId: routeId, stopName: stopName);
      emit(HandoverVerified(pickup));
    } catch (e) {
      emit(HandoverRejected(PickupRepository.messageFor(e)));
    }
  }

  void scanAgain() => emit(const HandoverScanning());

  Future<void> release() async {
    final s = state;
    if (s is! HandoverVerified || s.busy) return;
    emit(HandoverVerified(s.pickup, busy: true));
    try {
      emit(HandoverReleased(await _repo.release(s.pickup.id)));
    } catch (e) {
      emit(HandoverVerified(s.pickup, error: PickupRepository.messageFor(e)));
    }
  }

  Future<void> deny(String reason) async {
    final s = state;
    if (s is! HandoverVerified || s.busy) return;
    emit(HandoverVerified(s.pickup, busy: true));
    try {
      emit(HandoverDenied(await _repo.deny(s.pickup.id, reason)));
    } catch (e) {
      emit(HandoverVerified(s.pickup, error: PickupRepository.messageFor(e)));
    }
  }
}
