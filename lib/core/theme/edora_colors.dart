import 'package:flutter/material.dart';

/// Approved EDORA brand palette (Step 1 board §4) plus the neutral steps the
/// product UI (Step 2 board) builds on.
abstract final class EdoraColors {
  // --- Brand ---
  static const primary = Color(0xFF0F2858);
  static const secondary = Color(0xFF14B8A6);
  static const accent = Color(0xFF10B981);
  static const lightBg = Color(0xFFF8FAFC);
  static const darkBg = Color(0xFF1E293B);
  static const primaryText = Color(0xFF334155);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFCABA04);
  static const error = Color(0xFFDC2626);
  static const information = Color(0xFF0284C7);

  // --- Supporting neutrals (light) ---
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF1F5F9);
  static const border = Color(0xFFE2E8F0);
  static const mutedText = Color(0xFF64748B);
  static const heading = Color(0xFF0F172A);

  // --- Supporting neutrals (dark) ---
  static const darkSurface = Color(0xFF0F172A);
  static const darkSurfaceAlt = Color(0xFF1E293B);
  static const darkSurfaceRaised = Color(0xFF243449);
  static const darkBorder = Color(0xFF334155);
  static const darkMutedText = Color(0xFF94A3B8);

  // --- Sidebar (approved dark navy rail, both themes) ---
  static const sidebar = Color(0xFF0F2858);
  static const sidebarActive = Color(0xFF14B8A6);
  static const sidebarHover = Color(0xFF1B3A6B);
  static const sidebarText = Color(0xFFCBD5E1);

  // --- Chart / grid ---
  static const chartGrid = Color(0xFFE2E8F0);
  static const chartGridDark = Color(0xFF334155);
  static const chartSecondary = Color(0xFF60A5FA);
}

/// Semantic colour tokens so widgets never test [Brightness] themselves.
@immutable
class EdoraTokens extends ThemeExtension<EdoraTokens> {
  const EdoraTokens({
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.mutedText,
    required this.headingText,
    required this.tableHeader,
    required this.chartGrid,
    required this.sidebar,
    required this.sidebarHover,
    required this.sidebarText,
    required this.positive,
    required this.negative,
    required this.caution,
    required this.info,
  });

  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color mutedText;
  final Color headingText;
  final Color tableHeader;
  final Color chartGrid;
  final Color sidebar;
  final Color sidebarHover;
  final Color sidebarText;
  final Color positive;
  final Color negative;
  final Color caution;
  final Color info;

  static const light = EdoraTokens(
    surface: EdoraColors.surface,
    surfaceAlt: EdoraColors.surfaceAlt,
    border: EdoraColors.border,
    mutedText: EdoraColors.mutedText,
    headingText: EdoraColors.heading,
    tableHeader: Color(0xFFF1F5F9),
    chartGrid: EdoraColors.chartGrid,
    sidebar: EdoraColors.sidebar,
    sidebarHover: EdoraColors.sidebarHover,
    sidebarText: EdoraColors.sidebarText,
    positive: EdoraColors.success,
    negative: EdoraColors.error,
    caution: Color(0xFFB45309),
    info: EdoraColors.information,
  );

  static const dark = EdoraTokens(
    surface: EdoraColors.darkSurfaceAlt,
    surfaceAlt: EdoraColors.darkSurfaceRaised,
    border: EdoraColors.darkBorder,
    mutedText: EdoraColors.darkMutedText,
    headingText: Color(0xFFF8FAFC),
    tableHeader: Color(0xFF1B2A3F),
    chartGrid: EdoraColors.chartGridDark,
    sidebar: EdoraColors.darkSurface,
    sidebarHover: Color(0xFF1E3A5F),
    sidebarText: EdoraColors.darkMutedText,
    positive: Color(0xFF4ADE80),
    negative: Color(0xFFF87171),
    caution: Color(0xFFFBBF24),
    info: Color(0xFF38BDF8),
  );

  /// Status colour used by badges, KPI deltas and table pills.
  Color forStatus(String status) {
    switch (status) {
      case 'present':
      case 'paid':
      case 'active':
      case 'approved':
      case 'enrolled':
      case 'published':
      case 'confirmed':
        return positive;
      case 'absent':
      case 'error':
      case 'rejected':
      case 'cancelled':
      case 'terminated':
        return negative;
      case 'late':
      case 'partial':
      case 'pending':
      case 'on_leave':
      case 'draft':
        return caution;
      case 'leave':
      case 'due':
      case 'scheduled':
      case 'transferred':
      case 'ongoing':
        return info;
      default:
        return mutedText;
    }
  }

  @override
  EdoraTokens copyWith({
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? mutedText,
    Color? headingText,
    Color? tableHeader,
    Color? chartGrid,
    Color? sidebar,
    Color? sidebarHover,
    Color? sidebarText,
    Color? positive,
    Color? negative,
    Color? caution,
    Color? info,
  }) {
    return EdoraTokens(
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      mutedText: mutedText ?? this.mutedText,
      headingText: headingText ?? this.headingText,
      tableHeader: tableHeader ?? this.tableHeader,
      chartGrid: chartGrid ?? this.chartGrid,
      sidebar: sidebar ?? this.sidebar,
      sidebarHover: sidebarHover ?? this.sidebarHover,
      sidebarText: sidebarText ?? this.sidebarText,
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      caution: caution ?? this.caution,
      info: info ?? this.info,
    );
  }

  @override
  EdoraTokens lerp(ThemeExtension<EdoraTokens>? other, double t) {
    if (other is! EdoraTokens) return this;
    return EdoraTokens(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      headingText: Color.lerp(headingText, other.headingText, t)!,
      tableHeader: Color.lerp(tableHeader, other.tableHeader, t)!,
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      sidebarHover: Color.lerp(sidebarHover, other.sidebarHover, t)!,
      sidebarText: Color.lerp(sidebarText, other.sidebarText, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      caution: Color.lerp(caution, other.caution, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

extension EdoraTokensX on BuildContext {
  EdoraTokens get tokens => Theme.of(this).extension<EdoraTokens>() ?? EdoraTokens.light;
}
