// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weekly_releases_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(WeeklyReleases)
final weeklyReleasesProvider = WeeklyReleasesFamily._();

final class WeeklyReleasesProvider
    extends $AsyncNotifierProvider<WeeklyReleases, List<IssueList>> {
  WeeklyReleasesProvider._({
    required WeeklyReleasesFamily super.from,
    required DateTime? super.argument,
  }) : super(
         retry: null,
         name: r'weeklyReleasesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$weeklyReleasesHash();

  @override
  String toString() {
    return r'weeklyReleasesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  WeeklyReleases create() => WeeklyReleases();

  @override
  bool operator ==(Object other) {
    return other is WeeklyReleasesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$weeklyReleasesHash() => r'4f13311303ed7605317f8a993476589c943eeb12';

final class WeeklyReleasesFamily extends $Family
    with
        $ClassFamilyOverride<
          WeeklyReleases,
          AsyncValue<List<IssueList>>,
          List<IssueList>,
          FutureOr<List<IssueList>>,
          DateTime?
        > {
  WeeklyReleasesFamily._()
    : super(
        retry: null,
        name: r'weeklyReleasesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WeeklyReleasesProvider call([DateTime? date]) =>
      WeeklyReleasesProvider._(argument: date, from: this);

  @override
  String toString() => r'weeklyReleasesProvider';
}

abstract class _$WeeklyReleases extends $AsyncNotifier<List<IssueList>> {
  late final _$args = ref.$arg as DateTime?;
  DateTime? get date => _$args;

  FutureOr<List<IssueList>> build([DateTime? date]);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<IssueList>>, List<IssueList>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<IssueList>>, List<IssueList>>,
              AsyncValue<List<IssueList>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

@ProviderFor(FocReleases)
final focReleasesProvider = FocReleasesFamily._();

final class FocReleasesProvider
    extends $AsyncNotifierProvider<FocReleases, List<IssueList>> {
  FocReleasesProvider._({
    required FocReleasesFamily super.from,
    required DateTime super.argument,
  }) : super(
         retry: null,
         name: r'focReleasesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$focReleasesHash();

  @override
  String toString() {
    return r'focReleasesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  FocReleases create() => FocReleases();

  @override
  bool operator ==(Object other) {
    return other is FocReleasesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$focReleasesHash() => r'b5a21012e5ee4cefe0d4ab60ddf0a259a6a75a19';

final class FocReleasesFamily extends $Family
    with
        $ClassFamilyOverride<
          FocReleases,
          AsyncValue<List<IssueList>>,
          List<IssueList>,
          FutureOr<List<IssueList>>,
          DateTime
        > {
  FocReleasesFamily._()
    : super(
        retry: null,
        name: r'focReleasesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  FocReleasesProvider call(DateTime date) =>
      FocReleasesProvider._(argument: date, from: this);

  @override
  String toString() => r'focReleasesProvider';
}

abstract class _$FocReleases extends $AsyncNotifier<List<IssueList>> {
  late final _$args = ref.$arg as DateTime;
  DateTime get date => _$args;

  FutureOr<List<IssueList>> build(DateTime date);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<IssueList>>, List<IssueList>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<IssueList>>, List<IssueList>>,
              AsyncValue<List<IssueList>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
