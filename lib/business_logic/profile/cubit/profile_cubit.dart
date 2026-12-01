import 'dart:developer';
import 'dart:io';

import 'package:app/core/session/session_guard.dart';
import 'package:app/functions/functions.dart';
import 'package:app/helpers/my_navigation.dart';
import 'package:app/models/user/user_model.dart';
import 'package:app/network/services/profile_service.dart';
import 'package:dio/dio.dart';

// import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'profile_state.dart';

class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({UserModel? initialUserModel}) : super(ProfileInitial()) {
    userModel = initialUserModel ?? ProfileServices.loadCachedUser();
    if (userModel != null) {
      _lastFetchTime = DateTime.now();
      // Wait a microtask to emit success so listeners can catch it
      Future.microtask(() => emit(GetProfileSuccess()));
    }
  }

  static ProfileCubit get(BuildContext context) => BlocProvider.of(context);

  bool isLoadingProfile = false;
  bool isLoading = false;
  bool isLoadingUpdate = false;
  bool isLoadingChangeNotifications = false;
  bool isLoadingChangePassword = false;

  UserModel? userModel;
  DateTime? _lastFetchTime;

  void setUser(UserModel user) {
    userModel = user;
    _lastFetchTime = DateTime.now();
    ProfileServices.cacheUser(user);
    emit(GetProfileSuccess());
  }

  void clearCache() {
    userModel = null;
    _lastFetchTime = null;
    isLoadingProfile = false;
    emit(ProfileInitial());
  }

  Future<void> getProfile({bool forceRefresh = true}) async {
    // Default: always refetch profile so balance/points stay current.
    if (!forceRefresh && userModel != null && !isLoadingProfile) {
      return;
    }
    isLoadingProfile = true;
    emit(GetProfileLoading());
    try {
      final result = await ProfileServices.getProfileWithStatus();
      switch (result.outcome) {
        case ProfileFetchOutcome.success:
          userModel = result.user ?? userModel;
          _lastFetchTime = DateTime.now();
          isLoadingProfile = false;
          emit(GetProfileSuccess());
          break;
        case ProfileFetchOutcome.unauthorized:
          // Session died while the app is open (expired token / 3-month
          // inactivity). Send the user to login instead of leaving a stale or
          // empty profile on screen.
          isLoadingProfile = false;
          emit(GetProfileError());
          await forceLogoutToLogin();
          break;
        case ProfileFetchOutcome.transientError:
          // Network error / 5xx — keep whatever we already have; never log the
          // user out on a transient failure.
          userModel ??= result.user ?? ProfileServices.loadCachedUser();
          isLoadingProfile = false;
          emit(GetProfileSuccess());
          break;
      }
    } catch (e) {
      isLoadingProfile = false;
      emit(GetProfileError());
      log('$e');
    }
  }

  Future<void> changePassword(String password, BuildContext context) async {
    isLoadingChangePassword = true;
    emit(ChangePasswordLoading());
    try {
      Response? response = await ProfileServices.updatePassword(
        phone: userModel!.phoneNumber,
        password: password,
        loggedIn: true,
      );

      if (response?.statusCode == 200) {
        // ignore: use_build_context_synchronously
        showMessage(
          context: context,
          message: '${response?.data['msg'] ?? response?.data['message'] ?? 'Password updated'}',
          color: Colors.green,
        );

        // ignore: use_build_context_synchronously
        await getProfile();

        // ignore: use_build_context_synchronously
        MyNavigator.back(context);
        isLoadingChangePassword = false;
        emit(ChangePasswordSuccess());
      } else {
        final msg = response?.data is Map
            ? (response?.data['msg'] ??
                response?.data['message'] ??
                'Failed to change password')
            : 'Failed to change password';
        // ignore: use_build_context_synchronously
        showMessage(context: context, message: '$msg', color: Colors.red);
        isLoadingChangePassword = false;
        emit(ChangePasswordError());
      }
    } catch (e) {
      isLoadingChangePassword = false;
      log(e.toString());
      // ignore: use_build_context_synchronously
      showMessage(
        context: context,
        message: 'Failed to change password',
        color: Colors.red,
      );
      emit(ChangePasswordError());
    }
  }
}
