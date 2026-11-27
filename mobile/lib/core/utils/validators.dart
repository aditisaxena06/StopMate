/// Input validation helpers shared across auth, profile, and saved places.
class Validators {
  const Validators._();

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Password is required.';
    }
    if (raw.length < 8) {
      return 'Use at least 8 characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(raw) || !RegExp(r'[0-9]').hasMatch(raw)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static String? validateName(String? value, {String field = 'Name'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$field is required.';
    }
    if (trimmed.length < 2) {
      return '$field must be at least 2 characters.';
    }
    if (trimmed.length > 80) {
      return '$field must be 80 characters or fewer.';
    }
    return null;
  }
}
