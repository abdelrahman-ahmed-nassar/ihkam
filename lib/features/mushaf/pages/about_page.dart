import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// App information page including offline summary and data source
/// attributions (`المصادر وحقوق الاستخدام`).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.paperBg,
        appBar: AppBar(
          backgroundColor: AppColors.paperBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: const IconThemeData(color: AppColors.ink),
          title: const Text(
            'عن التطبيق',
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: const [
            _InfoCard(
              children: [
                Text(
                  'إحكام',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'تطبيق لمراجعة حفظ القرآن الكريم وتثبيته، يتيح قراءة المصحف، وتسجيل مواضع الإحكام على مستوى الكلمة، وتدوين التدبرات، واستعراض المتشابهات، والمراجعة عبر البطاقات والإحصائيات.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.ink,
                    height: 1.6,
                  ),
                ),
                SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.offline_pin_outlined,
                      size: 18,
                      color: AppColors.accentGreen,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'يعمل بالكامل دون اتصال بالإنترنت، وجميع بياناتك محفوظة محلياً على جهازك.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentGreen,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 20),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'المصادر وحقوق الاستخدام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
            SizedBox(height: 10),
            _SourceTile(
              title: 'المصحف الشريف وخطوط مجمع الملك فهد',
              subtitle: 'حزمة qcf_quran — نصوص القرآن الكريم وخطوط مصحف المدينة المنورة (QCF).',
            ),
            SizedBox(height: 10),
            _SourceTile(
              title: 'بيانات المتشابهات',
              subtitle:
                  'Mutashabihat ul Quran عبر المكتبة الشاملة للقرآن الكريم (QUL) من Tarteel AI:\nqul.tarteel.ai/resources/mutashabihat/mutashabihat-ul-quran',
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final List<Widget> children;

  const _InfoCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SourceTile({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.accentGreen,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.ink,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
