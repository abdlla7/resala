import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/app_strings.dart';
import '../../models/user_entity.dart';
import '../../repositories/subscription_repository.dart';

part 'subscription_state.dart';

class SubscriptionCubit extends Cubit<SubscriptionState> {
  SubscriptionCubit({required SubscriptionRepository repository})
    : _repository = repository,
      super(const SubscriptionInitial());

  final SubscriptionRepository _repository;

  void checkSubscriptionStatus(UserEntity user) {
    final endDate = user.subscriptionEndDate;
    if (user.hasActiveSubscription && endDate != null) {
      emit(SubscriptionActive(expiryDate: endDate));
    } else {
      emit(const SubscriptionExpired());
    }
  }

  Future<void> redeemCode({
    required UserEntity user,
    required String code,
  }) async {
    if (state is SubscriptionLoading) return;
    if (code.trim().isEmpty) {
      emit(SubscriptionFailure(AppStrings.enterScratchCode));
      emit(_statusFor(user));
      return;
    }

    emit(const SubscriptionLoading());
    try {
      final updatedUser = await _repository.redeemCode(
        uid: user.uid,
        code: code,
      );
      final endDate = updatedUser.subscriptionEndDate;
      if (endDate == null) {
        emit(SubscriptionFailure(AppStrings.redemptionTransactionFailed));
        emit(_statusFor(user));
        return;
      }
      emit(SubscriptionActive(expiryDate: endDate));
    } on RedemptionException catch (error) {
      final message = switch (error.failure) {
        RedemptionFailure.invalidCode ||
        RedemptionFailure.alreadyRedeemed => AppStrings.invalidOrUsedCode,
        RedemptionFailure.transactionFailed =>
          AppStrings.redemptionTransactionFailed,
      };
      emit(SubscriptionFailure(message));
      emit(_statusFor(user));
    } catch (_) {
      emit(const SubscriptionFailure(AppStrings.errorOccurred));
      emit(_statusFor(user));
    }
  }

  SubscriptionState _statusFor(UserEntity user) {
    final endDate = user.subscriptionEndDate;
    if (user.hasActiveSubscription && endDate != null) {
      return SubscriptionActive(expiryDate: endDate);
    }
    return const SubscriptionExpired();
  }

  void reset() => emit(const SubscriptionInitial());
}
