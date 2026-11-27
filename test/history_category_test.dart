import 'package:agro_advisor/features/occurrence/domain/diagnosis_model.dart';
import 'package:flutter_test/flutter_test.dart';

DiagnosisModel _diagnosis(
  String name, {
  DiagnosisCategory? category,
  List<String> issues = const [],
  String description = '',
}) => DiagnosisModel(
  pestName: name,
  riskLevel: 'baixo',
  description: description,
  recommendation: 'Verificar o solo',
  confidenceScore: 0.9,
  detectedIssues: issues,
  analyzedAt: DateTime(2026),
  category: category,
);

void main() {
  test('classifica diagnósticos antigos pelas evidências disponíveis', () {
    expect(
      _diagnosis('Ferrugem asiática').historyCategory,
      DiagnosisCategory.disease,
    );
    expect(_diagnosis('Ácaro-rajado').historyCategory, DiagnosisCategory.pest);
    expect(
      _diagnosis(
        'Clorose',
        issues: ['Deficiência de nitrogênio'],
      ).historyCategory,
      DiagnosisCategory.soil,
    );
    expect(
      _diagnosis(
        'Lesões foliares',
        description: 'Infecção por fungo',
      ).historyCategory,
      DiagnosisCategory.disease,
    );
  });

  test('mantém casos saudáveis ou sem evidência de categoria em Todos', () {
    expect(
      _diagnosis(
        'Planta saudável',
        description: 'Sem deficiência nutricional',
      ).historyCategory,
      DiagnosisCategory.other,
    );
    expect(_diagnosis('Clorose').historyCategory, DiagnosisCategory.other);
  });

  test('preserva a categoria explícita ao gravar e ler o diagnóstico', () {
    final original = _diagnosis('Clorose', category: DiagnosisCategory.soil);
    final restored = DiagnosisModel.fromMap(original.toMap());
    expect(restored.historyCategory, DiagnosisCategory.soil);
    expect(_diagnosis('Clorose').toMap().containsKey('category'), isFalse);
  });
}
