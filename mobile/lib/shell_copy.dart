enum InterfaceLanguage { english, hindi, tamil }

class ShellCopy {
  const ShellCopy(this.language);
  final InterfaceLanguage language;
  String t(String key) => (_copy[key] ?? [key, key, key])[language.index];
}

const _copy = <String, List<String>>{
  'welcome': [
    'Stories bring us together.',
    'कहानियाँ हमें साथ लाती हैं।',
    'கதைகள் நம்மை ஒன்றிணைக்கின்றன.',
  ],
  'tagline': [
    'Read together, across languages.',
    'भाषाओं के पार साथ पढ़ें।',
    'மொழிகளைக் கடந்து சேர்ந்து படிப்போம்.',
  ],
  'intro': [
    'A shared reading space for parents and children, even when their reading languages differ.',
    'अलग-अलग भाषाओं में पढ़ने वाले माता-पिता और बच्चों के लिए साझा कहानी का स्थान।',
    'பெற்றோரும் குழந்தைகளும் வெவ்வேறு மொழிகளில் படித்தாலும் ஒன்றாகக் கதை படிக்கலாம்.',
  ],
  'stepAsk': ['Ask', 'पूछें', 'கேளுங்கள்'],
  'stepAskHelp': [
    'You read the question in your language.',
    'आप अपनी भाषा में सवाल पढ़ें।',
    'உங்கள் மொழியில் கேள்வியைப் படியுங்கள்.',
  ],
  'stepAnswer': ['Answer', 'जवाब', 'பதில்'],
  'stepAnswerHelp': [
    'Your child answers aloud, from the book.',
    'बच्चा किताब से बोलकर जवाब दे।',
    'குழந்தை புத்தகத்திலிருந்து வாய்விட்டுப் பதில் சொல்லட்டும்.',
  ],
  'stepLift': ['Lift', 'उठाएँ', 'உயர்த்துங்கள்'],
  'stepLiftHelp': [
    'Lift the silk together and see what the page says.',
    'साथ में रेशम उठाएँ और देखें कि पन्ना क्या कहता है।',
    'சேர்ந்து பட்டை உயர்த்தி, பக்கம் என்ன சொல்கிறது என்று பாருங்கள்.',
  ],
  'pick': [
    'Which language do you read?',
    'आप कौन सी भाषा पढ़ते हैं?',
    'நீங்கள் எந்த மொழியில் படிக்கிறீர்கள்?',
  ],
  'google': [
    'Continue with Google',
    'Google से जारी रखें',
    'Google மூலம் தொடரவும்',
  ],
  'authUnavailable': [
    'Google sign-in is unavailable in this build. Live use requires verified sign-in.',
    'इस बिल्ड में Google साइन-इन उपलब्ध नहीं है। लाइव उपयोग के लिए सत्यापित साइन-इन आवश्यक है।',
    'இந்தப் பதிப்பில் Google உள்நுழைவு இல்லை. நேரடி பயன்பாட்டிற்கு சரிபார்க்கப்பட்ட உள்நுழைவு தேவை.',
  ],
  'authClientUnavailable': [
    'Sign-in server configured; this build has no verified Google client.',
    'साइन-इन सर्वर तैयार है; इस बिल्ड में सत्यापित Google क्लाइंट नहीं है।',
    'உள்நுழைவு சேவையகம் தயார்; இந்தப் பதிப்பில் சரிபார்க்கப்பட்ட Google கிளையன்ட் இல்லை.',
  ],
  'guest': [
    'Explore guest preview',
    'अतिथि पूर्वावलोकन देखें',
    'விருந்தினர் முன்னோட்டம்',
  ],
  'guestNote': [
    'One prepared sample · no account or live AI calls',
    'एक तैयार नमूना · खाता या लाइव AI कॉल नहीं',
    'ஒரு தயாரிக்கப்பட்ட மாதிரி · கணக்கு அல்லது நேரடி AI அழைப்பு இல்லை',
  ],
  'guestOnly': [
    'GUEST PREVIEW',
    'अतिथि पूर्वावलोकन',
    'விருந்தினர் முன்னோட்டம்',
  ],
  'home': ['Home', 'मुख्य पृष्ठ', 'முகப்பு'],
  'library': ['Library', 'कहानी संग्रह', 'கதைத் தொகுப்பு'],
  'settings': ['Settings', 'सेटिंग', 'அமைப்புகள்'],
  'homeTitle': [
    'A small moment, together.',
    'एक छोटा साझा पल।',
    'ஒன்றாக ஒரு சிறிய தருணம்.',
  ],
  'homeSub': [
    'Read a question, hear your child, then lift the silk to reveal a supporting line from the page.',
    'सवाल पढ़ें, बच्चे का जवाब सुनें, फिर कहानी की पंक्ति देखने के लिए रेशम उठाएँ।',
    'கேள்வியைப் படித்து, குழந்தையின் பதிலைக் கேட்டு, கதையின் வரியைப் பார்க்க பட்டை உயர்த்துங்கள்.',
  ],
  'prepared': ['Prepared stories', 'तैयार कहानियाँ', 'தயாரிக்கப்பட்ட கதைகள்'],
  'oneStory': [
    'One prepared story',
    'एक तैयार कहानी',
    'ஒரு தயாரிக்கப்பட்ட கதை',
  ],
  'garden': ['Meena’s garden', 'मीना का बगीचा', 'மீனாவின் தோட்டம்'],
  'gardenDesc': [
    'A short story written for Sametam with AI help.',
    'Sametam के लिए AI की मदद से लिखी गई छोटी कहानी।',
    'Sametam-க்காக AI உதவியுடன் எழுதப்பட்ட சிறுகதை.',
  ],
  'source': ['Story language', 'कहानी की भाषा', 'கதையின் மொழி'],
  'listening': [
    'Parent reading language',
    'माता-पिता के पढ़ने की भाषा',
    'பெற்றோர் படிக்கும் மொழி',
  ],
  'tamil': ['Tamil · தமிழ்', 'तमिल · தமிழ்', 'தமிழ்'],
  'hindi': ['Hindi · हिन्दी', 'हिन्दी', 'இந்தி · हिन्दी'],
  'start': [
    'Start prepared story',
    'तैयार कहानी शुरू करें',
    'தயாரிக்கப்பட்ட கதையைத் தொடங்கு',
  ],
  'openLibrary': [
    'Open prepared library',
    'कहानी संग्रह खोलें',
    'கதைத் தொகுப்பைத் திற',
  ],
  'textOnly': [
    'Text-only copy · audio unavailable',
    'केवल पाठ · ऑडियो उपलब्ध नहीं',
    'உரை மட்டும் · ஒலி இல்லை',
  ],
  'audioPrivate': [
    'Prepared local audio present',
    'तैयार स्थानीय ऑडियो उपलब्ध',
    'தயாரிக்கப்பட்ட உள்ளூர் ஒலி உள்ளது',
  ],
  'fixed': [
    'Tamil source stays fixed. Choose a prepared parent language below.',
    'मूल तमिल पाठ स्थिर है। नीचे पढ़ने की भाषा चुनें।',
    'தமிழ் மூல உரை மாறாது. கீழே படிக்கும் மொழியைத் தேர்ந்தெடுக்கவும்.',
  ],
  'healthLoading': [
    'Checking available reading languages…',
    'उपलब्ध पढ़ने की भाषाएँ जाँची जा रही हैं…',
    'கிடைக்கும் வாசிப்பு மொழிகள் சரிபார்க்கப்படுகின்றன…',
  ],
  'healthRetry': [
    'Could not check available reading languages. Please retry.',
    'उपलब्ध पढ़ने की भाषाएँ जाँची नहीं जा सकीं। फिर कोशिश करें।',
    'கிடைக்கும் வாசிப்பு மொழிகளைச் சரிபார்க்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.',
  ],
  'healthEmpty': [
    'No supported reading languages were reported by the server.',
    'सर्वर ने कोई समर्थित पठन भाषा नहीं बताई।',
    'ஆதரிக்கப்படும் வாசிப்பு மொழிகளைச் சேவையகம் வழங்கவில்லை.',
  ],
  'retryCapabilities': [
    'Retry language check',
    'भाषाएँ फिर जाँचें',
    'மொழிகளை மீண்டும் சரிபார்க்கவும்',
  ],
  'fontLoading': [
    'Loading the selected local script…',
    'चुनी हुई स्थानीय लिपि लोड हो रही है…',
    'தேர்ந்தெடுத்த உள்ளூர் எழுத்துரு ஏற்றப்படுகிறது…',
  ],
  'fontError': [
    'The selected local font could not load. The previous loaded language is still selected. Choose again to retry, or choose another language.',
    'चुनी हुई स्थानीय लिपि लोड नहीं हुई। पहले से लोड की गई भाषा अभी चुनी हुई है। फिर चुनें या दूसरी भाषा चुनें।',
    'தேர்ந்தெடுத்த எழுத்துருவை ஏற்ற முடியவில்லை. முன்பு ஏற்றப்பட்ட மொழியே தேர்வில் உள்ளது. மீண்டும் தேர்வு செய்யுங்கள் அல்லது வேறு மொழியைத் தேர்வு செய்யுங்கள்.',
  ],
  'allDraft': [
    'Every language here is an unchecked draft. No fluent speaker has checked the wording.',
    'यहाँ हर भाषा असमीक्षित मसौदा है। किसी धाराप्रवाह वक्ता ने शब्द नहीं जाँचे हैं।',
    'இங்குள்ள ஒவ்வொரு மொழியும் சரிபார்க்காத வரைவு. சரளமாகப் பேசும் எவரும் சொற்களைச் சரிபார்க்கவில்லை.',
  ],
  'startDraft': [
    'Unchecked language drafts.',
    'असमीक्षित भाषा मसौदे।',
    'சரிபார்க்காத மொழி வரைவுகள்.',
  ],
  'draft': [
    'Prepared draft wording, not independently fluent-reviewed. Audio is Hindi-only when separately supplied.',
    'तैयार मसौदे की स्वतंत्र भाषा समीक्षा बाकी है। अलग से उपलब्ध होने पर ऑडियो केवल हिन्दी में है।',
    'தயாரிக்கப்பட்ட வரைவு மொழிபெயர்ப்பு; சுயாதீன மொழி மதிப்பாய்வு தேவை. தனியாக வழங்கப்பட்டால் இந்தி ஒலி மட்டும்.',
  ],
  'interface': ['Interface language', 'ऐप की भाषा', 'செயலியின் மொழி'],
  'interfaceHelp': [
    'Changes navigation and settings. Reading buttons follow the language you read in, with English beside them; the Tamil source does not change.',
    'नेविगेशन और सेटिंग बदलती हैं। पढ़ने के बटन आपकी पढ़ने की भाषा में हैं, साथ में अंग्रेज़ी; तमिल मूल नहीं बदलता।',
    'வழிசெலுத்தல், அமைப்புகளின் மொழி மாறும். வாசிப்புப் பொத்தான்கள் நீங்கள் படிக்கும் மொழியிலும் ஆங்கிலத்திலும் இருக்கும்; தமிழ் மூலம் மாறாது.',
  ],
  'reading': [
    'READING PREFERENCES',
    'पढ़ने की प्राथमिकताएँ',
    'வாசிப்பு விருப்பங்கள்',
  ],
  'largeText': ['Large text', 'बड़ा पाठ', 'பெரிய எழுத்து'],
  'largeHelp': [
    'Increase text size without changing story languages.',
    'कहानी की भाषा बदले बिना पाठ का आकार बढ़ाएँ।',
    'கதை மொழிகளை மாற்றாமல் எழுத்தளவைப் பெரிதாக்கு.',
  ],
  'motion': ['Reduce motion', 'कम गति', 'அசைவைக் குறை'],
  'motionHelp': [
    'Keep the silk reveal still or gently faded. System reduced motion is always respected.',
    'रेशम को स्थिर या हल्के फ़ेड से खोलें। सिस्टम की कम गति सेटिंग हमेशा लागू होती है।',
    'பட்டின் திறப்பை அமைதியாக அல்லது மென்மையான மறைமாற்றமாகக் காட்டு. கணினி அசைவு அமைப்பு எப்போதும் மதிக்கப்படும்.',
  ],
  'privacy': [
    'PRIVACY & SESSION',
    'गोपनीयता और सत्र',
    'தனியுரிமை மற்றும் அமர்வு',
  ],
  'noRecording': [
    'No microphone. No recording. No grading.',
    'माइक्रोफ़ोन नहीं। रिकॉर्डिंग नहीं। अंक नहीं।',
    'ஒலிவாங்கி இல்லை. பதிவு இல்லை. மதிப்பீடு இல்லை.',
  ],
  'noActive': [
    'No story is open here. End and delete confirms deletion during a story. If creation was unconfirmed, access expires after 30 minutes of inactivity; cleanup follows.',
    'यहाँ कोई कहानी खुली नहीं है। कहानी के दौरान सत्र समाप्त करके मिटा सकते हैं। यदि सत्र बनना पुष्ट नहीं हुआ, तो 30 मिनट की निष्क्रियता के बाद उस तक पहुँच समाप्त होती है; उसके बाद सफ़ाई होती है।',
    'இங்கு கதை திறக்கப்படவில்லை. கதையில் அமர்வை முடித்து நீக்கலாம். அமர்வு உருவானது உறுதியாகவில்லை என்றால், 30 நிமிடச் செயலின்மைக்குப் பிறகு அதை அணுக முடியாது; பின்னர் சுத்தம் செய்யப்படும்.',
  ],
  'endGuest': [
    'End guest preview',
    'अतिथि पूर्वावलोकन समाप्त करें',
    'விருந்தினர் முன்னோட்டத்தை முடி',
  ],
  'disclosure': [
    'Synthetic preview. Story wording and generated Hindi speech have not been independently reviewed by fluent speakers. Not a reading assessment.',
    'काल्पनिक पूर्वावलोकन। कहानी और AI से बनी हिन्दी आवाज़ की स्वतंत्र भाषाई समीक्षा नहीं हुई है। यह पढ़ने का मूल्यांकन नहीं है।',
    'செயற்கை முன்னோட்டம். கதையும் உருவாக்கப்பட்ட இந்திக் குரலும் மொழி வல்லுநர்களால் தனியாக மதிப்பிடப்படவில்லை. இது வாசிப்பு மதிப்பீடு அல்ல.',
  ],
  'temporary': [
    'Preferences apply during this visit.',
    'प्राथमिकताएँ इस बार के उपयोग पर लागू हैं।',
    'விருப்பங்கள் இந்த வருகைக்கு மட்டும்.',
  ],
};
