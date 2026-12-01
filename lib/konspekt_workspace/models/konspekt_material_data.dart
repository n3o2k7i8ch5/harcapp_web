import 'package:flutter/cupertino.dart';
import 'package:harcapp_core/harcthought/konspekts/konspekt.dart';

class KonspektMaterialData extends BaseKonspektMaterial{
  final TextEditingController nameController;
  final TextEditingController? commentController;
  final TextEditingController? additionalPreparationController;
  final TextEditingController? attachmentNameController;
  final TextEditingController? amountController;
  KonspektMaterialAmountUnit amountUnit;

  KonspektMaterialData({
    required this.nameController,
    this.commentController,
    this.additionalPreparationController,
    this.attachmentNameController,
    this.amountController,
    this.amountUnit = KonspektMaterialAmountUnit.pieces,
  });
  
  static KonspektMaterialData empty() => KonspektMaterialData(
      nameController: TextEditingController(),
      commentController: TextEditingController(),
      additionalPreparationController: TextEditingController(),
      attachmentNameController: TextEditingController(),
      amountController: TextEditingController(),
  );

  String get name => nameController.text;
  String? get comment => _textOrNull(commentController);
  String? get additionalPreparation => _textOrNull(additionalPreparationController);
  String? get attachmentName => _textOrNull(attachmentNameController);
  int? get amount => _intOrNull(amountController);

  KonspektMaterial toKonspektMaterial() => KonspektMaterial(
    amount: amount,
    amountUnit: amountUnit,
    name: name,
    comment: comment,
    attachmentName: attachmentName,
    additionalPreparation: additionalPreparation,
  );

  static String? _textOrNull(TextEditingController? c){
    final t = c?.text.trim() ?? '';
    return t.isEmpty ? null : t;
    }

  static int? _intOrNull(TextEditingController? c){
    try{
      final t = c?.text.trim() ?? '';
      if(t.isEmpty) return null;
      return int.parse(t);
    }catch(_){
      return null;
    }
  }


  static KonspektMaterialData fromJsonMap(Map<String, dynamic> map){
    final (amount, amountUnit) = BaseKonspektMaterial.amountFromJsonMap(map);
    return KonspektMaterialData(
      nameController: TextEditingController(text: map['name']),
      commentController: TextEditingController(text: map['comment']),
      additionalPreparationController: TextEditingController(text: map['additionalPreparation']),
      attachmentNameController: TextEditingController(text: map['attachmentName']),
      // Pusty tekst zamiast 'null' — UI samo wstawi domyślne 1.
      amountController: TextEditingController(text: amount?.toString() ?? ''),
      amountUnit: amountUnit,
    );
  }

  static KonspektMaterialData fromKonspektMaterial(KonspektMaterial m) => KonspektMaterialData(
    nameController: TextEditingController(text: m.name),
    commentController: TextEditingController(text: m.comment),
    additionalPreparationController: TextEditingController(text: m.additionalPreparation),
    attachmentNameController: TextEditingController(text: m.attachmentName),
    amountController: TextEditingController(text: m.amount?.toString() ?? ''),
    amountUnit: m.amountUnit,
  );

}
