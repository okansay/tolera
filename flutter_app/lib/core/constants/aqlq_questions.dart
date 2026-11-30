/// Mini-AQLQ — 15 questions, 1-7 scale (1=her zaman engelledi, 7=hiç engellemedi).
class AqlqQuestion {
  const AqlqQuestion({required this.text, required this.domain});
  final String text;
  final String domain; // symptom|activity|emotional|environmental
}

const aqlqQuestionsTr = <AqlqQuestion>[
  // Symptom (q1-q5)
  AqlqQuestion(text: 'Nefes darlığından ne kadar rahatsız oldunuz?', domain: 'symptom'),
  AqlqQuestion(text: 'Sabah uyandığınızda ne kadar rahatsızdınız?', domain: 'symptom'),
  AqlqQuestion(text: 'Aktivite sonrası ne kadar rahatsızdınız?', domain: 'symptom'),
  AqlqQuestion(text: 'Hırıltı ne kadar sorun oldu?', domain: 'symptom'),
  AqlqQuestion(text: 'Geceleri astım nedeniyle ne kadar uyku sorununuz oldu?', domain: 'symptom'),

  // Activity (q6-q8)
  AqlqQuestion(text: 'Astım nedeniyle aktiviteleriniz ne kadar kısıtlandı?', domain: 'activity'),
  AqlqQuestion(text: 'Ev işlerinde ne kadar sorun yaşadınız?', domain: 'activity'),
  AqlqQuestion(text: 'Sosyal aktiviteleriniz ne kadar etkilendi?', domain: 'activity'),

  // Emotional (q9-q11)
  AqlqQuestion(text: 'Astımınız konusunda ne kadar endişelendiniz?', domain: 'emotional'),
  AqlqQuestion(text: 'Bir sonraki atak korkusu ne kadardı?', domain: 'emotional'),
  AqlqQuestion(text: 'Kendinizi ne kadar kötü/depresif hissettiniz?', domain: 'emotional'),

  // Environmental (q12-q15)
  AqlqQuestion(text: 'Sigara dumanından ne kadar etkilendiniz?', domain: 'environmental'),
  AqlqQuestion(text: 'Tozdan ne kadar etkilendiniz?', domain: 'environmental'),
  AqlqQuestion(text: 'Hava koşullarından ne kadar etkilendiniz?', domain: 'environmental'),
  AqlqQuestion(text: 'Parfüm/deodorantan ne kadar etkilendiniz?', domain: 'environmental'),
];

const domainLabelsTr = {
  'symptom': 'Semptom',
  'activity': 'Aktivite',
  'emotional': 'Duygusal',
  'environmental': 'Çevre',
};
