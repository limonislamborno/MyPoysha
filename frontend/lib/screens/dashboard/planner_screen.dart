import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../providers/dashboard_provider.dart';
import '../../services/api_service.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/add_plan_sheet.dart';

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  void _openAddPlan(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddPlanSheet(),
    );
  }

  void _openEditPlan(BuildContext context, Map<String, dynamic> plan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddPlanSheet(initialPlan: plan),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(plansProvider);
    final lang = ref.watch(languageProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(AppTranslations.t('navPlanner', lang), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'Tiro Bangla')),
        ),
        Expanded(
          child: plansAsync.when(
            data: (plans) {
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
                children: [
                  // Action Card
                  GestureDetector(
                    onTap: () => _openAddPlan(context),
                    child: GlassContainer(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(LucideIcons.notebookPen, color: AppColors.deepText, size: 16),
                                  const SizedBox(width: 8),
                                  Text(AppTranslations.t('plannerTitle', lang), style: const TextStyle(color: AppColors.deepText, fontSize: 16, fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const Icon(LucideIcons.plusCircle, color: AppColors.gold, size: 20),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(AppTranslations.t('plannerSub', lang), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [AppColors.gold, Color(0xFFF0C563)]),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(color: AppColors.gold.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 6)),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(AppTranslations.t('savePlan', lang), style: const TextStyle(color: Color(0xFF3B1E00), fontSize: 14, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(AppTranslations.t('yourPlans', lang), style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),

                  if (plans.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: Text(AppTranslations.t('noPlans', lang), style: const TextStyle(color: Colors.white70, fontSize: 13))),
                    )
                  else
                    ...plans.map((plan) {
                      final planId = plan['id']?.toString() ?? '';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GestureDetector(
                          onTap: () => _openEditPlan(context, plan),
                          child: GlassContainer(
                            padding: const EdgeInsets.all(14),
                            borderRadius: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      UiUtils.formatDate(plan['planDate'] ?? '', lang, format: 'MMM d, yyyy'),
                                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 11.5),
                                    ),
                                    Row(
                                      children: [
                                        GestureDetector(
                                          onTap: () => _openEditPlan(context, plan),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4.0),
                                            child: Icon(LucideIcons.pencil, color: Colors.white70, size: 15),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        GestureDetector(
                                          onTap: () async {
                                            if (planId.isEmpty) return;
                                            final confirmed = await UiUtils.showConfirmDialog(
                                              context: context,
                                              title: lang == 'bn' ? 'পরিকল্পনা মুছুন' : 'Delete Plan',
                                              message: lang == 'bn' ? 'আপনি কি নিশ্চিত যে এই পরিকল্পনাটি মুছে ফেলতে চান?' : 'Are you sure you want to delete this plan?',
                                              subtitle: plan['text'] ?? '',
                                              icon: LucideIcons.trash2,
                                              iconColor: const Color(0xFFFF6F61),
                                              confirmText: AppTranslations.t('confirm', lang),
                                              cancelText: AppTranslations.t('cancel', lang),
                                              confirmColor: const Color(0xFFE53935),
                                            );
                                            if (confirmed != true) return;
                                            try {
                                              await ref.read(apiServiceProvider).deletePlan(planId);
                                              ref.invalidate(plansProvider);
                                              if (context.mounted) {
                                                UiUtils.showSuccessPopup(
                                                  context,
                                                  lang == 'bn' ? 'পরিকল্পনা মুছে ফেলা হয়েছে' : 'Plan deleted successfully',
                                                  icon: LucideIcons.trash2,
                                                  color: const Color(0xFFFF6F61),
                                                );
                                              }
                                            } catch (e) {
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                                  content: Text(lang == 'bn' ? 'মুছে ফেলতে ব্যর্থ হয়েছে' : 'Failed to delete plan'),
                                                ));
                                              }
                                            }
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(4.0),
                                            child: Icon(LucideIcons.trash2, color: Colors.white60, size: 15),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(plan['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.5)),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
            error: (err, stack) => Center(
              child: Text(
                AppTranslations.t('noPlans', lang),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
