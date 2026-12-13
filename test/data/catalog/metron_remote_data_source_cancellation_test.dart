import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source_impl.dart";

class MockDio extends Mock implements Dio {}

void main() {
  setUpAll(() {
    registerFallbackValue(RequestOptions(path: "/"));
    registerFallbackValue(CancelToken());
  });

  group("MetronRemoteDataSourceImpl cancellation", () {
    late MockDio dio;
    late MetronRemoteDataSourceImpl dataSource;

    setUp(() {
      dio = MockDio();
      dataSource = MetronRemoteDataSourceImpl(dio);
    });

    test(
      "forwards cancelToken when fetching first page via searchIssues",
      () async {
        final token = CancelToken();

        when(
          () => dio.get<dynamic>(
            "issue/",
            queryParameters: any(named: "queryParameters"),
            cancelToken: token,
            options: any(named: "options"),
            onReceiveProgress: any(named: "onReceiveProgress"),
          ),
        ).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: "issue/"),
            data: {"count": 1, "results": []},
          ),
        );

        final res = await dataSource.searchIssues("spawn", cancelToken: token);

        expect(res.count, 1);
        verify(
          () => dio.get<dynamic>(
            "issue/",
            queryParameters: any(named: "queryParameters"),
            cancelToken: token,
            options: any(named: "options"),
            onReceiveProgress: any(named: "onReceiveProgress"),
          ),
        ).called(1);
      },
    );
  });
}
