import 'package:flutter/material.dart';
import 'package:harcapp_core/values/colors.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/values/common_color_data.dart';

/// The accent of the mobile app: the colour of its song book's default album
/// (all songs), the turquoise palette.
Color get _harcappAccent => CommonColorData.get(CommonColorData.turquoiseKey).avgColor;

class ColorPackGraphite extends ColorPack{

  const ColorPackGraphite();

  @override
  String get name => 'ColorPackGraphite';

  @override
  Color get accent => _harcappAccent;

  @override
  Color get iconEnabled => AppColors.iconEnab;

  @override
  Color get iconDisabled => AppColors.iconDisab;

  @override
  ColorPack? get darkEquivalent => const ColorPackGraphiteDark();

}

class ColorPackGraphiteDark extends ColorPackBlack {

  const ColorPackGraphiteDark();

  @override
  String get name => 'ColorPackGraphiteDark';

  @override
  Color get accent => _harcappAccent;

}