import '../models/user_entity.dart';

abstract interface class SubscriptionRepository {
  Future<UserEntity> redeemCode({required String uid, required String code});
}

enum RedemptionFailure { invalidCode, alreadyRedeemed, transactionFailed }

class RedemptionException implements Exception {
  const RedemptionException(this.failure);

  final RedemptionFailure failure;

  @override
  String toString() => 'RedemptionException($failure)';
}
