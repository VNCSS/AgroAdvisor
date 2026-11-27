import 'package:cloud_firestore/cloud_firestore.dart';

enum DiagnosisCategory {
  disease,
  pest,
  soil,
  other;

  static DiagnosisCategory? fromValue(Object? value) => switch (value) {
    'disease' => disease,
    'pest' => pest,
    'soil' => soil,
    'other' => other,
    _ => null,
  };

  static final _diseaseTerms = RegExp(
    r'\b(doen[cç]as?|fung\w*|bacteri\w*|viros\w*|v[ií]rus|ferrug\w*|m[ií]ldio|o[ií]dio|antracnos\w*|cercospor\w*|requeima|podrid\w*|fit[oó]ftora)\b',
  );
  static final _pestTerms = RegExp(
    r'(?:^|\W)(pragas?|insetos?|lagartas?|pulg[oõ]es|pulg[aã]o|percevej\w*|[aá]caros?|tripes|moscas?|brocas?|besour\w*|cochonilh\w*|vaquinhas?|cigarrinh\w*|nemat[oó]id\w*)\b',
  );
  static final _soilTerms = RegExp(
    r'\b(solos?|defici[eê]ncias? nutricion\w*|defici[eê]ncia de (nitrog[eê]nio|f[oó]sforo|pot[aá]ssio|ferro|c[aá]lcio|magn[eé]sio|zinco|boro)|nutrientes?|salin\w*|encharc\w*|compacta[cç]\w*|estresse h[ií]drico)\b',
  );

  static DiagnosisCategory? _fromLegacyText(String text) {
    final normalized = text.toLowerCase();
    if (_diseaseTerms.hasMatch(normalized)) return disease;
    if (_pestTerms.hasMatch(normalized)) return pest;
    if (_soilTerms.hasMatch(normalized)) return soil;
    return null;
  }
}

class DiagnosisModel {
  final String pestName;
  final String riskLevel; // 'alto' | 'médio' | 'baixo'
  final String description;
  final String recommendation;
  final double confidenceScore; // 0.0 – 1.0
  final List<String> detectedIssues;
  final DateTime analyzedAt;
  final DiagnosisCategory? category;

  const DiagnosisModel({
    required this.pestName,
    required this.riskLevel,
    required this.description,
    required this.recommendation,
    required this.confidenceScore,
    required this.detectedIssues,
    required this.analyzedAt,
    this.category,
  });

  DiagnosisCategory get historyCategory {
    final stored = category;
    if (stored != null) return stored;
    if (isHealthy) return DiagnosisCategory.other;
    return DiagnosisCategory._fromLegacyText(pestName) ??
        DiagnosisCategory._fromLegacyText(detectedIssues.join(' ')) ??
        DiagnosisCategory._fromLegacyText(description) ??
        DiagnosisCategory.other;
  }

  Map<String, dynamic> toMap() => {
    'pestName': pestName,
    'riskLevel': riskLevel,
    'description': description,
    'recommendation': recommendation,
    'confidenceScore': confidenceScore,
    'detectedIssues': detectedIssues,
    'analyzedAt': Timestamp.fromDate(analyzedAt),
    if (category != null) 'category': category!.name,
  };

  /// Retorna true quando a IA não identificou nenhuma praga real.
  bool get isHealthy {
    final name = pestName.toLowerCase();
    final level = riskLevel.toLowerCase();
    if (name.contains('nenhum') ||
        name.contains('saudável') ||
        name.contains('sem praga') ||
        name.contains('healthy') ||
        name.contains('não identificad')) {
      return true;
    }
    return level != 'alto' &&
        level != 'médio' &&
        level != 'medio' &&
        level != 'baixo';
  }

  factory DiagnosisModel.fromMap(Map<String, dynamic> map) {
    final raw = map['analyzedAt'];
    final analyzedAt = raw is Timestamp ? raw.toDate() : DateTime.now();
    return DiagnosisModel(
      pestName: map['pestName'] ?? 'Não identificado',
      riskLevel: map['riskLevel'] ?? 'desconhecido',
      description: map['description'] ?? '',
      recommendation: map['recommendation'] ?? '',
      confidenceScore: (map['confidenceScore'] ?? 0.0).toDouble(),
      detectedIssues: List<String>.from(map['detectedIssues'] ?? []),
      analyzedAt: analyzedAt,
      category: DiagnosisCategory.fromValue(map['category']),
    );
  }
}
