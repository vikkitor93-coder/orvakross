/// Filters for crossword answers and clues.
/// Function words and vague clues flagged in the dataset quality report
/// are kept out of generated boards.
library;

const Set<String> icelandicFunctionWords = {
  'OG', 'EÐA', 'AÐ', 'Í', 'Á', 'UM', 'TIL', 'FRÁ', 'MEÐ', 'VIÐ', 'FYRIR',
  'EFTIR', 'HJÁ', 'ÁN', 'ÚR', 'AF', 'SEM', 'ER', 'VAR', 'ERU', 'VERA',
  'EKKI', 'EN', 'EF', 'ÞÓ', 'SVO', 'BARA', 'LÍKA', 'MJÖG', 'HÉR', 'ÞAR',
  'HVAR', 'HVER', 'HVAÐ', 'ÞETTA', 'ÞESSI', 'HANN', 'HÚN', 'ÞAÐ', 'ÞEIR',
  'ÞÆR', 'ÉG', 'ÞÚ', 'ÞIÐ', 'MINN', 'ÞINN', 'SINN', 'NEI', 'JÁ',
  'NÚ', 'ÞÁ', 'ÞVÍ', 'ÞEGAR', 'MEÐAN', 'ÁÐUR', 'SAMT', 'ALLT', 'ALLA',
  'ALLIR', 'ENGINN', 'NOKKUÐ', 'HINN', 'HITT', 'OKKAR', 'YKKAR', 'ÞEIRRA',
  'HVERNIG', 'HVENÆR', 'HVERS', 'VEGNA', 'ÞÓTT', 'EINS', 'ÞANGAÐ',
  'HINGAÐ', 'ÞAÐAN', 'HÉÐAN', 'SVONA', 'ÞANNIG', 'EKKERT', 'EITTHVAÐ',
  'NOKKUR', 'ALLUR', 'HVOR', 'HVORT', 'ANNAÐ', 'ANNAR', 'ANNARS', 'ELLA',
  'LÍTT', 'SENN', 'LOKS', 'ÆTÍÐ', 'ÁÐAN', 'ÚTI', 'UPPI', 'NIÐRI', 'INNI',
  'ÚT', 'INN', 'FRAM', 'AFTUR', 'HEIM', 'BURTU', 'BROTT', 'ÁFRAM',
  'ÁSAMT', 'AUK', 'GEGN', 'MILLI', 'MEÐAL', 'UNDIR', 'YFIR', 'INNAN',
  'UTAN', 'OFAN', 'NEÐAN', 'FRAMAN', 'AFTAN', 'HVE', 'HVÍ', 'SKO',
  'JÆJA', 'ANSI', 'NÓGU', 'ÍVIÐ', 'ÓKEI',
};

const Set<String> englishFunctionWords = {
  'THE', 'AND', 'FOR', 'BUT', 'NOT', 'ALL', 'ANY', 'ARE', 'WAS', 'WERE',
  'BEEN', 'BEING', 'HAVE', 'HAS', 'HAD', 'DOES', 'DID', 'CAN', 'MAY',
  'WHO', 'WHY', 'HOW', 'THIS', 'THAT', 'WITH', 'FROM', 'INTO', 'ONTO',
  'UPON', 'OVER', 'UNDER', 'THAN', 'THEN', 'THEM', 'THEY', 'THEIR',
  'THERE', 'THESE', 'THOSE', 'WHAT', 'WHEN', 'WHERE', 'WHICH', 'WHILE',
  'WILL', 'WOULD', 'COULD', 'SHOULD', 'SHALL', 'MUST', 'MIGHT', 'YOUR',
  'YOURS', 'OUR', 'OURS', 'ITS', 'HIS', 'HER', 'SHE', 'HIM', 'YOU',
  'YES', 'YET', 'TOO', 'ALSO', 'JUST', 'ONLY', 'EVEN', 'EVER', 'ELSE',
  'EACH', 'BOTH', 'FEW', 'MORE', 'MOST', 'SOME', 'SUCH', 'VERY', 'ONCE',
  'HERE', 'AWAY', 'OFF', 'OUT', 'OWN', 'NOR', 'PER', 'VIA', 'AMONG',
  'AFTER', 'BEFORE', 'ABOUT', 'ABOVE', 'BELOW', 'AGAIN', 'AGAINST',
  'BETWEEN', 'THROUGH', 'DURING', 'WITHOUT', 'WITHIN', 'BECAUSE',
  'ALTHOUGH', 'THOUGH', 'WHETHER', 'UNTIL', 'SINCE', 'UNLESS', 'TOWARD',
  'TOWARDS', 'ACROSS', 'ALONG', 'AROUND', 'BEHIND', 'BEYOND', 'INSIDE',
  'OUTSIDE', 'NEAR', 'NOW', 'WHOM', 'WHOSE', 'ITSELF', 'MYSELF',
};

const Set<String> _qualityVagueEn = {
  'someone unable',
  'someone responsible',
  'contract assigning',
  'generic term',
  'person or thing',
  'something or someone',
  'someone or something',
};

const Set<String> _qualityVagueIs = {
  'hafa eitthvað',
  'kenninafn sett saman',
};

const Set<String> _childWordsIs = {'KRAKKI', 'ÓVITI', 'BARN', 'UNGI'};

final _enEnd = RegExp(
  r'\b(of|or|and|the|a|an|to|for|with|from|by|in|on|at|as)$',
  caseSensitive: false,
);
final _isEnd = RegExp(
  r'\b(og|eða|að|af|úr|með|við|á|í|fyrir|frá|um|sem|til)$',
  caseSensitive: false,
);

bool isFunctionWord(String word, String language) {
  final upper = word.toUpperCase();
  if (language == 'en') return englishFunctionWords.contains(upper);
  return icelandicFunctionWords.contains(upper);
}

/// True when a clue is too vague or is an incomplete shortened fragment.
bool isVagueClue(String text, String language, String word) {
  final cleaned = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (cleaned.isEmpty) return true;
  final lower = cleaned.toLowerCase();
  if (language == 'en') {
    if (_qualityVagueEn.contains(lower)) return true;
    if (const {'someone', 'something', 'person', 'thing', 'object', 'item'}
        .contains(lower)) {
      return true;
    }
    if (_enEnd.hasMatch(lower)) return true;
    if (lower.startsWith('someone ') && lower.length <= 20) return true;
    if (lower.startsWith('something ') && lower.length <= 20) return true;
    if (lower.startsWith('generic ')) return true;
    return false;
  }
  if (_qualityVagueIs.contains(lower)) return true;
  if (const {'einhver', 'eitthvað', 'hlutur'}.contains(lower)) return true;
  if (lower == 'barn' && !_childWordsIs.contains(word.toUpperCase())) {
    return true;
  }
  if (_isEnd.hasMatch(lower)) return true;
  return false;
}

/// Drops vague clues and keeps the more specific ones first.
List<String> usableClues(List<String> clues, String language, String word) {
  final kept = <String>[];
  final seen = <String>{};
  for (final clue in clues) {
    final text = clue.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) continue;
    final key = text.toLowerCase();
    if (seen.contains(key)) continue;
    if (isVagueClue(text, language, word)) continue;
    seen.add(key);
    kept.add(text);
  }
  kept.sort((a, b) {
    final aWords = a.split(' ').length;
    final bWords = b.split(' ').length;
    if (aWords >= 2 && bWords < 2) return -1;
    if (bWords >= 2 && aWords < 2) return 1;
    return b.length.compareTo(a.length);
  });
  return kept;
}
