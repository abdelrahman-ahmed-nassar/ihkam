import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// App information page including offline summary and data source
/// attributions (`المصادر وحقوق الاستخدام`).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: palette.paperBg,
        appBar: AppBar(
          backgroundColor: palette.paperBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: palette.ink),
          title: Text(
            'عن التطبيق',
            style: TextStyle(
              color: palette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _InfoCard(
              children: [
                Text(
                  'إحكام',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'تطبيق لمراجعة حفظ القرآن الكريم وتثبيته، يتيح قراءة المصحف، وتسجيل مواضع الإحكام على مستوى الكلمة، وتدوين التدبرات، واستعراض المتشابهات، والمراجعة عبر البطاقات والإحصائيات.',
                  style: TextStyle(
                    fontSize: 14,
                    color: palette.ink,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.offline_pin_outlined,
                      size: 18,
                      color: palette.accentGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'يعمل بالكامل دون اتصال بالإنترنت، وجميع بياناتك محفوظة محلياً على جهازك.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.accentGreen,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'المصادر وحقوق الاستخدام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const _SourceTile(
              title: 'المصحف الشريف وخطوط مجمع الملك فهد',
              subtitle: 'حزمة qcf_quran — نصوص القرآن الكريم وخطوط مصحف المدينة المنورة (QCF).',
            ),
            const SizedBox(height: 10),
            const _SourceTile(
              title: 'بيانات المتشابهات',
              subtitle:
                  '• Mutashabihat ul Quran وبيانات تشابه الآيات عبر المكتبة الشاملة للقرآن الكريم (QUL) من Tarteel AI:\nqul.tarteel.ai/resources/mutashabihat/mutashabihat-ul-quran\n'
                  '• بيانات متشابهات الحفاظ (مبنية على عمل القارئ إدريس العاصم رحمه الله) من إعداد Waqar Ahmed:\ngithub.com/Waqar144/Quran_Mutashabihat_Data',
            ),
            const SizedBox(height: 10),
            const _SourceTile(
              title: 'التفاسير',
              subtitle:
                  'التفاسير المعروضة متاحة مجانًا عبر Al Quran Cloud، ومنها التفسير الميسر الصادر عن مجمع الملك فهد لطباعة المصحف الشريف، وتفسير الطبري (جامع البيان) وغيره عبر واجهة Quran.com. تُنسب كل نسخة إلى مؤلفها كما يرد اسمها.',
            ),
            const SizedBox(height: 10),
            const _SourceTile(
              title: 'غريب القرآن',
              subtitle:
                  'كتاب «الميسر في غريب القرآن» عبر المكتبة الشاملة للقرآن الكريم (QUL) من Tarteel AI:\n'
                  'qul.tarteel.ai/resources/tafsir/519',
            ),
            const SizedBox(height: 10),
            const _SourceTile(
              title: 'التفصيل الموضوعي',
              subtitle:
                  'كتاب «التفسير الموضوعي للحافظ المتقن مع أسباب النزول وشرح المفردات» (دار غار حراء — دمشق)، عبر مستودع بيانات القرآن المفتوح:\n'
                  'github.com/meibassam/Quran-Data-JSON',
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
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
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
    final palette = AppColors.of(context);
    return _InfoCard(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.accentGreen,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 13,
            color: palette.ink,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
