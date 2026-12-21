# 03 — تحليل المعمارية الحالية وخريطة التبعيات (Gate 2)

**تاريخ التحليل:** 2026-12-17

## خريطة التبعيات الحالية قبل التعديل

```text
MushafReaderScreen
  ├─▶ AyahDetailsSheet
  │     ├─▶ Tab 0 (التفسير): DynamicTafsirPacksSection ──▶ QuranTafsirManagerService ──▶ QuranTafsirPackFetcher
  │     └─▶ Tab 4 (الإعراب): AyahIrabTab
  │           ├─▶ Mode 0: AyahSyntaxTreeView ──▶ QuranSyntaxTreeStore.getAyahSyntaxNodes()
  │           │                                        └─▶ [اقتران صلب] QuranLinguisticStore.getAyahAnalyses()
  │           └─▶ Mode 1: تفصيل الكلمات (من نفس قائمة العقد)
  └─▶ MushafToolsSidebar / MushafSettingsSheet
        └─▶ [لا توجد شاشة مستقلة للمصادر العلمية والتراخيص حالياً]
```

## نقاط الضعف المعمارية المستهدفة بأقل تعديل ممكن
1. **`QuranSyntaxTreeStore.getAyahSyntaxNodes()`** يعتمد اعتماداً صلباً على `QuranLinguisticStore.getAyahAnalyses()` — إذا تعذر تحميل الصرف تعود القائمة فارغة رغم وجود بيانات `quran_syntax_tree.tsv.gz`!
2. **`AyahIrabTab`** يعرض وضعين فقط (`شجرة الإعراب التفاعلية` و`إعراب الكلمات التفصيلي`) ولا يربط بكتب الإعراب التراثية الموجودة في `QuranTafsirManagerService`.
3. **غياب شاشة «المصادر العلمية والتراخيص»** في إعدادات المصحف والقائمة الجانبية لتوثيق `Quranpedia.net`, `KFGQPC`, `QAC`, `NoorBayan`, `Tilawa`, `cpfair/quran-align`.
