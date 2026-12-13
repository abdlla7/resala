import 'package:flutter_test/flutter_test.dart';
import 'package:resala/blocs/subscription/subscription_cubit.dart';
import 'package:resala/repositories/subscription_repository.dart';

import 'fakes.dart';

void main() {
  late FakeSubscriptionRepository repository;
  late SubscriptionCubit cubit;

  setUp(() {
    repository = FakeSubscriptionRepository();
    cubit = SubscriptionCubit(repository: repository);
  });

  tearDown(() => cubit.close());

  test('successful redemption activates the subscription', () async {
    final states = expectLater(
      cubit.stream,
      emitsInOrder([isA<SubscriptionLoading>(), isA<SubscriptionActive>()]),
    );

    await cubit.redeemCode(user: testUser(), code: 'ABC-123');
    await states;
    expect(repository.lastCode, 'ABC-123');
  });

  test('invalid code restores the previous expired status', () async {
    repository.error = const RedemptionException(RedemptionFailure.invalidCode);
    final states = expectLater(
      cubit.stream,
      emitsInOrder([
        isA<SubscriptionLoading>(),
        isA<SubscriptionFailure>(),
        isA<SubscriptionExpired>(),
      ]),
    );

    await cubit.redeemCode(user: testUser(), code: 'BAD');
    await states;
  });

  test('empty code preserves an active subscription', () async {
    final user = testUser(
      subscriptionActive: true,
      subscriptionEndDate: DateTime.now().add(const Duration(days: 2)),
    );
    final states = expectLater(
      cubit.stream,
      emitsInOrder([isA<SubscriptionFailure>(), isA<SubscriptionActive>()]),
    );

    await cubit.redeemCode(user: user, code: '  ');
    await states;
    expect(repository.lastCode, isNull);
  });
}
