import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/register_usecase.dart';
import '../../../../core/storage/hive_service.dart';

// ─── EVENTS ──────────────────────────────────────────────────────────────────

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class AuthLoginRequested extends AuthEvent {
  final String identifier;
  final String password;
  const AuthLoginRequested({required this.identifier, required this.password});
  @override
  List<Object?> get props => [identifier, password];
}

class AuthRegisterRequested extends AuthEvent {
  final String email;
  final String phone;
  final String password;
  final String role;
  final String? firstName;
  final String? lastName;
  final String? address;
  final String? businessName;
  final String? specialty;
  final String? quarter;

  const AuthRegisterRequested({
    required this.email,
    required this.phone,
    required this.password,
    required this.role,
    this.firstName,
    this.lastName,
    this.address,
    this.businessName,
    this.specialty,
    this.quarter,
  });
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

// ─── STATES ──────────────────────────────────────────────────────────────────

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final UserEntity user;
  const AuthAuthenticated(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
  @override
  List<Object?> get props => [message];
}

// ─── BLOC ────────────────────────────────────────────────────────────────────

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final LoginUsecase loginUseCase;
  final RegisterUsecase registerUseCase;
  final AuthRepository repository;

  AuthBloc({
    required this.loginUseCase,
    required this.registerUseCase,
    required AuthRepository authRepository,
  }) : repository = authRepository,
       super(_getInitialState()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  static AuthState _getInitialState() {
    try {
      final cached = HiveService.getItem(HiveService.userBox, 'current_user');
      if (cached != null && cached is Map) {
        final artisanRaw = cached['artisan'];
        final artisan = artisanRaw is Map ? Map<String, dynamic>.from(artisanRaw) : null;
        final subRaw = artisan?['subscription'];
        final subscription = subRaw is Map ? Map<String, dynamic>.from(subRaw) : null;

        final user = UserEntity(
          id: (cached['id'] ?? '').toString(),
          email: (cached['email'] ?? '').toString(),
          phone: (cached['phone'] ?? '').toString(),
          role: (cached['role'] ?? 'CLIENT').toString(),
          artisanId: artisan?['id']?.toString() ?? cached['artisanId']?.toString(),
          businessName: artisan?['businessName']?.toString(),
          subscriptionPlan: subscription?['plan']?.toString(),
          isOwner: cached['isOwner'] as bool? ?? true,
          canManageFinances: cached['canManageFinances'] as bool? ?? true,
        );
        return AuthAuthenticated(user);
      }
    } catch (_) {}
    return AuthInitial();
  }

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is! AuthAuthenticated) {
      emit(AuthLoading());
    }
    try {
      final isLoggedIn = await repository.isLoggedIn().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (!isLoggedIn) {
        emit(AuthUnauthenticated());
        return;
      }
      final result = await repository.getCurrentUser().timeout(
        const Duration(seconds: 5),
        onTimeout: () => Left('Timeout'),
      );
      result.fold(
        (error) {
          if (state is! AuthAuthenticated) {
            emit(AuthUnauthenticated());
          }
        },
        (user) => emit(AuthAuthenticated(user)),
      );
    } catch (_) {
      if (state is! AuthAuthenticated) {
        emit(AuthUnauthenticated());
      }
    }
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final result = await loginUseCase(event.identifier, event.password).timeout(
        const Duration(seconds: 30),
        onTimeout: () => Left('Le serveur ne répond pas. Vérifiez que le backend est démarré.'),
      );
      result.fold(
        (error) => emit(AuthError(error)),
        (user) => emit(AuthAuthenticated(user)),
      );
    } catch (e) {
      emit(AuthError('Erreur de connexion : ${e.toString()}'));
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final result = await registerUseCase(
        email: event.email,
        phone: event.phone,
        password: event.password,
        role: event.role,
        firstName: event.firstName,
        lastName: event.lastName,
        address: event.address,
        businessName: event.businessName,
        specialty: event.specialty,
        quarter: event.quarter,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () => Left('Le serveur ne répond pas. Vérifiez que le backend est démarré.'),
      );
      result.fold(
        (error) => emit(AuthError(error)),
        (user) => emit(AuthAuthenticated(user)),
      );
    } catch (e) {
      emit(AuthError('Erreur d\'inscription : ${e.toString()}'));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await repository.logout();
    emit(AuthUnauthenticated());
  }
}
