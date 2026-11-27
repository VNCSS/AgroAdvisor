import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/diagnosis_service.dart';
import '../../../occurrence/data/occurrence_repository.dart';
import '../../../occurrence/domain/diagnosis_model.dart';
import '../../../occurrence/domain/occurrence_model.dart';
import '../../../occurrence/presentation/screens/diagnosis_screen.dart';
import '../../../occurrence/presentation/screens/occurrence_screen.dart';

/// Histórico de diagnósticos do produtor.
/// Filtra apenas as ocorrências do próprio usuário, ordenadas por data.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _repo = OccurrenceRepository();
  Stream<List<OccurrenceModel>>? _occurrences;
  String? _userId;
  DiagnosisCategory? _selectedCategory;

  static const _filters = [
    ('Todos', null),
    ('Doenças', DiagnosisCategory.disease),
    ('Pragas', DiagnosisCategory.pest),
    ('Solo', DiagnosisCategory.soil),
  ];

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthService>().currentUser?.uid ?? '';
    if (_userId != userId) {
      _userId = userId;
      _occurrences = _repo.watchByUser(userId);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              MediaQuery.of(context).padding.top + AppSpacing.md,
              AppSpacing.screenH,
              AppSpacing.md,
            ),
            child: Text('Histórico', style: AppTextStyles.headlineLarge),
          ),

          // ── Filtros ──────────────────────────────────────────────────────
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (_, i) {
                final (label, category) = _filters[i];
                final selected = _selectedCategory == category;
                return FilterChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _selectedCategory = category),
                  selectedColor: AppColors.primaryContainer,
                  backgroundColor: AppColors.surface,
                  labelStyle: AppTextStyles.labelMedium.copyWith(
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.primary : AppColors.border,
                  ),
                  showCheckmark: false,
                );
              },
            ),
          ),

          const SizedBox(height: AppSpacing.sm),

          // ── Lista ────────────────────────────────────────────────────────
          Expanded(
            child: StreamBuilder<List<OccurrenceModel>>(
              stream: _occurrences,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.screenH),
                      child: Text(
                        'Erro ao carregar histórico:\n${snapshot.error}',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final mine = snapshot.data ?? [];

                if (mine.isEmpty) {
                  return EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Nenhum diagnóstico ainda',
                    subtitle:
                        'Tire uma foto de uma planta para receber\num diagnóstico da IA.',
                    actionLabel: 'Diagnosticar agora',
                    onAction: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const OccurrenceScreen())),
                  );
                }

                final category = _selectedCategory;
                final visible = category == null
                    ? mine
                    : mine.where((o) => o.diagnosis?.historyCategory == category).toList();
                if (visible.isEmpty) {
                  return const EmptyState(
                    icon: Icons.filter_list_off_rounded,
                    title: 'Nenhum diagnóstico nesta categoria',
                    subtitle: 'Selecione outro filtro para ver seus registros.',
                  );
                }

                final diagnosed = visible.where((o) => o.diagnosis != null).toList();
                final pending = visible.where((o) => o.diagnosis == null).toList();
                final critical = diagnosed
                    .where((o) => o.diagnosis?.riskLevel.toLowerCase() == 'alto')
                    .length;

                return ListView(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
                  children: [
                    const SizedBox(height: AppSpacing.sm),

                    // ── Resumo do período ──────────────────────────────────
                    _StatsCard(
                      total: visible.length,
                      critical: critical,
                      diagnosed: diagnosed.length,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (diagnosed.isNotEmpty) ...[
                      _SectionLabel('DIAGNOSTICADAS'),
                      const SizedBox(height: AppSpacing.sm),
                      ...diagnosed.map((o) => _HistoryItem(key: ValueKey(o.id), occurrence: o)),
                    ],

                    if (pending.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SectionLabel('AGUARDANDO ANÁLISE'),
                      const SizedBox(height: AppSpacing.sm),
                      ...pending.map((o) => _HistoryItem(key: ValueKey(o.id), occurrence: o)),
                    ],

                    const SizedBox(height: 100),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Widgets internos ──────────────────────────────────────────────────────────

class _StatsCard extends StatelessWidget {
  final int total;
  final int critical;
  final int diagnosed;
  const _StatsCard({required this.total, required this.critical, required this.diagnosed});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        children: [
          _Stat(value: '$total', label: 'Diagnósticos', color: AppColors.textPrimary),
          _VDivider(),
          _Stat(value: '$critical', label: 'Críticos', color: AppColors.riskHigh),
          _VDivider(),
          _Stat(value: '$diagnosed', label: 'Analisados', color: AppColors.primary),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _Stat({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppTextStyles.headlineMedium.copyWith(color: color)),
          Text(label,
              style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 36, color: AppColors.border);
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTextStyles.labelSmall
          .copyWith(color: AppColors.textHint, letterSpacing: 0.8),
    );
  }
}

class _HistoryItem extends StatefulWidget {
  final OccurrenceModel occurrence;
  const _HistoryItem({super.key, required this.occurrence});

  @override
  State<_HistoryItem> createState() => _HistoryItemState();
}

class _HistoryItemState extends State<_HistoryItem> {
  final _repo = OccurrenceRepository();
  bool _analyzing = false;

  Future<void> _analyzeWithAI() async {
    setState(() => _analyzing = true);
    String? err;
    try {
      final result = await context.read<DiagnosisService>().analyzeAndSave(
            widget.occurrence.id,
            widget.occurrence.imageBase64,
            onError: (e) => err = e,
          );
      if (!mounted) return;
      if (result == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err ?? 'Erro desconhecido na análise.'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 10),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<bool> _confirmDelete() async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Excluir ocorrência?'),
            content: const Text(
              'Esta ação é permanente e não pode ser desfeita.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _delete() async {
    try {
      await _repo.delete(widget.occurrence.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ocorrência excluída.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Falha ao excluir. Tente novamente.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _iconFallback(Color bg, Color color, bool hasD) {
    return Container(
      width: 56,
      height: 56,
      color: bg,
      child: Icon(
        hasD ? Icons.eco_rounded : Icons.hourglass_empty_rounded,
        color: color,
        size: 26,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.occurrence;
    final d = o.diagnosis;
    final hasD = d != null;

    final (iconColor, iconBg) = switch (d?.riskLevel.toLowerCase()) {
      'alto'             => (AppColors.riskHigh,   AppColors.riskHighContainer),
      'médio' || 'medio' => (AppColors.riskMedium, AppColors.riskMediumContainer),
      'baixo'            => (AppColors.riskLow,    AppColors.riskLowContainer),
      _                  => (AppColors.textHint,   AppColors.surfaceVariant),
    };

    return Dismissible(
      key: ValueKey(o.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(),
      onDismissed: (_) => _delete(),
      background: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
      ),
      child: GestureDetector(
        onTap: hasD
            ? () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => DiagnosisScreen(diagnosis: d)))
            : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Row(
            children: [
              // Thumbnail da imagem ou ícone fallback
              GestureDetector(
                onTap: o.imageBase64.isNotEmpty
                    ? () {
                        // Impede que o tap propague para o GestureDetector do card
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _FullScreenImageScreen(
                              imageBase64: o.imageBase64,
                              heroTag: o.id,
                            ),
                          ),
                        );
                      }
                    : null,
                child: Hero(
                  tag: o.id,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: o.imageBase64.isNotEmpty
                        ? Image.memory(
                            base64Decode(o.imageBase64),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _iconFallback(iconBg, iconColor, hasD),
                          )
                        : _iconFallback(iconBg, iconColor, hasD),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),

              // Informações
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d?.pestName ?? 'Aguardando análise...',
                      style: AppTextStyles.titleSmall
                          .copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormatter.format(o.timestamp),
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),

              if (hasD) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${(d.confidenceScore * 100).toStringAsFixed(0)}%',
                      style: AppTextStyles.titleSmall
                          .copyWith(color: iconColor, fontWeight: FontWeight.w700),
                    ),
                    Text('confiança',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: AppColors.textHint)),
                  ],
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 20),
              ] else if (_analyzing) ...[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ] else ...[
                GestureDetector(
                  onTap: _analyzeWithAI,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_fix_high_rounded,
                            size: 13, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Analisar com IA',
                          style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenImageScreen extends StatelessWidget {
  final String imageBase64;
  final String heroTag;

  const _FullScreenImageScreen({
    required this.imageBase64,
    required this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final imageBytes = base64Decode(imageBase64);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: Hero(
          tag: heroTag,
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.0,
            child: Image.memory(imageBytes, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}
