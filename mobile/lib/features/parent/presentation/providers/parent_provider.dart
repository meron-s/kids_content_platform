import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/child_profile_model.dart';

class ParentState {
  final List<ChildProfileModel> children;
  final ChildProfileModel? activeChild;
  final bool isLoading;
  final String? errorMessage;

  const ParentState({
    this.children = const [],
    this.activeChild,
    this.isLoading = false,
    this.errorMessage,
  });

  ParentState copyWith({
    List<ChildProfileModel>? children,
    ChildProfileModel? activeChild,
    bool? isLoading,
    String? errorMessage,
  }) {
    return ParentState(
      children: children ?? this.children,
      activeChild: activeChild ?? this.activeChild,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class ParentNotifier extends StateNotifier<ParentState> {
  final Ref _ref;
  Future<void>? _inFlightLoad;

  ParentNotifier(this._ref) : super(const ParentState());

  void reset() {
    _inFlightLoad = null;
    state = const ParentState();
  }

  Future<void> loadChildren({bool showLoading = true}) {
    if (_inFlightLoad != null) return _inFlightLoad!;
    final future = _performLoadChildren(showLoading: showLoading);
    _inFlightLoad = future;
    future.whenComplete(() {
      if (_inFlightLoad == future) {
        _inFlightLoad = null;
      }
    });
    return future;
  }

  Future<void> _performLoadChildren({bool showLoading = true}) async {
    if (showLoading && state.children.isEmpty) {
      state = state.copyWith(isLoading: true, errorMessage: null);
    }
    try {
      final repo = _ref.read(parentRepositoryProvider);
      final prefs = _ref.read(preferencesServiceProvider);
      final list = await repo.getChildren();
      if (!mounted) return;

      ChildProfileModel? selected;
      final savedId = prefs.activeChildId;
      if (savedId != null) {
        selected = list.cast<ChildProfileModel?>().firstWhere(
          (c) => c?.id == savedId,
          orElse: () => null,
        );
      }
      selected ??= list.isNotEmpty ? list.first : null;

      state = state.copyWith(
        isLoading: false,
        children: list,
        activeChild: selected,
      );

      if (selected != null) {
        await prefs.setActiveChild(
          id: selected.id,
          nickname: selected.nickname,
          ageBand: selected.ageBand,
        );
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
    }
  }

  Future<void> selectActiveChild(ChildProfileModel child) async {
    final prefs = _ref.read(preferencesServiceProvider);
    await prefs.setActiveChild(
      id: child.id,
      nickname: child.nickname,
      ageBand: child.ageBand,
    );
    state = state.copyWith(activeChild: child);
  }

  Future<bool> addChild(ChildProfileModel newChild) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(parentRepositoryProvider);
      final created = await repo.createChild(newChild);
      final updatedList = [...state.children, created];
      state = state.copyWith(isLoading: false, children: updatedList);
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<bool> deleteChild(String id, String pin) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(parentRepositoryProvider);
      await repo.deleteChild(id, pin);
      final updatedList = state.children.where((c) => c.id != id).toList();
      state = state.copyWith(isLoading: false, children: updatedList);
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<bool> updateChild(String id, Map<String, dynamic> updates) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(parentRepositoryProvider);
      final updated = await repo.updateChild(id, updates);
      final updatedList = state.children
          .map((c) => c.id == id ? updated : c)
          .toList();
      final updatedActive = state.activeChild?.id == id
          ? updated
          : state.activeChild;
      state = state.copyWith(
        isLoading: false,
        children: updatedList,
        activeChild: updatedActive,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<String?> uploadAvatar({
    required String avatarData,
    String? contentType,
    String? childId,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(parentRepositoryProvider);
      final avatarUrl = await repo.uploadAvatar(
        avatarData: avatarData,
        contentType: contentType,
        childId: childId,
      );

      if (childId != null) {
        final updatedList = state.children.map((c) {
          if (c.id == childId) {
            return c.copyWith(avatarUrl: avatarUrl);
          }
          return c;
        }).toList();
        final updatedActive = state.activeChild?.id == childId
            ? state.activeChild?.copyWith(avatarUrl: avatarUrl)
            : state.activeChild;
        state = state.copyWith(
          isLoading: false,
          children: updatedList,
          activeChild: updatedActive,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
      return avatarUrl;
    } catch (e) {
      if (!mounted) return null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return null;
    }
  }

  Future<bool> updateChildControls(
    String childId, {
    int? dailyLimitMin,
    String? bedtimeStart,
    String? bedtimeEnd,
    List<String>? blockedCategoryIds,
    List<String>? blockedVideoIds,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(parentRepositoryProvider);
      final payload = <String, dynamic>{
        'dailyLimitMin': dailyLimitMin,
        'bedtimeStart': bedtimeStart,
        'bedtimeEnd': bedtimeEnd,
      };
      if (blockedCategoryIds != null) {
        payload['blockedCategoryIds'] = blockedCategoryIds;
      }
      if (blockedVideoIds != null) {
        payload['blockedVideoIds'] = blockedVideoIds;
      }

      await repo.updateChildControls(childId, payload);
      await loadChildren();
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }
}

final parentProvider = StateNotifierProvider<ParentNotifier, ParentState>((
  ref,
) {
  return ParentNotifier(ref);
});
