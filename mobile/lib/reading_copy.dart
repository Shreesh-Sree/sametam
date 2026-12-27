import 'api.dart';

/// Wording on the reading screens, in the parent's language with English
/// beside it. Hindi keeps its earlier wording. Every line is a prepared draft
/// that no fluent speaker has checked, so each screen that uses them also
/// shows [ParentLanguage.draft]. A null line shows English alone; it never
/// falls back to Hindi.
enum Say {
  readQuestion(
    'I read the question',
    'मैंने सवाल पढ़ लिया · I read the question',
    [
      'படித்து முடித்தேன்',
      'ప్రశ్న చదివాను',
      'ചോദ്യം വായിച്ചു',
      'ಪ್ರಶ್ನೆ ಓದಿದೆ',
      'প্রশ্নটি পড়েছি',
      'मी प्रश्न वाचला',
      'મેં પ્રશ્ન વાંચ્યો',
      'ਮੈਂ ਸਵਾਲ ਪੜ੍ਹ ਲਿਆ',
      'ମୁଁ ପ୍ରଶ୍ନ ପଢ଼ିଲି',
    ],
  ),
  // In Tamil and Kannada the short form also reads as "ask the question".
  hearQuestion('Listen to question', 'सवाल सुनें · Listen to question', [
    null,
    'ప్రశ్న వినండి',
    'ചോദ്യം കേൾക്കൂ',
    null,
    'প্রশ্ন শুনুন',
    'प्रश्न ऐका',
    'પ્રશ્ન સાંભળો',
    'ਸਵਾਲ ਸੁਣੋ',
    'ପ୍ରଶ୍ନ ଶୁଣନ୍ତୁ',
  ]),
  hearPage('Hear the page', 'पन्ना सुनें · Hear the page', [
    'பக்கத்தைக் கேளுங்கள்',
    'పేజీ వినండి',
    'പേജ് കേൾക്കൂ',
    'ಪುಟವನ್ನು ಕೇಳಿ',
    'পাতা শুনুন',
    'पान ऐका',
    'પાનું સાંભળો',
    'ਪੰਨਾ ਸੁਣੋ',
    'ପୃଷ୍ଠା ଶୁଣନ୍ତୁ',
  ]),
  lift('Lift together', 'साथ में उठाएँ / Lift together', [
    'சேர்ந்து தூக்குங்கள்',
    'కలిసి పైకి ఎత్తండి',
    'ഒരുമിച്ച് ഉയർത്തൂ',
    'ಒಟ್ಟಿಗೆ ಮೇಲೆತ್ತಿ',
    'একসঙ্গে তুলুন',
    'एकत्र उचला',
    'સાથે ઊંચકો',
    'ਇਕੱਠੇ ਚੁੱਕੋ',
    'ଏକାଠି ଉଠାନ୍ତୁ',
  ]),
  liftHelp(
    'Lift both or tap',
    'दोनों पकड़ें, या यहाँ दबाएँ / Lift both or tap',
    [
      'இரண்டையும் தூக்குங்கள், அல்லது தட்டுங்கள்',
      'రెండూ ఎత్తండి, లేదా నొక్కండి',
      'രണ്ടും ഉയർത്തൂ, അല്ലെങ്കിൽ അമർത്തൂ',
      'ಎರಡನ್ನೂ ಎತ್ತಿ, ಅಥವಾ ಒತ್ತಿ',
      'দুটোই তুলুন, অথবা চাপুন',
      'दोन्ही उचला, किंवा दाबा',
      'બંને ઊંચકો, અથવા દબાવો',
      'ਦੋਵੇਂ ਚੁੱਕੋ, ਜਾਂ ਦਬਾਓ',
      'ଦୁଇଟି ଉଠାନ୍ତୁ, କିମ୍ବା ଦବାନ୍ତୁ',
    ],
  ),
  hearChild(
    'Listen to your child.',
    'बच्चे का जवाब सुनें। / Listen to your child.',
    _childAnswer,
  ),
  hearChildShort(
    'Hear their answer',
    'बच्चे का जवाब सुनें / Hear their answer',
    _childAnswer,
  ),
  skip('Skip', 'छोड़ें · Skip', [
    'தவிர்க்கவும்',
    'దాటవేయండి',
    'ഒഴിവാക്കൂ',
    'ಬಿಟ್ಟುಬಿಡಿ',
    'বাদ দিন',
    'वगळा',
    'છોડો',
    'ਛੱਡੋ',
    'ଛାଡ଼ନ୍ତୁ',
  ]),
  endShort('End & delete', 'मिटाएँ / End & delete', _end),
  end('End and delete', 'समाप्त करें और मिटाएँ · End and delete', _end),
  endSession(
    'End and delete session',
    'समाप्त करें और मिटाएँ · End and delete session',
    _end,
  ),
  next('Continue together', 'आगे बढ़ें · Continue together', [
    'சேர்ந்து தொடருங்கள்',
    'కలిసి కొనసాగండి',
    'ഒരുമിച്ച് തുടരൂ',
    'ಒಟ್ಟಿಗೆ ಮುಂದುವರಿಯಿರಿ',
    'একসঙ্গে এগিয়ে চলুন',
    'एकत्र पुढे जा',
    'સાથે આગળ વધો',
    'ਇਕੱਠੇ ਅੱਗੇ ਵਧੋ',
    'ଏକାଠି ଆଗକୁ ବଢ଼ନ୍ତୁ',
  ]),
  again('Read again', 'फिर पढ़ें · Read again', [
    'மீண்டும் படியுங்கள்',
    'మళ్లీ చదవండి',
    'വീണ്ടും വായിക്കൂ',
    'ಮತ್ತೆ ಓದಿ',
    'আবার পড়ুন',
    'पुन्हा वाचा',
    'ફરી વાંચો',
    'ਫਿਰ ਪੜ੍ਹੋ',
    'ପୁଣି ପଢ଼ନ୍ତୁ',
  ]),
  another('Another story', 'नई कहानी · Another story', [
    'வேறொரு கதை',
    'మరో కథ',
    'മറ്റൊരു കഥ',
    'ಇನ್ನೊಂದು ಕಥೆ',
    'আরেকটি গল্প',
    'दुसरी गोष्ट',
    'બીજી વાર્તા',
    'ਹੋਰ ਕਹਾਣੀ',
    'ଆଉ ଏକ ଗପ',
  ]),
  sample('Try a sample', 'नमूना कहानी · Try a sample', [
    'மாதிரிக் கதை',
    'నమూనా కథ',
    'മാതൃകാ കഥ',
    'ಮಾದರಿ ಕಥೆ',
    'নমুনা গল্প',
    'नमुना गोष्ट',
    'નમૂનાની વાર્તા',
    'ਨਮੂਨਾ ਕਹਾਣੀ',
    'ନମୁନା ଗପ',
  ]),
  noAudio(
    'Audio is unavailable in this copy.',
    'ऑडियो नहीं / Audio is unavailable in this copy.',
    [
      'ஒலி இல்லை',
      'ఆడియో లేదు',
      'ഓഡിയോ ഇല്ല',
      'ಆಡಿಯೋ ಇಲ್ಲ',
      'অডিও নেই',
      'ऑडिओ नाही',
      'ઑડિયો નથી',
      'ਆਡੀਓ ਨਹੀਂ ਹੈ',
      'ଅଡିଓ ନାହିଁ',
    ],
  ),
  retry('Please try again.', 'फिर कोशिश करें / Please try again.', [
    'மீண்டும் முயலுங்கள்.',
    'మళ్లీ ప్రయత్నించండి.',
    'വീണ്ടും ശ്രമിക്കൂ.',
    'ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.',
    'আবার চেষ্টা করুন।',
    'पुन्हा प्रयत्न करा.',
    'ફરી પ્રયાસ કરો.',
    'ਫਿਰ ਕੋਸ਼ਿਸ਼ ਕਰੋ।',
    'ପୁଣି ଚେଷ୍ଟା କରନ୍ତୁ।',
  ]),
  scroll('Scroll for more', 'नीचे स्क्रॉल करें · Scroll for more', [
    'கீழே உருட்டவும்',
    'కిందికి స్క్రోల్ చేయండి',
    'താഴേക്ക് സ്ക്രോൾ ചെയ്യൂ',
    'ಕೆಳಗೆ ಸ್ಕ್ರೋಲ್ ಮಾಡಿ',
    'নিচে স্ক্রল করুন',
    'खाली स्क्रोल करा',
    'નીચે સ્ક્રોલ કરો',
    'ਹੇਠਾਂ ਸਕ੍ਰੋਲ ਕਰੋ',
    null,
  ]),
  backToPreview(
    'Back to preview',
    'पूर्वावलोकन पर लौटें / Back to preview',
    _englishOnly,
  ),
  // The four below have their English on its own line, or none beside them.
  you('You', 'आप', [
    'நீங்கள்',
    'మీరు',
    'നിങ്ങൾ',
    'ನೀವು',
    'আপনি',
    'तुम्ही',
    'તમે',
    'ਤੁਸੀਂ',
    'ଆପଣ',
  ]),
  child('Child', 'बच्चा', [
    'குழந்தை',
    'పిల్లలు',
    'കുട്ടി',
    'ಮಗು',
    'শিশু',
    'मूल',
    'બાળક',
    'ਬੱਚਾ',
    'ପିଲା',
  ]),
  storySays('What the story says', 'कहानी क्या कहती है', [
    'கதை சொல்வது',
    'కథ ఏమి చెబుతోంది',
    'കഥ പറയുന്നത്',
    'ಕಥೆ ಏನು ಹೇಳುತ್ತದೆ',
    'গল্প কী বলে',
    'गोष्ट काय सांगते',
    'વાર્તા શું કહે છે',
    'ਕਹਾਣੀ ਕੀ ਕਹਿੰਦੀ ਹੈ',
    'ଗପ କ’ଣ କହେ',
  ]),
  finished('Today’s story is finished.', 'आज की कहानी पूरी हुई।', [
    'இன்றைய கதை முடிந்தது.',
    'నేటి కథ పూర్తయింది.',
    'ഇന്നത്തെ കഥ കഴിഞ്ഞു.',
    'ಇಂದಿನ ಕಥೆ ಮುಗಿಯಿತು.',
    'আজকের গল্প শেষ হলো।',
    'आजची गोष्ट पूर्ण झाली.',
    'આજની વાર્તા પૂરી થઈ.',
    'ਅੱਜ ਦੀ ਕਹਾਣੀ ਪੂਰੀ ਹੋਈ।',
    'ଆଜିର ଗପ ଶେଷ ହେଲା।',
  ]),
  question('Question', 'सवाल', [
    'கேள்வி',
    'ప్రశ్న',
    'ചോദ്യം',
    'ಪ್ರಶ್ನೆ',
    'প্রশ্ন',
    'प्रश्न',
    'પ્રશ્ન',
    'ਸਵਾਲ',
    'ପ୍ରଶ୍ନ',
  ]);

