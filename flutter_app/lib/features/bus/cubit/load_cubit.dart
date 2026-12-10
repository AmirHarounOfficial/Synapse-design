import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/data_state.dart';

/// Loads one value from the API with a loading, loaded and error state.
/// Used by the simpler driver screens (dismissals, reports, messages, history).
class LoadCubit<T> extends Cubit<DataState<T>> {
  LoadCubit(this._loader, {String Function(Object e)? messageFor})
      : _messageFor = messageFor ?? apiErrorMessage,
        super(const DataLoading()) {
    load();
  }

  final Future<T> Function() _loader;
  final String Function(Object e) _messageFor;

  /// [silent] keeps the current data on screen while reloading.
  Future<void> load({bool silent = false}) async {
    if (!silent || state is! DataLoaded<T>) emit(const DataLoading());
    try {
      final value = await _loader();
      if (!isClosed) emit(DataLoaded(value));
    } catch (e) {
      if (!isClosed) emit(DataError(_messageFor(e)));
    }
  }
}
