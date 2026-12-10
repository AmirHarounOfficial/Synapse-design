import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/data_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';

/// Loads one value from the API: Loading → Loaded / Error.
class LoadCubit<T> extends Cubit<DataState<T>> {
  LoadCubit(this._loader) : super(const DataLoading());

  final Future<T> Function() _loader;

  /// [silent] keeps the current data on screen while refreshing.
  Future<void> load({bool silent = false}) async {
    if (!silent || state is! DataLoaded<T>) emit(const DataLoading());
    try {
      final value = await _loader();
      if (!isClosed) emit(DataLoaded(value));
    } catch (e) {
      if (!isClosed) emit(DataError(apiErrorMessage(e)));
    }
  }
}

/// Builds a [LoadCubit] and shows a loading state, an error with retry, an
/// empty state ([isEmpty] + [empty]) or the data.
///
/// [builder] receives `reload`, which refreshes without hiding the data.
class LoadView<T> extends StatelessWidget {
  const LoadView({
    super.key,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.empty,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final bool Function(T data)? isEmpty;
  final Widget? empty;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LoadCubit<T>>(
      create: (_) => LoadCubit<T>(load)..load(),
      child: BlocBuilder<LoadCubit<T>, DataState<T>>(
        builder: (context, state) {
          final cubit = context.read<LoadCubit<T>>();
          return switch (state) {
            DataLoading<T>() => const LoadingState(),
            DataError<T>(:final message) => ErrorState(message: message, onRetry: cubit.load),
            DataLoaded<T>(:final data) => (isEmpty?.call(data) ?? false) && empty != null
                ? RefreshIndicator(
                    onRefresh: () => cubit.load(silent: true),
                    child: ListView(children: [empty!]),
                  )
                : builder(context, data, () => cubit.load(silent: true)),
          };
        },
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator(color: SchooKeepColors.primary)),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: SchooKeepColors.error),
            const SizedBox(height: 12),
            Text(
              context.tr(en: 'Could not load this', ar: 'تعذّر تحميل البيانات'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: SchooKeepColors.textSecondary)),
            const SizedBox(height: 16),
            SchooKeepButton(
              label: context.tr(en: 'Try again', ar: 'إعادة المحاولة'),
              onPressed: onRetry,
              fullWidth: false,
              height: 44,
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: SchooKeepColors.textSecondary),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: SchooKeepColors.textPrimary)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: SchooKeepColors.textSecondary)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}
