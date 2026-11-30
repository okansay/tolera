/// ACT — 5 soru, her seçenek 1-5 puan, toplam 5-25.
/// Mirror of `design-handoff/project/src/scoring.jsx` `ACT_QUESTIONS`.
class ActQuestion {
  const ActQuestion({required this.q, required this.options});
  final String q;
  final List<String> options;
}

const actQuestionsTr = <ActQuestion>[
  ActQuestion(
    q: 'Son 4 haftada astımınız işte, okulda ya da evde aktivitelerinizi ne sıklıkta engelledi?',
    options: ['Her zaman', 'Çoğu zaman', 'Bazen', 'Nadiren', 'Hiç'],
  ),
  ActQuestion(
    q: 'Son 4 haftada ne sıklıkta nefes darlığı yaşadınız?',
    options: ['Günde 1+ kez', 'Günde 1', 'Haftada 3-6', 'Haftada 1-2', 'Hiç'],
  ),
  ActQuestion(
    q: 'Astım belirtileriniz (hırıltı, öksürük, göğüs sıkışması) nedeniyle gece kaç kez uyandınız?',
    options: ['Haftada 4+ gece', 'Haftada 2-3', 'Haftada 1', '1-2 kez', 'Hiç'],
  ),
  ActQuestion(
    q: 'Acil/kurtarıcı inhaler kullanım sıklığınız?',
    options: ['Günde 3+', 'Günde 1-2', 'Haftada 2-3', '≤ Haftada 1', 'Hiç'],
  ),
  ActQuestion(
    q: 'Son 4 haftada astım kontrolünüzü nasıl değerlendirirsiniz?',
    options: [
      'Hiç kontrolde değil',
      'Az kontrolde',
      'Biraz kontrolde',
      'İyi kontrolde',
      'Tamamen kontrolde',
    ],
  ),
];
