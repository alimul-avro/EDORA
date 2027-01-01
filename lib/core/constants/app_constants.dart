import '../app_version.dart';

/// Application-wide constants. No machine-specific paths live here.
abstract final class AppInfo {
  static const name = 'EDORA';
  static const tagline = 'Unified School Management System';
  static const version = kAppVersion;
  static const build = 2;
  static const databaseFileName = 'edora.db';
  static const backupExtension = '.edubackup';
  static const backupFormatVersion = 1;

  /// Current SQLite schema version (see `core/database/migrations.dart`).
  static const schemaVersion = 2;

  /// Minimum schema version this build can restore from a backup.
  static const minRestorableSchemaVersion = 1;
}

/// Days of the week used by the timetable, aligned with the Bangladeshi
/// working week (Saturday first) but configurable through settings text.
const List<String> kWeekDayNames = <String>[
  'Saturday',
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
];

/// Stable option codes. UI labels come from localization keys.
abstract final class StatusCodes {
  static const active = 'active';
  static const inactive = 'inactive';
  static const archived = 'archived';
  static const graduated = 'graduated';
  static const transferred = 'transferred';

  static const present = 'present';
  static const absent = 'absent';
  static const late = 'late';
  static const leave = 'leave';

  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const confirmed = 'confirmed';

  static const due = 'due';
  static const partial = 'partial';
  static const paid = 'paid';
  static const cancelled = 'cancelled';

  static const scheduled = 'scheduled';
  static const ongoing = 'ongoing';
  static const published = 'published';
  static const closed = 'closed';

  static const draft = 'draft';
  static const onLeave = 'on_leave';
  static const resigned = 'resigned';
  static const terminated = 'terminated';

  static const monthly = 'monthly';
  static const annual = 'annual';
  static const oneTime = 'one_time';

  static const percent = 'percent';
  static const fixed = 'fixed';
}

abstract final class PaymentMethods {
  static const cash = 'cash';
  static const bkash = 'bkash';
  static const nagad = 'nagad';
  static const bank = 'bank';
  static const card = 'card';
  static const cheque = 'cheque';

  static const all = <String>[cash, bkash, nagad, bank, card, cheque];
}

abstract final class NoticeAudiences {
  static const all = 'all';
  static const students = 'students';
  static const guardians = 'guardians';
  static const teachers = 'teachers';
  static const staff = 'staff';

  static const values = <String>[all, students, guardians, teachers, staff];
}

/// Keys used by `app_settings`. Values are JSON-encoded scalars.
abstract final class SettingKeys {
  static const themeMode = 'theme_mode';
  static const locale = 'locale';
  static const currencyCode = 'currency_code';
  static const currencySymbol = 'currency_symbol';
  static const dateFormat = 'date_format';
  static const useBanglaNumerals = 'use_bangla_numerals';
  static const lakhCroreGrouping = 'lakh_crore_grouping';
  static const schoolName = 'school_name';
  static const schoolNameBn = 'school_name_bn';
  static const schoolAddress = 'school_address';
  static const schoolPhone = 'school_phone';
  static const schoolEmail = 'school_email';
  static const schoolLogoPath = 'school_logo_path';
  static const brandLogoLight = 'brand_logo_light';
  static const brandLogoDark = 'brand_logo_dark';
  static const brandSymbolLight = 'brand_symbol_light';
  static const brandSymbolDark = 'brand_symbol_dark';
  static const principalName = 'principal_name';
  static const currentSessionId = 'current_session_id';
  static const currentUserId = 'current_user_id';
  static const defaultGradingSystemId = 'default_grading_system_id';
  static const lastBackupAt = 'last_backup_at';
  static const setupCompleted = 'setup_completed';
}

/// Numeric and layout constants shared by screens.
abstract final class Layout {
  static const double mobileBreakpoint = 720;
  static const double desktopBreakpoint = 1080;
  static const double sidebarWidth = 244;
  static const double sidebarCollapsedWidth = 76;
  static const double contentMaxWidth = 1440;
  static const double pagePadding = 20;
  static const double cardRadius = 12;
  static const double fieldRadius = 8;
}
