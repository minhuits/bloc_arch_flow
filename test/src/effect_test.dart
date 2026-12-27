import 'dart:async';

import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeEffectContext<A, P> implements EffectContext<A, P> {
  _FakeEffectContext(this.cancelToken);

  @override
  final CancelToken cancelToken;

  final List<A> sent = [];
  final List<P> presented = [];

  @override
  bool get isCancelled => cancelToken.isCancelled;

  @override
  void send(A action) => sent.add(action);

  @override
  void present(P effect) => presented.add(effect);
}

void main() {
  group('CancelToken', () {
    test('tracks cancellation state and completes whenCancelled idempotently', () async {
      final token = CancelToken();
      expect(token.isCancelled, isFalse);

      var completed = false;
      final future = token.whenCancelled.then((_) => completed = true);

      token.cancel();
      token.cancel(); // Idempotent second call.
      await future;

      expect(token.isCancelled, isTrue);
      expect(completed, isTrue);
    });
  });

  group('Effect constructors and combinators', () {
    test('creates none, send, present, cancelScope, and run effects', () {
      const none = Effect<String, int>.none();
      const send = Effect<String, int>.send('go');
      const present = Effect<String, int>.present(7);
      const cancel = Effect<String, int>.cancelScope(#modal);
      final run = Effect<String, int>.run(
        (_) async {},
        scopeKey: #search,
        onError: (e, _) => 'err:$e',
      );

      expect(none, isA<NoneEffect<String, int>>());
      expect(send, isA<SendEffect<String, int>>());
      expect((send as SendEffect<String, int>).action, equals('go'));
      expect(present, isA<PresentEffect<String, int>>());
      expect((present as PresentEffect<String, int>).effect, equals(7));
      expect(cancel, isA<CancelScopeEffect<String, int>>());
      expect((cancel as CancelScopeEffect<String, int>).scopeKey, equals(#modal));
      expect(run, isA<RunEffect<String, int>>());
      expect((run as RunEffect<String, int>).primaryScopeKey, equals(#search));
      expect(run.scopeKeys, equals([#search]));
      expect(run.onError?.call('boom', StackTrace.empty), equals('err:boom'));
    });

    test('Effect.task sends onSuccess and maps errors via onFailure', () async {
      final okEffect = Effect.task<String, Object, int>(
        (_) async => 42,
        onSuccess: (v) => 'val:$v',
        onFailure: (e, _) => 'fail:$e',
        scopeKey: #taskScope,
      );
      expect(okEffect, isA<RunEffect<String, Object>>());
      final run = okEffect as RunEffect<String, Object>;
      expect(run.primaryScopeKey, equals(#taskScope));

      final ctx = _FakeEffectContext<String, Object>(CancelToken());
      await run.body(ctx);
      expect(ctx.sent, equals(['val:42']));
      expect(run.onError?.call('bad', StackTrace.empty), equals('fail:bad'));
    });

    test('Effect.stream forwards data, onError, onDone and stops on cancel', () async {
      final controller = StreamController<int>();
      final streamEffect = Effect.stream<String, Object, int>(
        () => controller.stream,
        onData: (n) => 'data:$n',
        onError: (e, _) => 'err:$e',
        onDone: () => 'done',
      );

      final ctx = _FakeEffectContext<String, Object>(CancelToken());
      final runFuture = (streamEffect as RunEffect<String, Object>).body(ctx);

      controller
        ..add(1)
        ..addError('oops')
        ..add(2);
      await controller.close();
      await runFuture;

      expect(ctx.sent, equals(['data:1', 'err:oops', 'data:2', 'done']));

      // Verify cancellation terminates an infinite stream cleanly.
      var cancelledStream = false;
      final endless = StreamController<int>(onCancel: () => cancelledStream = true);
      final cancelEffect = Effect.stream<String, Object, int>(
        () => endless.stream,
        onData: (n) => 'n:$n',
      );
      final token = CancelToken();
      final ctx2 = _FakeEffectContext<String, Object>(token);
      final endlessFuture = (cancelEffect as RunEffect<String, Object>).body(ctx2);

      endless.add(10);
      await Future<void>.delayed(Duration.zero);
      token.cancel();
      await endlessFuture;

      expect(cancelledStream, isTrue);
      expect(ctx2.sent, equals(['n:10']));
    });

    test('Effect.merge flattens nested merges, skips none, and unwraps single', () {
      expect(
        Effect.merge<String, int>(const [Effect.none(), Effect.none()]),
        isA<NoneEffect<String, int>>(),
      );

      final single = Effect.merge<String, int>(const [
        Effect.none(),
        Effect.send('only'),
      ]);
      expect(single, isA<SendEffect<String, int>>());

      final nested = Effect.merge<String, int>([
        const Effect.send('a'),
        Effect.merge(const [Effect.present(1), Effect.send('b')]),
      ]);
      expect(nested, isA<MergeEffect<String, int>>());
      expect((nested as MergeEffect<String, int>).effects, hasLength(3));

      final combined = const Effect<String, int>.send('x').mergedWith(
        const Effect<String, int>.present(2),
      );
      expect(combined, isA<MergeEffect<String, int>>());
      expect((combined as MergeEffect<String, int>).effects, hasLength(2));
    });
  });

  group('Effect.map', () {
    test('maps actions, presentations, scopeKeys, onError, cancelScope, and merge', () async {
      final child = Effect.merge<String, int>([
        const Effect.send('childAction'),
        const Effect.present(5),
        const Effect.cancelScope(#inner),
        Effect.run(
          (ctx) async {
            ctx
              ..send('fromRun')
              ..present(9);
          },
          onError: (e, _) => 'childErr:$e',
          scopeKey: #sub,
        ),
      ]);

      final mapped = child.map<String, String>(
        action: (a) => 'parent($a)',
        presentation: (p) => 'ui($p)',
        scopeKey: #outer,
      );

      expect(mapped, isA<MergeEffect<String, String>>());
      final effects = (mapped as MergeEffect<String, String>).effects;
      expect(effects, hasLength(4));
      expect((effects[0] as SendEffect<String, String>).action, equals('parent(childAction)'));
      expect((effects[1] as PresentEffect<String, String>).effect, equals('ui(5)'));
      expect(
        (effects[2] as CancelScopeEffect<String, String>).scopeKey,
        equals((#outer, #inner)),
      );

      final mappedRun = effects[3] as RunEffect<String, String>;
      expect(mappedRun.scopeKeys, equals([#outer, (#outer, #sub)]));
      expect(mappedRun.onError?.call('x', StackTrace.empty), equals('parent(childErr:x)'));

      final parentCtx = _FakeEffectContext<String, String>(CancelToken());
      await mappedRun.body(parentCtx);
      expect(parentCtx.sent, equals(['parent(fromRun)']));
      expect(parentCtx.presented, equals(['ui(9)']));
    });

    test('safely drops child presentations when presentation is null', () async {
      const present = Effect<String, int>.present(99);
      final dropped = present.map<String, Object>(action: (a) => a);
      expect(dropped, isA<NoneEffect<String, Object>>());

      final run = Effect<String, int>.run((context) async {
        context
          ..send('ok')
          ..present(123);
      });
      final mappedRun = run.map<String, Object>(action: (a) => 'p:$a') as RunEffect<String, Object>;
      final parentCtx = _FakeEffectContext<String, Object>(CancelToken());
      await mappedRun.body(parentCtx);

      expect(parentCtx.sent, equals(['p:ok']));
      expect(parentCtx.presented, isEmpty);
    });
  });
}
