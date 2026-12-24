import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:reloop_mobile/shared/widgets/metric_card.dart';

/// Labels of the metric cards that carry the accent. A screen has at most one,
/// and only while its number needs action.
List<String> emphasizedMetrics(WidgetTester tester) => tester
    .widgetList<MetricCard>(find.byType(MetricCard, skipOffstage: false))
    .where((card) => card.emphasis)
    .map((card) => card.label)
    .toList();

Widget wrapWithMaterial(Widget child) {
  return MaterialApp(
    home: Scaffold(body: child),
  );
}

class MockHttpClientAdapter implements HttpClientAdapter {
  final int statusCode;
  final dynamic responseData;

  MockHttpClientAdapter({this.statusCode = 200, this.responseData});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future? cancelFuture,
  ) async {
    final body = responseData is String
        ? responseData
        : responseData?.toString() ?? '';
    return ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Gradients painted inside the scrolling body of the screen.
List<Gradient> gradientsIn(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(find.descendant(
        of: find.byType(ListView),
        matching: find.byType(DecoratedBox),
      ))
      .map((box) => box.decoration)
      .whereType<BoxDecoration>()
      .map((decoration) => decoration.gradient)
      .whereType<Gradient>()
      .toList();
}
