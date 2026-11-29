import 'package:flutter/material.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/app/theme/nord_signal_theme.dart';

/// Shared views: K-Pax receives space colors; X-Plm retains original values.
abstract final class KpaxViewColors {
  static Color get bgTop =>
      AppBrand.current.isXplm ? NordColors.bgTop : const Color(0xFF05080C);
  static Color get bgMid =>
      AppBrand.current.isXplm ? NordColors.bgMid : const Color(0xFF080D13);
  static Color get bgBottom =>
      AppBrand.current.isXplm ? NordColors.bgBottom : const Color(0xFF0B1119);
  static Color get surface =>
      AppBrand.current.isXplm ? NordColors.surface : const Color(0xFF0B1119);
  static Color get surfaceElevated => AppBrand.current.isXplm
      ? NordColors.surfaceElevated
      : const Color(0xFF101923);
  static Color get border =>
      AppBrand.current.isXplm ? NordColors.border : const Color(0xFF29343F);
  static Color get borderGlow =>
      AppBrand.current.isXplm ? NordColors.borderGlow : const Color(0xFF50717B);
  static Color get textPrimary => AppBrand.current.isXplm
      ? NordColors.textPrimary
      : const Color(0xFFF2F0E8);
  static Color get textSecondary => AppBrand.current.isXplm
      ? NordColors.textSecondary
      : const Color(0xFF969BA3);
  static Color get textMuted =>
      AppBrand.current.isXplm ? NordColors.textMuted : const Color(0xFF7E8A95);
  static Color get cyan =>
      AppBrand.current.isXplm ? NordColors.cyan : const Color(0xFF9CE7ED);
  static Color get cyanDim =>
      AppBrand.current.isXplm ? NordColors.cyanDim : const Color(0xFF6BAEB8);
  static Color get accent =>
      AppBrand.current.isXplm ? NordColors.accent : const Color(0xFF9CE7ED);
  static Color get accentDim =>
      AppBrand.current.isXplm ? NordColors.accentDim : const Color(0xFF304F56);
  static Color get connecting =>
      AppBrand.current.isXplm ? NordColors.connecting : const Color(0xFFC9C2A5);
  static Color get disconnectFill => AppBrand.current.isXplm
      ? NordColors.disconnectFill
      : const Color(0xFF101923);
  static Color get danger =>
      AppBrand.current.isXplm ? NordColors.danger : const Color(0xFFE7A0A0);
  static Color get lightBgTop =>
      AppBrand.current.isXplm ? NordColors.lightBgTop : NordColors.lightBgTop;
  static Color get lightBgBottom => AppBrand.current.isXplm
      ? NordColors.lightBgBottom
      : NordColors.lightBgBottom;
  static Color get lightSurface => AppBrand.current.isXplm
      ? NordColors.lightSurface
      : NordColors.lightSurface;
  static Color get lightSurfaceElevated => AppBrand.current.isXplm
      ? NordColors.lightSurfaceElevated
      : NordColors.lightSurfaceElevated;
  static Color get lightBorder =>
      AppBrand.current.isXplm ? NordColors.lightBorder : NordColors.lightBorder;
  static Color get lightTextPrimary => AppBrand.current.isXplm
      ? NordColors.lightTextPrimary
      : NordColors.lightTextPrimary;
  static Color get lightTextSecondary => AppBrand.current.isXplm
      ? NordColors.lightTextSecondary
      : NordColors.lightTextSecondary;
  static Color get lightTextMuted => AppBrand.current.isXplm
      ? NordColors.lightTextMuted
      : NordColors.lightTextMuted;
  static Color get lightDisconnectFill => AppBrand.current.isXplm
      ? NordColors.lightDisconnectFill
      : NordColors.lightDisconnectFill;
}
