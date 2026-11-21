/// Domain errors surfaced to the UI. Messages are localization keys, never
/// raw SQL text, so internal details cannot leak into dialogs.
sealed class AppException implements Exception {
  const AppException(this.messageKey, {this.detail});

  /// Localization key the presentation layer resolves.
  final String messageKey;

  /// Optional technical detail for logs / support exports.
  final String? detail;

  @override
  String toString() => '$runtimeType($messageKey)${detail == null ? '' : ': $detail'}';
}

class ValidationException extends AppException {
  const ValidationException(super.messageKey, {super.detail});
}

class NotFoundException extends AppException {
  const NotFoundException([super.messageKey = 'error.notFound']);
}

class ConflictException extends AppException {
  const ConflictException(super.messageKey, {super.detail});
}

class PermissionDeniedException extends AppException {
  const PermissionDeniedException(this.permission)
      : super('error.permissionDenied', detail: permission);
  final String permission;
}

class AuthException extends AppException {
  const AuthException(super.messageKey);
}

class BackupException extends AppException {
  const BackupException(super.messageKey, {super.detail});
}

/// Named `AppDatabaseException` so it never collides with sqflite's own
/// `DatabaseException` that repositories catch.
class AppDatabaseException extends AppException {
  const AppDatabaseException(super.messageKey, {super.detail});
}

/// Common validation keys used across modules.
abstract final class ValidationMsgs {
  static const required = 'validation.required';
  static const invalidNumber = 'validation.invalidNumber';
  static const negative = 'validation.negative';
  static const amountTooLarge = 'validation.amountTooLarge';
  static const invalidPhone = 'validation.invalidPhone';
  static const invalidEmail = 'validation.invalidEmail';
  static const range = 'validation.range';
  static const duplicate = 'validation.duplicate';
  static const dateOrder = 'validation.dateOrder';
  static const passwordMismatch = 'validation.passwordMismatch';
  static const passwordTooShort = 'validation.passwordTooShort';
}
