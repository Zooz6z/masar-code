import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:printing/printing.dart';

import '../services/haptics_service.dart';
import '../services/lesson_pdf_service.dart';
import '../theme/app_theme.dart';

/// In-app interactive viewer for the Masar Code & ECPC 2027 Comprehensive PDF Guide,
/// styled identically to the iOS 27 Optical Liquid Glass PDF with VS Code Dark code windows
/// and one-tap copy for every C++ template.
class PdfGuideScreen extends StatelessWidget {
  final Color accent;
  final bool isDark;
  final VoidCallback? onAskAiFromGuide;

  const PdfGuideScreen({
    super.key,
    required this.accent,
    required this.isDark,
    this.onAskAiFromGuide,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AmbientTrackBackdrop(
            accent: accent,
            secondary: const Color(0xFF0284C7),
            isDark: isDark,
          ),
          SafeArea(
            child: Column(
              children: [
                // Top Glass Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          Haptics.tap();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.white.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : Colors.white,
                            ),
                          ),
                          child: Icon(
                            CupertinoIcons.chevron_forward,
                            size: 18,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bidiSafe('دليل مسار كود الشامل (PDF)'),
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                            Text(
                              bidiSafe('ECPC 2027 • C++20 • Big-O • STL • DP'),
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          Haptics.medium();
                          try {
                            final bytes = await LessonPdfService
                                .loadComprehensiveGuideBytes();
                            await Printing.sharePdf(
                              bytes: bytes,
                              filename: 'Masar_Code_ECPC_2027_Guide.pdf',
                            );
                          } catch (_) {}
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [accent, const Color(0xFF0284C7)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.share,
                                  size: 13.5, color: Colors.white),
                              SizedBox(width: 5),
                              Text(
                                'حفظ PDF',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable PDF Guide Content
                Expanded(
                  child: ListView(
                    physics: AppTheme.smoothPhysics,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    children: [
                      // Hero Banner matching PDF Page 1
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              Color(0xFF065F46),
                              Color(0xFF059669),
                              Color(0xFF0284C7),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF059669)
                                  .withValues(alpha: 0.25),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                bidiSafe(
                                    'دليل مسار كود الرسمي • iOS 27 Liquid Glass'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              bidiSafe(
                                  'خارطة الطريق الشاملة لمسابقة ECPC 2027 والبرمجة التنافسية'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              bidiSafe(
                                  'مرجع عملي مرتب من المرحلة #0 حتى التأهل لنهائيات ECPC / ACPC / ICPC بلغة C++20 وشيت أسيوط وخوارزميات Codeforces.'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 12.5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: const [
                                _MiniStat(val: '28 أسبوع', lbl: 'من الصفر'),
                                SizedBox(width: 8),
                                _MiniStat(val: '6 مراحل', lbl: '#0 إلى #5'),
                                SizedBox(width: 8),
                                _MiniStat(val: '18 مسار', lbl: 'في التطبيق'),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      _SectionHeader(
                        title: '1. المرحلة #0: تعريف ECPC / ACPC / ICPC',
                        color: const Color(0xFF059669),
                      ),
                      GlassSurface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bidiSafe(
                                  'كل فريق يتكون من 3 طلاب وجهاز كمبيوتر واحد لمدة 5 ساعات لحل 10 إلى 15 مسألة خوارزمية.'),
                              style: TextStyle(
                                  fontSize: 13.5, color: fg, height: 1.55),
                            ),
                            const SizedBox(height: 10),
                            _InfoRow(
                                label: 'ECPC',
                                desc:
                                    'المسابقة المصرية للجامعات — المستوى المطلوب Pupil / Specialist (1200-1500)',
                                color: const Color(0xFF059669)),
                            _InfoRow(
                                label: 'ACPC',
                                desc:
                                    'الإقليمية العربية والأفريقية — المستوى المطلوب Expert (1600-1850)',
                                color: const Color(0xFF0284C7)),
                            _InfoRow(
                                label: 'ICPC',
                                desc:
                                    'النهائيات العالمية للجامعات — المستوى المطلوب Candidate Master+ (1900+)',
                                color: const Color(0xFF4F46E5)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      _VsCodeBlock(
                        fileName: 'ecpc_template.cpp — C++20 Fast I/O',
                        code: '''#include <bits/stdc++.h>
using namespace std;
using ll = long long;

void solve() {
    int n;
    cin >> n;
    vector<ll> a(n);
    for (auto &x : a) cin >> x;
    sort(a.begin(), a.end());
    cout << a.back() - a.front() << '\\n';
}

int main() {
    ios::sync_with_stdio(false);
    cin.tie(nullptr);
    int t = 1;
    cin >> t;
    while (t--) solve();
    return 0;
}''',
                      ),

                      const SizedBox(height: 16),
                      _SectionHeader(
                        title: '2. جدول التعقيد الزمني (Big-O) ومكتبة STL',
                        color: const Color(0xFF0284C7),
                      ),
                      GlassSurface(
                        child: Column(
                          children: [
                            _InfoRow(
                                label: 'N <= 20',
                                desc: 'O(2^N) أو O(N!) — Backtracking / Bitmask DP',
                                color: const Color(0xFF059669)),
                            _InfoRow(
                                label: 'N <= 5,000',
                                desc: 'O(N^2) — حلقتان متداخلتان / 2D DP',
                                color: const Color(0xFF0284C7)),
                            _InfoRow(
                                label: 'N <= 2e5',
                                desc: 'O(N log N) — Sorting / Binary Search / STL / Dijkstra',
                                color: const Color(0xFF4F46E5)),
                            _InfoRow(
                                label: 'N <= 1e6',
                                desc: 'O(N) — Two Pointers / Prefix Sums / BFS & DFS',
                                color: const Color(0xFFD97706)),
                            _InfoRow(
                                label: 'N <= 1e18',
                                desc: 'O(log N) أو O(1) — Math / Fast Power / Binary Search',
                                color: const Color(0xFFE11D48)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      _VsCodeBlock(
                        fileName: 'stl_essentials.cpp — C++20',
                        code: '''vector<int> v = {5, 1, 4, 2};
sort(v.begin(), v.end());                       // O(N log N)
int pos = lower_bound(v.begin(), v.end(), 4) - v.begin();

map<string, int> freq;                          // O(log N)
freq["ecpc"]++;

set<int> s = {10, 20, 30};                      // Unique & sorted
priority_queue<int, vector<int>, greater<int>> minHeap;''',
                      ),

                      const SizedBox(height: 16),
                      _SectionHeader(
                        title: '3. البحث الثنائي والجراف (Binary Search & BFS)',
                        color: const Color(0xFF4F46E5),
                      ),
                      _VsCodeBlock(
                        fileName: 'binary_search_and_bfs.cpp — C++20',
                        code: '''// 1. Binary Search on Answer
ll lo = 0, hi = 1e12, ans = hi;
while (lo <= hi) {
    ll mid = lo + (hi - lo) / 2;
    if (canAchieve(mid)) { ans = mid; hi = mid - 1; }
    else { lo = mid + 1; }
}

// 2. BFS Shortest Path — O(V + E)
vector<int> dist(n + 1, -1);
queue<int> q;
dist[start] = 0; q.push(start);
while (!q.empty()) {
    int u = q.front(); q.pop();
    for (int v : adj[u]) {
        if (dist[v] == -1) {
            dist[v] = dist[u] + 1;
            q.push(v);
        }
    }
}''',
                      ),

                      const SizedBox(height: 16),
                      _SectionHeader(
                        title: '4. البرمجة الديناميكية (DP) وتكتيك يوم المسابقة',
                        color: const Color(0xFFD97706),
                      ),
                      _VsCodeBlock(
                        fileName: 'knapsack_dp.cpp — C++20',
                        code: '''// 0/1 Knapsack — O(N * W) time, O(W) memory
vector<ll> dp(W + 1, 0);
for (int i = 0; i < n; ++i) {
    for (int w = W; w >= weight[i]; --w) {
        dp[w] = max(dp[w], dp[w - weight[i]] + value[i]);
    }
}
cout << dp[W] << '\\n';''',
                      ),
                      const SizedBox(height: 10),
                      GlassSurface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تكتيك الـ 5 ساعات يوم ECPC:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              bidiSafe(
                                  '1) أول 15 دقيقة: وزّع المسائل واكتشف أسهل مسألتين فورًا.\n'
                                  '2) الساعة 1 إلى 3: واحد يكتب كود مضمون والاتنين يحضروا الحل على الورق.\n'
                                  '3) قاعدة الـ 20 دقيقة: لو مسألة وقفت 20 دقيقة بدون تقدم، اطبع الكود وسلّم الجهاز لزميلك.'),
                              style: TextStyle(
                                  fontSize: 13, color: muted, height: 1.6),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      GlassSurface(
                        child: Column(
                          children: [
                            Text(
                              'مسار كود • إعداد م. زياد صابر',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bidiSafe('Masar Code • Cintra • By Eng. Zeyad Saber'),
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String val;
  final String lbl;

  const _MiniStat({required this.val, required this.lbl});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              val,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
            Text(
              lbl,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _SectionHeader({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border(
          right: BorderSide(color: color, width: 4),
        ),
      ),
      child: Text(
        bidiSafe(title),
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String desc;
  final Color color;

  const _InfoRow({
    required this.label,
    required this.desc,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              bidiSafe(desc),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: isDark
                    ? const Color(0xFFE2E8F0)
                    : const Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VsCodeBlock extends StatelessWidget {
  final String fileName;
  final String code;

  const _VsCodeBlock({required this.fileName, required this.code});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF1E293B)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: const Color(0xFF1E293B),
              child: Row(
                children: [
                  const _MacDot(Color(0xFFEF4444)),
                  const SizedBox(width: 6),
                  const _MacDot(Color(0xFFF59E0B)),
                  const SizedBox(width: 6),
                  const _MacDot(Color(0xFF10B981)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.codeStyle(
                        fontSize: 11,
                        color: const Color(0xFFCBD5E1),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Haptics.light();
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ قالب الكود بنجاح'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.doc_on_doc,
                              size: 12, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'نسخ',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(14),
              child: SelectableText(
                code,
                style: AppTheme.codeStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MacDot extends StatelessWidget {
  final Color color;
  const _MacDot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
