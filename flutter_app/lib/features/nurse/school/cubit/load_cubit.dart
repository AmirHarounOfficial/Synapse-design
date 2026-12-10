import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/network/data_state.dart';

/// Loads one value from the API and exposes it as a [DataState].
///
/// The school screens all follow the same pattern (load, show, reload after a
/// change), so they share this cubit and pass the call to make.
class LoadCubit<T> extends Cubit<DataState<T>> {
  LoadCubit(this._loader, {bool autoload = true}) : super(DataLoading<T>()) {
    if (autoload) load();
  }

  final Future<T> Function() _loader;

  /// Reloads. With [quiet] the current data stays on screen while loading.
  Future<void> load({bool quiet = false}) async {
    if (isClosed) return;
    if (!quiet || state is! DataLoaded<T>) emit(DataLoading<T>());
    try {
      final value = await _loader();
      if (!isClosed) emit(DataLoaded<T>(value));
    } catch (e) {
      if (!isClosed) emit(DataError<T>(apiErrorMessage(e)));
    }
  }

  /// Replaces the loaded value after a local change (for example a reply).
  void set(T value) {
    if (!isClosed) emit(DataLoaded<T>(value));
  }
}
