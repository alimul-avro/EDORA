/// SQLite DDL for EDORA.
///
/// Version 1 holds the core school domain; version 2 adds system tables
/// (settings, counters, audit, notices, backups) so the migration path is real
/// and testable rather than a single `CREATE TABLE` dump.
abstract final class SchemaSql {
  static const List<String> v1 = <String>[
    '''
    CREATE TABLE roles (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      description TEXT,
      permissions TEXT NOT NULL DEFAULT '[]',
      is_system INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      hash_iterations INTEGER NOT NULL DEFAULT 120000,
      full_name TEXT NOT NULL,
      email TEXT,
      phone TEXT,
      role_id INTEGER NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
      must_change_password INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      last_login_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_users_role ON users(role_id)',
    '''
    CREATE TABLE academic_sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      start_date TEXT NOT NULL,
      end_date TEXT NOT NULL,
      is_current INTEGER NOT NULL DEFAULT 0,
      is_closed INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE classes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      code TEXT,
      level_order INTEGER NOT NULL DEFAULT 0,
      description TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE sections (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      class_id INTEGER NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      capacity INTEGER,
      room TEXT,
      created_at TEXT NOT NULL,
      UNIQUE(class_id, name)
    )
    ''',
    '''
    CREATE TABLE subjects (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      code TEXT,
      class_id INTEGER REFERENCES classes(id) ON DELETE SET NULL,
      is_elective INTEGER NOT NULL DEFAULT 0,
      full_mark REAL NOT NULL DEFAULT 100,
      pass_mark REAL NOT NULL DEFAULT 33,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_subjects_class ON subjects(class_id)',
    '''
    CREATE TABLE guardians (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      full_name TEXT NOT NULL,
      relation TEXT,
      phone TEXT,
      alt_phone TEXT,
      email TEXT,
      occupation TEXT,
      address TEXT,
      national_id TEXT,
      is_emergency INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_guardians_phone ON guardians(phone)',
    '''
    CREATE TABLE students (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_uid TEXT NOT NULL UNIQUE,
      admission_no TEXT NOT NULL UNIQUE,
      full_name TEXT NOT NULL,
      full_name_bn TEXT,
      gender TEXT,
      dob TEXT,
      blood_group TEXT,
      religion TEXT,
      phone TEXT,
      email TEXT,
      address TEXT,
      photo_path TEXT,
      admission_date TEXT,
      status TEXT NOT NULL DEFAULT 'active',
      current_class_id INTEGER REFERENCES classes(id) ON DELETE SET NULL,
      current_section_id INTEGER REFERENCES sections(id) ON DELETE SET NULL,
      previous_school TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_students_name ON students(full_name)',
    'CREATE INDEX idx_students_status ON students(status)',
    '''
    CREATE TABLE student_guardians (
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      guardian_id INTEGER NOT NULL REFERENCES guardians(id) ON DELETE CASCADE,
      relationship TEXT,
      is_primary INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (student_id, guardian_id)
    )
    ''',
    '''
    CREATE TABLE enrollments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE RESTRICT,
      class_id INTEGER NOT NULL REFERENCES classes(id) ON DELETE RESTRICT,
      section_id INTEGER REFERENCES sections(id) ON DELETE SET NULL,
      roll_no INTEGER,
      status TEXT NOT NULL DEFAULT 'enrolled',
      enrolled_on TEXT NOT NULL,
      completed_on TEXT,
      remarks TEXT,
      UNIQUE(student_id, session_id)
    )
    ''',
    'CREATE INDEX idx_enrollments_section ON enrollments(session_id, class_id, section_id)',
    '''
    CREATE TABLE admission_applications (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      application_no TEXT NOT NULL UNIQUE,
      applicant_name TEXT NOT NULL,
      gender TEXT,
      dob TEXT,
      guardian_name TEXT,
      guardian_phone TEXT,
      guardian_email TEXT,
      address TEXT,
      previous_school TEXT,
      desired_class_id INTEGER REFERENCES classes(id) ON DELETE SET NULL,
      documents TEXT,
      applied_on TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending',
      decision_note TEXT,
      decided_on TEXT,
      decided_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      student_id INTEGER REFERENCES students(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_admissions_status ON admission_applications(status)',
    '''
    CREATE TABLE employees (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_code TEXT NOT NULL UNIQUE,
      full_name TEXT NOT NULL,
      designation TEXT NOT NULL,
      department TEXT,
      type TEXT NOT NULL DEFAULT 'teacher',
      employment_status TEXT NOT NULL DEFAULT 'active',
      joining_date TEXT,
      dob TEXT,
      gender TEXT,
      phone TEXT,
      email TEXT,
      address TEXT,
      qualification TEXT,
      basic_salary REAL NOT NULL DEFAULT 0,
      photo_path TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_employees_type ON employees(type)',
    '''
    CREATE TABLE employee_subjects (
      employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
      subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
      PRIMARY KEY (employee_id, subject_id)
    )
    ''',
    '''
    CREATE TABLE section_teachers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE CASCADE,
      section_id INTEGER NOT NULL REFERENCES sections(id) ON DELETE CASCADE,
      employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
      UNIQUE(session_id, section_id)
    )
    ''',
    '''
    CREATE TABLE student_attendance (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      date TEXT NOT NULL,
      status TEXT NOT NULL,
      remarks TEXT,
      marked_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(student_id, date)
    )
    ''',
    'CREATE INDEX idx_student_attendance_date ON student_attendance(date)',
    '''
    CREATE TABLE employee_attendance (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
      date TEXT NOT NULL,
      status TEXT NOT NULL,
      remarks TEXT,
      marked_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(employee_id, date)
    )
    ''',
    'CREATE INDEX idx_employee_attendance_date ON employee_attendance(date)',
    '''
    CREATE TABLE grading_systems (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      is_default INTEGER NOT NULL DEFAULT 0,
      description TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE grade_scales (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      system_id INTEGER NOT NULL REFERENCES grading_systems(id) ON DELETE CASCADE,
      grade TEXT NOT NULL,
      min_percent REAL NOT NULL,
      max_percent REAL NOT NULL,
      gpa REAL NOT NULL,
      remarks TEXT,
      sort_order INTEGER NOT NULL DEFAULT 0,
      UNIQUE(system_id, grade)
    )
    ''',
    '''
    CREATE TABLE exam_types (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      weight REAL NOT NULL DEFAULT 100
    )
    ''',
    '''
    CREATE TABLE examinations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      exam_type_id INTEGER REFERENCES exam_types(id) ON DELETE SET NULL,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE CASCADE,
      class_id INTEGER REFERENCES classes(id) ON DELETE SET NULL,
      start_date TEXT,
      end_date TEXT,
      grading_system_id INTEGER REFERENCES grading_systems(id) ON DELETE SET NULL,
      status TEXT NOT NULL DEFAULT 'scheduled',
      instructions TEXT,
      created_at TEXT NOT NULL,
      UNIQUE(name, session_id)
    )
    ''',
    '''
    CREATE TABLE exam_schedules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      exam_id INTEGER NOT NULL REFERENCES examinations(id) ON DELETE CASCADE,
      class_id INTEGER REFERENCES classes(id) ON DELETE SET NULL,
      subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE RESTRICT,
      exam_date TEXT,
      start_time TEXT,
      end_time TEXT,
      room TEXT,
      full_mark REAL NOT NULL DEFAULT 100,
      pass_mark REAL NOT NULL DEFAULT 33,
      UNIQUE(exam_id, subject_id)
    )
    ''',
    '''
    CREATE TABLE results (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      exam_id INTEGER NOT NULL REFERENCES examinations(id) ON DELETE CASCADE,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE RESTRICT,
      marks_obtained REAL NOT NULL DEFAULT 0,
      is_absent INTEGER NOT NULL DEFAULT 0,
      remarks TEXT,
      entered_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(exam_id, student_id, subject_id)
    )
    ''',
    'CREATE INDEX idx_results_student ON results(student_id, exam_id)',
    'CREATE INDEX idx_results_exam ON results(exam_id)',
    '''
    CREATE TABLE fee_categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      description TEXT,
      frequency TEXT NOT NULL DEFAULT 'monthly',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE fee_structures (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE CASCADE,
      class_id INTEGER NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
      fee_category_id INTEGER NOT NULL REFERENCES fee_categories(id) ON DELETE RESTRICT,
      amount REAL NOT NULL,
      due_day INTEGER NOT NULL DEFAULT 10,
      UNIQUE(session_id, class_id, fee_category_id)
    )
    ''',
    '''
    CREATE TABLE fee_invoices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      invoice_no TEXT NOT NULL UNIQUE,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE RESTRICT,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE RESTRICT,
      fee_category_id INTEGER REFERENCES fee_categories(id) ON DELETE SET NULL,
      fee_structure_id INTEGER REFERENCES fee_structures(id) ON DELETE SET NULL,
      title TEXT NOT NULL,
      period_label TEXT,
      amount REAL NOT NULL,
      discount REAL NOT NULL DEFAULT 0,
      fine REAL NOT NULL DEFAULT 0,
      paid_amount REAL NOT NULL DEFAULT 0,
      due_date TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'due',
      note TEXT,
      created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(student_id, fee_category_id, period_label)
    )
    ''',
    'CREATE INDEX idx_invoices_student ON fee_invoices(student_id)',
    'CREATE INDEX idx_invoices_status ON fee_invoices(status)',
    'CREATE INDEX idx_invoices_period ON fee_invoices(session_id, period_label)',
    '''
    CREATE TABLE fee_payments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      receipt_no TEXT NOT NULL UNIQUE,
      invoice_id INTEGER NOT NULL REFERENCES fee_invoices(id) ON DELETE RESTRICT,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE RESTRICT,
      amount REAL NOT NULL,
      method TEXT NOT NULL DEFAULT 'cash',
      paid_on TEXT NOT NULL,
      reference TEXT,
      note TEXT,
      received_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      is_reversed INTEGER NOT NULL DEFAULT 0,
      client_token TEXT UNIQUE,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_payments_invoice ON fee_payments(invoice_id)',
    'CREATE INDEX idx_payments_date ON fee_payments(paid_on)',
    '''
    CREATE TABLE fee_discounts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      fee_category_id INTEGER REFERENCES fee_categories(id) ON DELETE SET NULL,
      session_id INTEGER REFERENCES academic_sessions(id) ON DELETE SET NULL,
      discount_type TEXT NOT NULL DEFAULT 'percent',
      value REAL NOT NULL,
      reason TEXT,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE expense_categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      description TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE expenses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      expense_category_id INTEGER REFERENCES expense_categories(id) ON DELETE SET NULL,
      title TEXT NOT NULL,
      amount REAL NOT NULL,
      expense_date TEXT NOT NULL,
      payment_method TEXT NOT NULL DEFAULT 'cash',
      description TEXT,
      attachment_path TEXT,
      recorded_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_expenses_date ON expenses(expense_date)',
    '''
    CREATE TABLE salary_structures (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      employee_id INTEGER NOT NULL UNIQUE REFERENCES employees(id) ON DELETE CASCADE,
      basic REAL NOT NULL DEFAULT 0,
      house_allowance REAL NOT NULL DEFAULT 0,
      transport_allowance REAL NOT NULL DEFAULT 0,
      medical_allowance REAL NOT NULL DEFAULT 0,
      other_allowance REAL NOT NULL DEFAULT 0,
      tax_deduction REAL NOT NULL DEFAULT 0,
      provident_fund REAL NOT NULL DEFAULT 0,
      other_deduction REAL NOT NULL DEFAULT 0,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE payroll_runs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      period TEXT NOT NULL UNIQUE,
      status TEXT NOT NULL DEFAULT 'draft',
      note TEXT,
      created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE payroll_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      run_id INTEGER NOT NULL REFERENCES payroll_runs(id) ON DELETE CASCADE,
      employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
      basic REAL NOT NULL,
      allowances REAL NOT NULL DEFAULT 0,
      deductions REAL NOT NULL DEFAULT 0,
      bonus REAL NOT NULL DEFAULT 0,
      net_pay REAL NOT NULL,
      paid_on TEXT,
      status TEXT NOT NULL DEFAULT 'pending',
      UNIQUE(run_id, employee_id)
    )
    ''',
    '''
    CREATE TABLE timetable_slots (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id INTEGER NOT NULL REFERENCES academic_sessions(id) ON DELETE CASCADE,
      class_id INTEGER NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
      section_id INTEGER NOT NULL REFERENCES sections(id) ON DELETE CASCADE,
      day_of_week INTEGER NOT NULL,
      period_no INTEGER NOT NULL,
      start_time TEXT NOT NULL,
      end_time TEXT NOT NULL,
      subject_id INTEGER REFERENCES subjects(id) ON DELETE SET NULL,
      employee_id INTEGER REFERENCES employees(id) ON DELETE SET NULL,
      room TEXT,
      created_at TEXT NOT NULL,
      UNIQUE(session_id, section_id, day_of_week, period_no)
    )
    ''',
    'CREATE INDEX idx_timetable_teacher ON timetable_slots(session_id, day_of_week, period_no, employee_id)',
  ];

  static const List<String> v2 = <String>[
    '''
    CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE counters (
      key TEXT PRIMARY KEY,
      value INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE audit_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
      username TEXT,
      action TEXT NOT NULL,
      entity TEXT NOT NULL,
      entity_id TEXT,
      details TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_audit_created ON audit_logs(created_at)',
    '''
    CREATE TABLE notices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      body TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'general',
      audience TEXT NOT NULL DEFAULT 'all',
      publish_date TEXT NOT NULL,
      expiry_date TEXT,
      is_pinned INTEGER NOT NULL DEFAULT 0,
      created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE backups (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      file_name TEXT NOT NULL,
      file_path TEXT NOT NULL,
      size_bytes INTEGER NOT NULL,
      checksum TEXT NOT NULL,
      schema_version INTEGER NOT NULL,
      app_version TEXT NOT NULL,
      record_counts TEXT,
      note TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_backups_created ON backups(created_at)',
  ];

  /// Tables included in backup manifests, used for row counts and integrity
  /// reports. Order matters only for readability.
  static const List<String> backupTables = <String>[
    'roles',
    'users',
    'academic_sessions',
    'classes',
    'sections',
    'subjects',
    'guardians',
    'students',
    'student_guardians',
    'enrollments',
    'admission_applications',
    'employees',
    'employee_subjects',
    'section_teachers',
    'student_attendance',
    'employee_attendance',
    'grading_systems',
    'grade_scales',
    'exam_types',
    'examinations',
    'exam_schedules',
    'results',
    'fee_categories',
    'fee_structures',
    'fee_invoices',
    'fee_payments',
    'fee_discounts',
    'expense_categories',
    'expenses',
    'salary_structures',
    'payroll_runs',
    'payroll_items',
    'timetable_slots',
    'notices',
  ];
}