  const Say(this.english, this.hindi, this.others);
  final String english, hindi;

  /// Tamil, Telugu, Malayalam, Kannada, Bengali, Marathi, Gujarati, Punjabi
  /// and Odia, in the order of [ParentLanguage].
  final List<String?> others;

  /// The parent's words alone, or English where there is no line to trust.
  String alone(ParentLanguage language) => language == ParentLanguage.hindi
      ? hindi
      : others[language.index - 1] ?? english;

  /// The parent's words with English beside them, for one label.
  String label(ParentLanguage language) {
    if (language == ParentLanguage.hindi) return hindi;
    final own = others[language.index - 1];
    return own == null ? english : '$own · $english';
  }
}

const _childAnswer = [
  'குழந்தையின் பதிலைக் கேளுங்கள்',
  'పిల్లల జవాబు వినండి',
  'കുട്ടിയുടെ ഉത്തരം കേൾക്കൂ',
  'ಮಗುವಿನ ಉತ್ತರ ಕೇಳಿ',
  'শিশুর উত্তর শুনুন',
  'मुलांचे उत्तर ऐका',
  'બાળકનો જવાબ સાંભળો',
  'ਬੱਚੇ ਦਾ ਜਵਾਬ ਸੁਣੋ',
  'ପିଲାର ଉତ୍ତର ଶୁଣନ୍ତୁ',
];

const _end = [
  'முடித்து நீக்கவும்',
  'ముగించి తొలగించండి',
  'അവസാനിപ്പിച്ച് മായ്ക്കൂ',
  'ಮುಗಿಸಿ ಅಳಿಸಿ',
  'শেষ করে মুছুন',
  'संपवा आणि हटवा',
  'સમાપ્ત કરીને કાઢી નાખો',
  'ਖ਼ਤਮ ਕਰੋ ਅਤੇ ਮਿਟਾਓ',
  'ଶେଷ କରି ବିଲୋପ କରନ୍ତୁ',
];

const _englishOnly = <String?>[
  null, null, null, null, null, null, null, null, null, //
];
