// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'ScrapWise';

  @override
  String get tagline => 'स्मार्ट स्क्रैप। स्वच्छ भविष्य।';

  @override
  String get selectLanguage => 'अपनी भाषा चुनें';

  @override
  String get continueButton => 'जारी रखें';

  @override
  String get signIn => 'साइन इन करें';

  @override
  String get createAccount => 'खाता बनाएं';

  @override
  String get mobileNumber => 'मोबाइल नंबर';

  @override
  String get password => 'पासवर्ड';

  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';

  @override
  String get noAccount => 'खाता नहीं है?';

  @override
  String get alreadyHaveAccount => 'पहले से खाता है?';

  @override
  String get authPendingTitle => 'प्रमाणीकरण लंबित';

  @override
  String get authPendingMessage =>
      'बैकएंड प्रमाणीकरण एकीकरण प्रगति में है। साइन-इन कार्यक्षमता FastAPI सेवा कनेक्ट होने के बाद उपलब्ध होगी।';

  @override
  String get ok => 'ठीक है';

  @override
  String get english => 'English';

  @override
  String get hindi => 'हिन्दी';

  @override
  String get kannada => 'ಕನ್ನಡ';

  @override
  String get telugu => 'తెలుగు';

  @override
  String get urdu => 'اردو';

  @override
  String get loading => 'लोड हो रहा है…';

  @override
  String get errorGeneric => 'कुछ गलत हुआ। कृपया पुनः प्रयास करें।';

  @override
  String get retryButton => 'पुनः प्रयास';

  @override
  String get welcomeTo => 'स्वागत है';

  @override
  String get appDescription =>
      'घरों, कलेक्टरों और व्यापारियों को एक स्मार्ट, हरे कल के लिए जोड़ना।';

  @override
  String get mobileHint => 'अपना मोबाइल नंबर दर्ज करें';

  @override
  String get passwordHint => 'अपना पासवर्ड दर्ज करें';

  @override
  String get signInToAccount => 'अपने खाते में साइन इन करें';

  @override
  String get dontHaveAccount => 'खाता नहीं है? एक बनाएं';

  @override
  String get selfRegisterNote =>
      'केवल घरेलू उपयोगकर्ता स्व-पंजीकरण कर सकते हैं।';

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get locality => 'इलाका';

  @override
  String get confirmPassword => 'पासवर्ड की पुष्टि करें';

  @override
  String get nameHint => 'अपना पूरा नाम दर्ज करें';

  @override
  String get localityHint => 'अपना इलाका दर्ज करें';

  @override
  String get passwordCreateHint => 'पासवर्ड बनाएं';

  @override
  String get confirmPasswordHint => 'पासवर्ड फिर से दर्ज करें';

  @override
  String get nameRequired => 'कृपया अपना पूरा नाम दर्ज करें';

  @override
  String get localityRequired => 'कृपया अपना इलाका दर्ज करें';

  @override
  String get mobileRequired => 'कृपया मोबाइल नंबर दर्ज करें';

  @override
  String get mobileInvalid => 'मान्य 10-अंकों का नंबर दर्ज करें';

  @override
  String get passwordRequired => 'कृपया पासवर्ड दर्ज करें';

  @override
  String get passwordTooShort => 'पासवर्ड कम से कम 10 अक्षरों का होना चाहिए';

  @override
  String get confirmPasswordRequired => 'कृपया पासवर्ड की पुष्टि करें';

  @override
  String get passwordsDoNotMatch => 'पासवर्ड मेल नहीं खाते';

  @override
  String get authUnavailable =>
      'प्रमाणीकरण सेवा जुड़ने तक साइन-इन उपलब्ध नहीं है। कोई खाता सत्र नहीं बनाया गया।';

  @override
  String get forgotPasswordTitle => 'पासवर्ड रीसेट करें';

  @override
  String get forgotPasswordHelp =>
      'अपने खाते का मोबाइल नंबर दर्ज करें। यदि खाते में पासवर्ड है, तो सत्यापन कोड भेजा जाएगा। केवल Google वाले खाते के लिए Google से साइन इन करें।';

  @override
  String get recoveryDeliveryNotice =>
      'गोपनीयता के लिए यह संदेश हर नंबर के लिए समान है। कोड न मिले तो Google वाले खाते में Google से साइन इन करें।';

  @override
  String get sendCode => 'जारी रखें';

  @override
  String get otpTitle => 'अपने फोन की पुष्टि करें';

  @override
  String get otpCode => 'सत्यापन कोड';

  @override
  String get otpCodeHint => '6-अंकों का कोड दर्ज करें';

  @override
  String get otpCodeRequired => '6-अंकों का कोड दर्ज करें';

  @override
  String get otpNotSentMessage =>
      'यह फोन सत्यापन स्क्रीन है, लेकिन प्रमाणीकरण बैकएंड जुड़ा न होने के कारण कोई कोड भेजा या सत्यापित नहीं हुआ है।';

  @override
  String get verificationUnavailable =>
      'प्रमाणीकरण बैकएंड जुड़ने तक सत्यापन उपलब्ध नहीं है। कुछ भी सत्यापित नहीं हुआ है।';

  @override
  String get resendCode => 'कोड फिर भेजें';

  @override
  String get verifyCode => 'कोड सत्यापित करें';

  @override
  String get newPasswordTitle => 'नया पासवर्ड बनाएं';

  @override
  String get newPasswordHelp =>
      'कम से कम 10 अक्षरों का नया पासवर्ड चुनें। आपके अन्य सत्र बंद कर दिए जाएंगे।';

  @override
  String get newPassword => 'नया पासवर्ड';

  @override
  String get confirmNewPassword => 'नए पासवर्ड की पुष्टि करें';

  @override
  String get changeMobileTitle => 'मोबाइल नंबर बदलें';

  @override
  String get changeMobileHelp =>
      'अपने वर्तमान पासवर्ड या Google से पहचान की पुष्टि करें, फिर नए नंबर को SMS से सत्यापित करें। इसके बाद फिर से साइन इन करना होगा।';

  @override
  String get currentMobile => 'वर्तमान मोबाइल नंबर';

  @override
  String get newMobileNumber => 'नया मोबाइल नंबर';

  @override
  String get collectorInvitationTitle => 'कलेक्टर आमंत्रण सक्रिय करें';

  @override
  String get collectorInvitationHelp =>
      'कलेक्टर पहुंच के लिए मान्य आमंत्रण आवश्यक है। यह फॉर्म सार्वजनिक कलेक्टर खाते नहीं बनाता।';

  @override
  String get invitationCode => 'आमंत्रण कोड';

  @override
  String get invitationCodeRequired => 'आमंत्रण कोड दर्ज करें';

  @override
  String get activateInvitation => 'आमंत्रण सक्रिय करें';

  @override
  String get collectorInvitationRequiredNote =>
      'कलेक्टर सक्रियण के लिए सर्वर पर आमंत्रण सत्यापन आवश्यक है। कोई आमंत्रण जांचा नहीं गया।';

  @override
  String get traderApplicationTitle => 'व्यापारी व्यवसाय आवेदन';

  @override
  String get traderApplicationHelp =>
      'समीक्षा के लिए व्यवसाय आवेदन दें। व्यापारी अधिकार स्वतः नहीं दिए जाते।';

  @override
  String get businessName => 'व्यवसाय का नाम';

  @override
  String get businessNameRequired => 'कृपया व्यवसाय का नाम दर्ज करें';

  @override
  String get submitApplication => 'आवेदन जमा करें';

  @override
  String get pendingApprovalTitle => 'व्यापारी अनुमोदन समीक्षा';

  @override
  String get pendingApprovalHelp =>
      'व्यापारी पहुंच आवेदन की समीक्षा के बाद ही मिलती है। इस स्क्रीन से कोई आवेदन जमा नहीं हुआ है।';

  @override
  String get illustrativeStatus =>
      'उदाहरण स्थिति: समीक्षा लंबित। इस डिवाइस से कोई आवेदन जुड़ा नहीं है।';

  @override
  String get approvalInfo => 'अनुमोदन जानकारी देखें';

  @override
  String get collectorInviteLink => 'क्या आपके पास कलेक्टर आमंत्रण है?';

  @override
  String get traderApplicationLink => 'व्यापारी के रूप में आवेदन करें';

  @override
  String get showPassword => 'पासवर्ड दिखाएं';

  @override
  String get hidePassword => 'पासवर्ड छिपाएं';

  @override
  String get phoneChangeAction => 'सत्यापन कोड भेजें';

  @override
  String get accountSettings => 'खाता सेटिंग';

  @override
  String get changeMobileAction => 'मोबाइल नंबर बदलें';

  @override
  String get mobileChangeReauth =>
      'पुष्टि के लिए अपना पासवर्ड फिर से दर्ज करें या Google से जारी रखें।';

  @override
  String get mobileChangeConflict =>
      'यह नंबर पहले से उपयोग में है या मोबाइल बदलने का दूसरा अनुरोध लंबित है।';

  @override
  String get mobileChangeSuccess =>
      'मोबाइल नंबर बदल गया। नए नंबर से फिर साइन इन करें।';

  @override
  String get passwordResetSuccess =>
      'पासवर्ड बदल गया। नए पासवर्ड से साइन इन करें।';

  @override
  String get sessionExpired =>
      'आपका सत्र समाप्त हो गया। जारी रखने के लिए फिर साइन इन करें।';

  @override
  String get smsDeliveryUnavailable =>
      'SMS सेवा अस्थायी रूप से उपलब्ध नहीं है। सत्यापन कोड नहीं भेजा गया।';

  @override
  String get previewNewPassword => 'नए पासवर्ड फॉर्म का पूर्वावलोकन';

  @override
  String get accountCreationUnavailable =>
      'प्रमाणीकरण सेवा जुड़ने तक खाता बनाना उपलब्ध नहीं है। कोई खाता नहीं बनाया गया।';

  @override
  String get applicationUnavailable =>
      'बैकएंड जुड़ने तक आवेदन जमा करना उपलब्ध नहीं है। कोई आवेदन जमा नहीं हुआ।';

  @override
  String get passwordResetUnavailable =>
      'पासवर्ड रीसेट नहीं हो सका। नया सत्यापन कोड माँगकर फिर प्रयास करें।';

  @override
  String get mobileAlreadyRegistered => 'यह मोबाइल नंबर पहले से पंजीकृत है।';

  @override
  String get registrationDetailsInvalid =>
      'कृपया अपनी जानकारी जाँचें और फिर प्रयास करें।';

  @override
  String get smsUnavailable =>
      'SMS सत्यापन अस्थायी रूप से उपलब्ध नहीं है। खाता सक्रिय नहीं हुआ। कृपया बाद में पुनः प्रयास करें।';

  @override
  String get authNetworkUnavailable =>
      'प्रमाणीकरण सेवा से कनेक्ट नहीं हो पा रहा। अपना कनेक्शन जाँचें।';

  @override
  String get otpInvalid =>
      'कोड अमान्य है, समाप्त हो चुका है या पहले ही उपयोग किया जा चुका है।';

  @override
  String get otpRateLimited =>
      'बहुत अधिक अनुरोध या प्रयास हुए हैं। कृपया प्रतीक्षा करें और फिर प्रयास करें।';

  @override
  String get verificationWorkflowUnavailable =>
      'यह सत्यापन प्रक्रिया अभी जुड़ी नहीं है।';

  @override
  String get verificationWorkflowNotice =>
      'यह सत्यापन प्रक्रिया अभी एकीकृत नहीं है।';

  @override
  String get otpRequestAccepted =>
      'यदि यह नंबर पात्र है, तो SMS प्रदाता ने कोड अनुरोध स्वीकार किया है। संदेश आने में थोड़ा समय लग सकता है।';

  @override
  String get mobileVerified =>
      'मोबाइल नंबर सत्यापित हो गया। कृपया साइन इन करें।';

  @override
  String get mobileMissing =>
      'मोबाइल नंबर नहीं मिला। कृपया फिर से पंजीकरण करें।';

  @override
  String get accountStatusChanged =>
      'खाते की स्थिति बदल गई है। कृपया फिर प्रयास करें।';

  @override
  String get verificationFailed => 'सत्यापन विफल हुआ। कृपया फिर प्रयास करें।';

  @override
  String get requestingCode => 'कोड का अनुरोध हो रहा है...';

  @override
  String resendCodeCountdown(int seconds) {
    return '$seconds सेकंड में फिर भेजें';
  }

  @override
  String get continueWithGoogle => 'Google के साथ जारी रखें';

  @override
  String get orContinueWithGoogle => 'या Google के साथ जारी रखें';

  @override
  String get orContinueWithMobile => 'या मोबाइल और पासवर्ड से खाता बनाएँ';

  @override
  String get googleSignupHelp =>
      'आपका घरेलू खाता सक्रिय करने के लिए सत्यापित मोबाइल नंबर आवश्यक है।';

  @override
  String get useMobilePasswordInstead =>
      'इसके बजाय मोबाइल और पासवर्ड इस्तेमाल करें';

  @override
  String get googleAccountNotLinked =>
      'यह Google खाता ScrapWise से जुड़ा नहीं है। साइन अप करें या इसे मौजूदा खाते से जोड़ें।';

  @override
  String get googleAccountUnavailable =>
      'यह खाता सक्रिय नहीं है या इसका मोबाइल नंबर सत्यापित नहीं है।';

  @override
  String get googleSignInFailed =>
      'Google साइन-इन पूरा नहीं हो सका। कृपया फिर कोशिश करें।';

  @override
  String get googleConfigurationMissing =>
      'इस ऐप में Google साइन-इन कॉन्फ़िगर नहीं है। सहायता से संपर्क करें।';

  @override
  String get googleIdentityInvalid =>
      'Google साइन-इन समाप्त हो गया या सत्यापित नहीं हो सका। कृपया फिर कोशिश करें।';

  @override
  String get googleVerificationUnavailable =>
      'Google सत्यापन अभी उपलब्ध नहीं है। कृपया बाद में फिर कोशिश करें।';

  @override
  String get googleAccountConflict =>
      'यह मोबाइल नंबर या Google पहचान पहले से किसी खाते से जुड़ी है। अपने मौजूदा तरीके से साइन इन करें।';

  @override
  String get linkGoogleTitle => 'अपना Google खाता जोड़ें';

  @override
  String get linkGoogleHelp =>
      'Google जोड़ने से पहले स्वामित्व की पुष्टि के लिए अपना मोबाइल नंबर और पासवर्ड दर्ज करें।';

  @override
  String get linkGoogleAccount => 'Google को मौजूदा खाते से जोड़ें';

  @override
  String get googleLinkSuccess =>
      'Google खाता जुड़ गया। अब आप Google से साइन इन कर सकते हैं।';

  @override
  String get reauthenticationFailed =>
      'पासवर्ड गलत है। Google खाता नहीं जोड़ा गया।';

  @override
  String get loginInvalid => 'मोबाइल नंबर या पासवर्ड गलत है।';

  @override
  String get accountAwaitingVerification =>
      'आपका खाता सत्यापन या अनुमोदन की प्रतीक्षा में है।';

  @override
  String get loginDetailsInvalid => 'लॉगिन विवरण गलत हैं। कृपया जाँचें।';

  @override
  String get authRateLimited =>
      'बहुत अधिक प्रयास हुए। कृपया बाद में फिर कोशिश करें।';

  @override
  String get authServiceUnavailable =>
      'प्रमाणीकरण सेवा अभी उपलब्ध नहीं है। कृपया बाद में फिर कोशिश करें।';

  @override
  String get hhLocation => 'पिकअप स्थान';

  @override
  String get hhPinHelp => 'इलाका चुनें, फिर अपने दरवाज़े पर पिन लगाएँ।';

  @override
  String get hhLocality => 'इलाका';

  @override
  String get hhSchedule => 'पिकअप तय करें';

  @override
  String get hhHousehold => 'घर';

  @override
  String get hhBallari => 'बल्लारी, कर्नाटक';

  @override
  String get hhCollection => 'सामुदायिक संग्रह';

  @override
  String get hhCollectionHelp => 'अनुरोध, स्थिति और संग्रह का इतिहास';

  @override
  String get hhEWaste => 'ई-कचरे का आकलन';

  @override
  String get hhEWasteHelp => 'उपकरण की फ़ोटो और उसकी स्थिति के सवाल';

  @override
  String get hhPrices => 'स्थानीय दरें';

  @override
  String get hhPricesHelp => 'बल्लारी में सामग्री की दरें';

  @override
  String get hhGuide => 'सुरक्षित रीसाइक्लिंग गाइड';

  @override
  String get hhGuideHelp =>
      'सुरक्षित रीसाइक्लिंग के लिए इलेक्ट्रॉनिक उपकरण तैयार करें';

  @override
  String get hhRecent => 'हाल की गतिविधि';

  @override
  String get hhPickups => 'मेरे पिकअप';

  @override
  String get hhNoPickups => 'अभी कोई पिकअप तय नहीं है';

  @override
  String get hhPickupError => 'आपके पिकअप लोड नहीं हो सके।';

  @override
  String get hhTransactionError => 'आपके लेन-देन लोड नहीं हो सके।';

  @override
  String get hhTransactions => 'लेन-देन';

  @override
  String get hhRefresh => 'रीफ़्रेश करें';

  @override
  String get hhConfirm => 'लेन-देन की पुष्टि करें';

  @override
  String get hhDispute => 'लेन-देन पर आपत्ति करें';

  @override
  String get hhShowMap => 'नक्शे पर दिखाएँ';

  @override
  String get hhZoomIn => 'ज़ूम इन';

  @override
  String get hhZoomOut => 'ज़ूम आउट';

  @override
  String get hhDeviceLocation => 'डिवाइस की लोकेशन इस्तेमाल करें';

  @override
  String get hhDeviceError =>
      'डिवाइस की लोकेशन उपलब्ध नहीं है। नक्शे पर जगह चुनें।';

  @override
  String get hhChoosePoint => 'अपना पिकअप स्थान चुनें';

  @override
  String get hhHome => 'होम';

  @override
  String get hhProfile => 'प्रोफ़ाइल';

  @override
  String get hhWaste => 'ई-कचरा';

  @override
  String get hhLanguage => 'भाषा';

  @override
  String hhGreeting(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get hhPending => 'लंबित';

  @override
  String get hhAssigned => 'संग्रहकर्ता नियुक्त';

  @override
  String get hhAccepted => 'स्वीकृत';

  @override
  String get hhAwaiting => 'पुष्टि बाकी है';

  @override
  String get hhCompleted => 'पूरा हुआ';

  @override
  String get hhCancelled => 'रद्द';

  @override
  String get hhDisputed => 'आपत्ति दर्ज';

  @override
  String get hhDecisionError =>
      'लेन-देन अपडेट नहीं हुआ। रीफ़्रेश करके फिर कोशिश करें।';

  @override
  String get hhDataPrep => 'अपना उपकरण तैयार करें';

  @override
  String get hhBackup =>
      'ज़रूरी फ़ोटो और फ़ाइलों का बैकअप लें। जाँचें कि आप बैकअप खोल सकते हैं।';

  @override
  String get hhErase =>
      'खातों से साइन आउट करें, सिम और मेमोरी कार्ड निकालें और डेटा मिटाने के लिए निर्माता के निर्देश मानें।';

  @override
  String get hhShortNotes => 'पता और नोट मिलाकर 500 अक्षरों तक रखें।';

  @override
  String get hhImageError => 'फ़ोटो चुनने का विकल्प नहीं खुला।';

  @override
  String get hhReview => 'समीक्षा';

  @override
  String get hhScheduleStep => 'समय तय करें';

  @override
  String get hhLocationStep => 'स्थान';

  @override
  String get hhMaterialsStep => 'सामग्री';

  @override
  String get hhMissingPoint => 'नक्शे पर अपना पिकअप स्थान चुनें।';

  @override
  String get hhPinCenter => 'नक्शे के बीच में पिन लगाएँ';

  @override
  String get hhChoosePhoto => 'उपकरण की फ़ोटो चुनें';

  @override
  String hhDecisionTotal(String amount) {
    return 'कुल $amount';
  }

  @override
  String get hhMorning => 'सुबह';

  @override
  String get hhAfternoon => 'दोपहर';

  @override
  String get hhEvening => 'शाम';

  @override
  String get hhHeroTitle => 'रीसाइक्लिंग घर से शुरू होती है।';

  @override
  String get hhHeroHelp =>
      'घर से कबाड़ उठाने का समय तय करें या पुराने इलेक्ट्रॉनिक उपकरण सुरक्षित तरीके से सौंपना सीखें।';

  @override
  String get hhExplore => 'ScrapWise की सेवाएँ';

  @override
  String get hhActivity => 'मेरी गतिविधि';

  @override
  String get adminTitle => 'प्रशासन';

  @override
  String get adminOverview => 'प्लैटफ़ॉर्म का सार';

  @override
  String get adminUsers => 'उपयोगकर्ता';

  @override
  String get adminTraders => 'व्यापारी';

  @override
  String get adminCollectors => 'संग्रहकर्ता';

  @override
  String get adminInvites => 'निमंत्रण';

  @override
  String get adminAccount => 'खाता और सुरक्षा';

  @override
  String get adminActive => 'सक्रिय';

  @override
  String get adminApplications => 'स्वीकृति बाकी है';

  @override
  String get adminRejected => 'अस्वीकृत';

  @override
  String get adminSuspended => 'निलंबित';

  @override
  String get adminExpired => 'समाप्त';

  @override
  String get adminApprove => 'आवेदन मंज़ूर करें';

  @override
  String get adminReject => 'आवेदन अस्वीकार करें';

  @override
  String get adminReason => 'अस्वीकृति का कारण';

  @override
  String get adminRegistered => 'पंजीकरण की तारीख';

  @override
  String get adminTeam => 'व्यापारी की टीम';

  @override
  String get adminDate => 'अनुरोधित तारीख';

  @override
  String get adminAssignedBy => 'किसने सौंपा';

  @override
  String get adminInvite => 'निमंत्रण बनाएँ';

  @override
  String get adminSelectTrader => 'सक्रिय व्यापारी चुनें';

  @override
  String get adminDeliver =>
      'यह एक बार का कोड आमंत्रित व्यक्ति को निजी तौर पर दें। इसकी अवधि सात दिन है।';

  @override
  String get adminInviteConflict =>
      'खाता या निमंत्रण पहले से है, या व्यापारी योग्य नहीं है।';

  @override
  String get adminFailure => 'अनुरोध पूरा नहीं हो सका। फिर कोशिश करें।';

  @override
  String get adminSearch => 'नाम या मोबाइल से खोजें';

  @override
  String get adminAll => 'सभी';

  @override
  String get adminEmpty => 'कोई मेल खाता रिकॉर्ड नहीं';

  @override
  String get adminPrevious => 'पिछला पृष्ठ';

  @override
  String get adminNext => 'अगला पृष्ठ';

  @override
  String get adminHouseholds => 'पंजीकृत परिवार';

  @override
  String get adminSignOut => 'साइन आउट';

  @override
  String get traderInvitationTitle => 'व्यापारी का निमंत्रण सक्रिय करें';

  @override
  String get invitationSteps =>
      'सत्यापन कोड पाने के लिए निमंत्रण कोड और मोबाइल नंबर डालें।';

  @override
  String get invitationRequestOtp => 'सत्यापन कोड माँगें';

  @override
  String get invitationOtp => 'मोबाइल सत्यापन कोड';

  @override
  String get invitationWait =>
      'दूसरा सत्यापन कोड माँगने या आज़माने से पहले रुकें।';

  @override
  String get invitationCheckFailed =>
      'अपनी जानकारी, निमंत्रण और सत्यापन कोड जाँचें।';

  @override
  String get invitationActivated =>
      'आपका खाता सक्रिय है। मोबाइल नंबर और पासवर्ड से साइन इन करें।';

  @override
  String get businessAddress => 'व्यवसाय का पता';

  @override
  String get traderApplicationVerified =>
      'मोबाइल सत्यापित है। आपका आवेदन समीक्षा की प्रतीक्षा में है।';

  @override
  String get adminPickupOversight => 'पिकअप की निगरानी';

  @override
  String get adminPendingPickups => 'लंबित पिकअप';

  @override
  String get adminPendingTransactions => 'पुष्टि की प्रतीक्षा में लेन-देन';

  @override
  String get adminActiveTraders => 'सक्रिय व्यापारी';

  @override
  String get adminActiveCollectors => 'सक्रिय संग्रहकर्ता';

  @override
  String get priceIndicative =>
      'ये संदर्भ दरें हैं। तौल के दौरान अंतिम दर तय करें।';

  @override
  String get priceEmpty => 'सत्यापित संदर्भ दरें उपलब्ध नहीं हैं।';

  @override
  String get priceTraderBuying => 'व्यापारी की खरीद';

  @override
  String get priceTraderSelling => 'व्यापारी की बिक्री';

  @override
  String get priceHouseholdBuying => 'घरेलू खरीद की संदर्भ दर';

  @override
  String get priceStale => 'पिछली उपलब्ध दर';

  @override
  String pricePerKg(String rate) {
    return '₹$rate/किग्रा';
  }

  @override
  String get priceManagement => 'दैनिक बाज़ार दरें';

  @override
  String get priceRecord => 'बाज़ार दर दर्ज करें';

  @override
  String get priceGrade => 'गुणवत्ता श्रेणी';

  @override
  String get priceMarket => 'बाज़ार या इलाका';

  @override
  String get priceSource => 'स्रोत का नाम';

  @override
  String get priceObserved => 'अवलोकन का समय (ISO 8601)';

  @override
  String get priceReason => 'कारण';

  @override
  String get priceReports => 'दर रिपोर्ट';

  @override
  String get priceHistory => 'दर इतिहास';

  @override
  String get priceApprove => 'सत्यापित करें और प्रकाशित करें';

  @override
  String get priceReject => 'रिपोर्ट अस्वीकार करें';

  @override
  String get priceCorrect => 'दर सुधारें';

  @override
  String get priceInvalid => 'मान्य मान दर्ज करें';

  @override
  String get collectionOpportunities => 'पात्र संग्रह अनुरोध';

  @override
  String get collectionAssign => 'संग्रहकर्ता नियुक्त करें';

  @override
  String get collectionLocalityPoints =>
      'मानचित्र पर इलाके के संदर्भ बिंदु दिखते हैं।';

  @override
  String get collectionWeigh => 'संग्रह दर्ज करें';

  @override
  String get collectionWeight => 'मापा गया वजन (किग्रा)';

  @override
  String get collectionRate => 'प्रति किग्रा सहमत दर';

  @override
  String get collectionIntelligence => 'संग्रह विश्लेषण';

  @override
  String get collectionDemand => 'लंबित वास्तविक मांग';

  @override
  String get collectionClusters => 'संग्रहीत DBSCAN समूह';

  @override
  String get collectionDemo => 'नमूना पूर्वानुमान — कृत्रिम डेटा';

  @override
  String get collectionAllSlots => 'सभी समय खंड';

  @override
  String collectionWeightValue(String weight) {
    return '$weight किग्रा';
  }

  @override
  String get adminSuspendUser => 'खाता निलंबित करें';

  @override
  String get adminReactivateUser => 'खाता फिर सक्रिय करें';

  @override
  String get adminServiceProfile => 'सत्यापित सेवा प्रोफ़ाइल';

  @override
  String get platformRecoveryPartners => 'ई-कचरा पुनर्प्राप्ति भागीदार';

  @override
  String get platformAudit => 'ऑडिट इतिहास';

  @override
  String get platformReports => 'संग्रह रिपोर्ट';

  @override
  String get platformDisplayName => 'प्रदर्शन नाम';

  @override
  String get platformCategory => 'श्रेणी';

  @override
  String get platformNotes => 'टिप्पणियाँ और मार्गदर्शन';

  @override
  String get platformAuthorization => 'प्राधिकरण संदर्भ';

  @override
  String get platformRecycler => 'पुनर्चक्रणकर्ता';

  @override
  String get platformRefurbisher => 'नवीनीकरणकर्ता';

  @override
  String get platformCollectionCenter => 'संग्रह केंद्र';

  @override
  String get platformVerified => 'सत्यापित';

  @override
  String get platformOutcomes => 'लेन-देन के परिणाम';

  @override
  String get platformAdd => 'जोड़ें';

  @override
  String platformDays(String days) {
    return '$days दिन';
  }

  @override
  String get priceEvidence => 'स्रोत संदर्भ (वैकल्पिक)';

  @override
  String get collectionMapUnavailable => 'मानचित्र की टाइलें उपलब्ध नहीं हैं।';

  @override
  String pricePublishedAt(String when) {
    return '$when को प्रकाशित';
  }

  @override
  String get collectionForecastMapUnavailable =>
      'इन नमूना इलाकों के लिए मानचित्र परत उपलब्ध नहीं है।';

  @override
  String collectionDemandCount(String count) {
    return '$count लंबित अनुरोध';
  }

  @override
  String get collectionDemandLegend =>
      'गहरे क्षेत्र अधिक लंबित संग्रह अनुरोध दिखाते हैं।';

  @override
  String collectionRefreshed(String when) {
    return 'आखिरी बार $when पर ताज़ा किया गया';
  }

  @override
  String get adminUserManagement => 'उपयोगकर्ता प्रबंधन';

  @override
  String get adminTraderManagement => 'व्यापारी प्रबंधन';

  @override
  String get adminCollectorManagement => 'संग्रहकर्ता प्रबंधन';

  @override
  String get adminPickupManagement => 'संग्रह अनुरोध प्रबंधन';

  @override
  String get adminMaterialManagement => 'सामग्री प्रबंधन';

  @override
  String get adminLocalityManagement => 'इलाका प्रबंधन';

  @override
  String get adminEwasteManagement => 'ई-कचरा प्रबंधन';

  @override
  String get adminReportsAnalytics => 'रिपोर्ट और विश्लेषण';

  @override
  String get adminModuleRestricted =>
      'आपके खाते को इस मॉड्यूल की अनुमति नहीं है।';

  @override
  String get adminPlatformUnavailable =>
      'कनेक्टेड API में प्लेटफ़ॉर्म सुविधाएँ उपलब्ध नहीं हैं। FastAPI संस्करण और API पता जाँचें।';

  @override
  String get adminOpenPriceManagement => 'बाज़ार दरों का प्रबंधन करें';

  @override
  String get priceEffectiveDate =>
      'प्रभावी तारीख चुनें (डिफ़ॉल्ट: बल्लारी में आज)';

  @override
  String priceEffectiveDateValue(String date) {
    return 'प्रभावी तारीख: $date';
  }

  @override
  String get collectionRunCluster => 'DBSCAN चलाएँ';

  @override
  String get collectionRunClusterConfirm =>
      'सभी पात्र लंबित पिकअप को समूहित करके नया परिणाम सहेजें?';

  @override
  String get priceCategoryPaper => 'कागज़';

  @override
  String get priceCategoryPlastic => 'प्लास्टिक';

  @override
  String get priceCategoryMetal => 'धातु';

  @override
  String get priceCategoryGlass => 'काँच';

  @override
  String get priceCategoryTextile => 'कपड़ा';

  @override
  String get priceCategoryOther => 'अन्य';

  @override
  String get priceReviewBatch => 'दैनिक दरों की समीक्षा';

  @override
  String get pricePublishBatch => 'दैनिक दरें प्रकाशित करें';

  @override
  String get priceBatchPublished => 'दैनिक दरें प्रकाशित हुईं।';

  @override
  String get priceBatchConflict => 'दरें बदल गई हैं। ताज़ा करके नई दरें देखें।';

  @override
  String get priceDraft => 'अप्रकाशित बदलाव';

  @override
  String get priceDiscard => 'बदलाव हटाएँ';

  @override
  String get priceAdvanced => 'उन्नत दर विकल्प';

  @override
  String get priceStage => 'बाज़ार का चरण';

  @override
  String get priceOnlyChanged => 'केवल बदली दरें';

  @override
  String get priceUnavailable => 'प्रकाशित दर उपलब्ध नहीं';

  @override
  String pricePrevious(String rate) {
    return 'पिछली: $rate';
  }

  @override
  String get priceMarketIntelligence => 'बाज़ार विश्लेषण';

  @override
  String get adminActivityLogs => 'गतिविधि लॉग';

  @override
  String get intelForecast => 'पूर्वानुमान';

  @override
  String get intelNoise => 'DBSCAN शोर';

  @override
  String get intelUnclustered => 'बिना समूह';

  @override
  String get intelEligible => 'मानचित्र योग्य अनुरोध';

  @override
  String get intelInvalid => 'अमान्य निर्देशांक';

  @override
  String get intelGridLegend => 'लगभग 250 मीटर के हर खंड में लंबित अनुरोध';

  @override
  String get intelNoMappedDemand =>
      'इन फ़िल्टरों से कोई मानचित्र योग्य लंबित अनुरोध नहीं मिला।';

  @override
  String get intelNoRun =>
      'कोई समूह रन उपलब्ध नहीं है। बिना समूह वाले बिंदु दिखाए गए हैं।';

  @override
  String get intelNoEligible => 'इस चयन में कोई योग्य मानचित्र बिंदु नहीं है।';

  @override
  String get intelNoCluster =>
      'कोई समूह नहीं मिला। शोर और बिना समूह की संख्या देखें। समूह के लिए पर्याप्त संगत पास के अनुरोध ज़रूरी हैं।';

  @override
  String get intelMaterialDemand => 'सामग्री के अनुसार अनुरोध';

  @override
  String get intelParametersUnavailable => 'इस रन के मापदंड दर्ज नहीं हैं।';

  @override
  String intelRunSize(String count) {
    return 'मूल रन का आकार: $count';
  }

  @override
  String get intelLocalityForecast => 'इलाके के अनुसार पूर्वानुमान';

  @override
  String get intelMaterialForecast => 'सामग्री के अनुसार पूर्वानुमान';

  @override
  String get intelHistoricalForecast => 'ऐतिहासिक नमूना पूर्वानुमान';

  @override
  String get intelUpcomingDemo => 'आगामी नमूना पूर्वानुमान';

  @override
  String get intelWeeklyOnly =>
      'केवल साप्ताहिक कुल। दैनिक मान उपलब्ध नहीं हैं।';

  @override
  String get intelForecastTotal => 'कुल पूर्वानुमान';

  @override
  String get intelForecastTable => 'क्रमबद्ध करने योग्य पूर्वानुमान तालिका';

  @override
  String get commandIntelligence => 'विश्लेषण';

  @override
  String get commandOperations => 'संचालन';

  @override
  String get commandPlatform => 'प्लेटफ़ॉर्म प्रबंधन';

  @override
  String get commandSettings => 'सेटिंग्स';

  @override
  String get commandGeospatial => 'भौगोलिक विश्लेषण';

  @override
  String get commandPredictive => 'पूर्वानुमान विश्लेषण';

  @override
  String get commandCollections => 'संग्रह विश्लेषण';

  @override
  String get commandPerformance => 'मॉडल प्रदर्शन';

  @override
  String get commandQuality => 'डेटा गुणवत्ता';

  @override
  String get commandSidebar => 'साइडबार बदलें';

  @override
  String get commandBias => 'पूर्वानुमान पक्षपात';

  @override
  String get commandSample => 'नमूना आकार';

  @override
  String get commandTargetCaveat =>
      'कृत्रिम मूल्यांकन। लक्ष्य और वर्तमान दर्ज मान में 100% मेल है।';

  @override
  String get commandActualPredicted => 'वास्तविक और अनुमानित';

  @override
  String get commandResiduals => 'पूर्वानुमान अवशेष';

  @override
  String get commandActualKg => 'वास्तविक (किग्रा)';

  @override
  String get commandPredictedKg => 'अनुमानित (किग्रा)';

  @override
  String get commandResidualKg => 'अवशेष (किग्रा)';

  @override
  String get commandMissingSchedule => 'पिकअप समय अनुपलब्ध';

  @override
  String get commandUnverifiedLocalities => 'असत्यापित पिकअप इलाका';

  @override
  String get commandConfirmedValue => 'पुष्ट मूल्य (INR)';

  @override
  String get commandRecovered => 'पुष्ट प्राप्त वजन';

  @override
  String get commandVolatility => 'दर की अस्थिरता';

  @override
  String get commandChange => 'अवधि में बदलाव';

  @override
  String get priceSearchMaterials => 'कबाड़ सामग्री खोजें';

  @override
  String priceChangedCount(int count) {
    return 'बदली गई सामग्री: $count';
  }

  @override
  String get hhHomePending => 'लंबित पिकअप';

  @override
  String get hhHomeCollections => 'पुष्ट संग्रह';

  @override
  String get hhHomeValue => 'पुष्ट मूल्य';

  @override
  String get hhHomePriceUpdated => 'मूल्य सूची अपडेट';

  @override
  String get hhHomeCurrent => 'वर्तमान दरें';

  @override
  String get hhHomeUnavailable => 'उपलब्ध नहीं';

  @override
  String get hhHomeImpact => 'आपका पुनर्चक्रण योगदान';

  @override
  String get hhHomeWeight => 'प्राप्त सामग्री का वजन';

  @override
  String get hhHomeAllPrices => 'सभी दरें देखें';

  @override
  String get hhHomeAllActivity => 'सभी गतिविधियाँ देखें';

  @override
  String get hhHomeRateNote =>
      'अंतिम राशि मापे गए वजन, सामग्री की गुणवत्ता और सहमत दर पर निर्भर करती है।';

  @override
  String get hhHomeRequested => 'पिकअप का अनुरोध';

  @override
  String get hhHomeConfirmed => 'लेनदेन पुष्ट';

  @override
  String get hhHomeMore => 'और देखें';

  @override
  String get hhHomePriceDate => 'प्रभावी तिथि';

  @override
  String get traderDeskWorkspace => 'व्यापारी कार्यक्षेत्र';

  @override
  String get traderDeskManagement => 'संग्रह प्रबंधन';

  @override
  String get traderDeskTeam => 'मेरे संग्रहकर्ता';

  @override
  String get traderDeskMarket => 'बाज़ार जानकारी';

  @override
  String get traderDeskAnalytics => 'व्यवसाय विश्लेषण';

  @override
  String get traderDeskProfile => 'व्यवसाय प्रोफ़ाइल';

  @override
  String get traderDeskSetup =>
      'सेवा क्षेत्रों और सामग्रियों के सत्यापन के लिए व्यवस्थापक से संपर्क करें।';

  @override
  String get traderDeskDemand => 'क्षेत्रवार पात्र अनुरोध';

  @override
  String get traderDeskCoverage => 'सत्यापित सेवा क्षेत्र';

  @override
  String get traderDeskAssigned => 'सौंपे गए संग्रह';

  @override
  String get traderDeskUnknown =>
      'व्यापारियों को संग्रहित क्लस्टर निर्देशांक उपलब्ध नहीं हैं।';

  @override
  String get traderDeskWorkload => 'सक्रिय कार्य';

  @override
  String get traderDeskPayout => 'पुष्ट घरेलू भुगतान';

  @override
  String get traderDeskMaterial => 'सामग्री';

  @override
  String get traderDeskWeekly => 'साप्ताहिक संग्रह';

  @override
  String get traderDeskMonthly => 'मासिक संग्रह';

  @override
  String get traderDeskWelcome =>
      'संग्रह की योजना बनाएँ, सत्यापित बाज़ार दरें देखें और अपनी टीम का समन्वय करें।';

  @override
  String get traderDeskCodeCopied => 'निमंत्रण कोड कॉपी किया गया';

  @override
  String get inventoryTitle => 'कबाड़ भंडार';

  @override
  String get inventoryMonitor => 'भंडार निगरानी';

  @override
  String get inventoryStock => 'भंडार का अवलोकन';

  @override
  String get inventoryAwaiting => 'प्राप्ति बाकी';

  @override
  String get inventoryIn => 'भंडार में आवक';

  @override
  String get inventoryOut => 'भंडार से जावक';

  @override
  String get inventoryAdjust => 'समायोजन';

  @override
  String get inventoryQuantity => 'मात्रा (किग्रा)';

  @override
  String get inventorySale => 'बाहरी बिक्री';

  @override
  String get inventoryTransfer => 'स्थानांतरण';

  @override
  String get inventoryHandover => 'पुनर्चक्रण के लिए सौंपना';

  @override
  String get inventoryAdd => 'बढ़ाएँ';

  @override
  String get inventoryRemove => 'घटाएँ';

  @override
  String get inventoryEstimate => 'अनुमानित पुनर्बिक्री मूल्य';

  @override
  String get inventoryProcurement => 'खरीद संदर्भ मूल्य';

  @override
  String get inventoryReconcile => 'मिलान आवश्यक';

  @override
  String get inventoryCoverageRequest => 'सेवा क्षेत्र का अनुरोध';

  @override
  String get inventoryLocalityDemand => 'क्षेत्रवार अनुरोध';

  @override
  String get inventorySelectedDate => 'आवक या जावक की तारीख';

  @override
  String get inventoryReference => 'गंतव्य या स्रोत संदर्भ';

  @override
  String get inventoryTrends => 'भंडार बदलाव का रुझान';

  @override
  String get traderDemandGrid =>
      'लगभग 1 किमी के क्षेत्र में पात्र पिकअप अनुरोध';

  @override
  String get traderLegacyCoverage =>
      'इस पुराने व्यापारी प्रोफ़ाइल का सेवा क्षेत्र स्वीकृत नहीं है। व्यवसाय प्रोफ़ाइल में अधूरे क्षेत्र और सामग्री देखें।';

  @override
  String get collectorHistory => 'इतिहास';

  @override
  String get collectorEmpty => 'अभी कोई पिकअप नहीं सौंपा गया है।';

  @override
  String get collectorCall => 'घर पर कॉल करें';

  @override
  String get collectorDirections => 'रास्ता देखें';

  @override
  String get collectorCollect => 'कबाड़ इकट्ठा करें';

  @override
  String get collectorComplete => 'संग्रह पूरा करें';

  @override
  String get collectorSubmitted =>
      'संग्रह दर्ज हुआ। घर की पुष्टि का इंतज़ार है।';

  @override
  String get collectorConflict =>
      'यह पिकअप पहले ही दर्ज है। वापस जाकर रीफ़्रेश करें।';

  @override
  String get collectorConfirmed => 'पुष्टि हुई';

  @override
  String get collectorReceiptRecorded => 'व्यापारी की प्राप्ति दर्ज है';

  @override
  String get householdRewards => 'घरेलू पुरस्कार';

  @override
  String get simulatedRewardBalance => 'सिमुलेटेड पुरस्कार क्रेडिट शेष';

  @override
  String get rewardHistory => 'पुरस्कार इतिहास';

  @override
  String get availableCoupons => 'उपलब्ध कूपन';

  @override
  String get platformFees => 'प्लेटफ़ॉर्म शुल्क';

  @override
  String get revenueManagement => 'राजस्व प्रबंधन';

  @override
  String get rewardsManagement => 'पुरस्कार प्रबंधन';

  @override
  String get rewardCreditDisclosure =>
      'केवल सिमुलेटेड प्रचार क्रेडिट। नकद निकासी, स्थानांतरण या बाहरी वाउचर नहीं।';

  @override
  String get updatePlatformFee => 'प्लेटफ़ॉर्म शुल्क बदलें';

  @override
  String get feePerCompletedPickup => 'प्रति पूर्ण पिकअप शुल्क (INR)';

  @override
  String get changeReason => 'परिवर्तन का कारण';

  @override
  String get recordManualPayment => 'मैन्युअल भुगतान दर्ज करें';

  @override
  String get traderId => 'व्यापारी आईडी';

  @override
  String get amountInr => 'राशि (INR)';

  @override
  String get paymentReference => 'भुगतान संदर्भ';

  @override
  String get notesOptional => 'टिप्पणियाँ (वैकल्पिक)';

  @override
  String get record => 'दर्ज करें';

  @override
  String get campaign => 'अभियान';

  @override
  String get coupon => 'कूपन';

  @override
  String get activeStatus => 'सक्रिय';

  @override
  String get inactiveStatus => 'निष्क्रिय';

  @override
  String get activate => 'सक्रिय करें';

  @override
  String get deactivate => 'निष्क्रिय करें';

  @override
  String get feeConfiguration => 'शुल्क सेटिंग';

  @override
  String get manualPaymentHistory => 'मैन्युअल भुगतान इतिहास';

  @override
  String get noPaymentRecords => 'कोई भुगतान रिकॉर्ड नहीं।';

  @override
  String get outstandingTraderBalances => 'बकाया व्यापारी शेष';

  @override
  String get noOutstandingBalances => 'कोई बकाया शेष नहीं।';

  @override
  String get assessedRevenue => 'आंकलित राजस्व';

  @override
  String get genuinelyPaid => 'वास्तव में भुगतान';

  @override
  String get outstandingBalance => 'बकाया';

  @override
  String get completedPickups => 'पूर्ण पिकअप';

  @override
  String get feeAssessments => 'शुल्क आंकलन';

  @override
  String get paymentRecords => 'भुगतान रिकॉर्ड';

  @override
  String get reverse => 'वापस करें';

  @override
  String get redeem => 'रिडीम करें';

  @override
  String get noCouponsAvailable => 'कोई कूपन उपलब्ध नहीं।';

  @override
  String get noRewardActivity => 'अभी कोई पुरस्कार गतिविधि नहीं।';

  @override
  String get noRewardsIssued => 'कोई पुरस्कार जारी नहीं।';

  @override
  String get noCouponRedemptions => 'कोई कूपन रिडेम्प्शन नहीं।';

  @override
  String get couponRedemptionHistory => 'कूपन रिडेम्प्शन इतिहास';

  @override
  String get currentFee => 'वर्तमान शुल्क';

  @override
  String get eligibleFor => 'इसके लिए पात्र';

  @override
  String get expiresAt => 'समाप्ति';

  @override
  String get expiredCoupons => 'समाप्त कूपन';

  @override
  String get noExpiredCoupons => 'कोई समाप्त कूपन नहीं।';

  @override
  String get redeemedStatus => 'रिडीम किया गया';

  @override
  String get reversedStatus => 'वापस किया गया';

  @override
  String get redemptionHistory => 'रिडेम्प्शन इतिहास';

  @override
  String get noRedemptionHistory => 'कोई कूपन रिडेम्प्शन नहीं।';

  @override
  String get campaigns => 'अभियान';

  @override
  String get noCampaigns => 'कोई अभियान नहीं।';

  @override
  String get edit => 'संपादित करें';

  @override
  String get inactiveUntilVerified => 'सत्यापित होने तक निष्क्रिय';

  @override
  String get couldLoadCampaigns => 'अभियान लोड नहीं हो सके।';

  @override
  String get couldLoadFeeConfiguration => 'शुल्क सेटिंग लोड नहीं हो सकी।';

  @override
  String get feePerPickup => 'प्रति पिकअप शुल्क';

  @override
  String get assessed => 'आंकलित';

  @override
  String get paid => 'भुगतान';

  @override
  String get feeAssessmentHistory => 'शुल्क आंकलन इतिहास';

  @override
  String get noFeeAssessments => 'अभी कोई शुल्क आंकलन नहीं।';

  @override
  String get paymentHistory => 'भुगतान इतिहास';

  @override
  String get noRecordedPayments => 'कोई दर्ज भुगतान नहीं।';

  @override
  String get recordedPayment => 'दर्ज भुगतान';

  @override
  String get transaction => 'लेनदेन';

  @override
  String get simulatedBalance => 'सिमुलेटेड शेष';

  @override
  String get totalEarned => 'कुल अर्जित';

  @override
  String get totalRedeemed => 'कुल रिडीम';

  @override
  String get couldNotLoadRewards => 'पुरस्कार लोड नहीं हो सके।';

  @override
  String get couldNotLoadRevenue => 'राजस्व लोड नहीं हो सका।';

  @override
  String get rewardCredit => 'पुरस्कार क्रेडिट';

  @override
  String get couldNotLoadPayments => 'भुगतान लोड नहीं हो सके।';

  @override
  String get noMonthlyAnalytics => 'कोई मासिक विश्लेषण नहीं।';

  @override
  String get monthlyAssessedRevenue => 'मासिक आंकलित राजस्व';

  @override
  String get monthlyCollectedRevenue => 'मासिक संग्रहित राजस्व';

  @override
  String get paymentDate => 'भुगतान तिथि';

  @override
  String get eligibleServices => 'पात्र सेवाएँ';

  @override
  String get save => 'सहेजें';

  @override
  String get create => 'बनाएँ';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get reversalReason => 'वापसी का कारण';

  @override
  String get reversePayment => 'भुगतान वापस करें';

  @override
  String get editRewardCampaign => 'पुरस्कार अभियान संपादित करें';

  @override
  String get createRewardCampaign => 'पुरस्कार अभियान बनाएँ';

  @override
  String get campaignKey => 'अभियान कुंजी';

  @override
  String get campaignName => 'अभियान नाम';

  @override
  String get description => 'विवरण';

  @override
  String get rewardAmount => 'पुरस्कार (INR)';

  @override
  String get editCoupon => 'कूपन संपादित करें';

  @override
  String get createCoupon => 'कूपन बनाएँ';

  @override
  String get couponCode => 'कूपन कोड';

  @override
  String get couponName => 'कूपन नाम';

  @override
  String get discountType => 'छूट प्रकार';

  @override
  String get percentage => 'प्रतिशत';

  @override
  String get fixedPromotionalValue => 'निश्चित प्रचार मूल्य';

  @override
  String get discountValue => 'छूट मूल्य';

  @override
  String get totalUsageLimit => 'कुल उपयोग सीमा (वैकल्पिक)';

  @override
  String get perUserLimit => 'प्रति उपयोगकर्ता सीमा';

  @override
  String get eligibleScrapWiseService => 'पात्र ScrapWise सेवा';

  @override
  String get chooseExpiryDate => 'समाप्ति तिथि चुनें';

  @override
  String get enterValidFee =>
      'वैध गैर-ऋणात्मक शुल्क और परिवर्तन कारण दर्ज करें।';

  @override
  String get platformFeeUpdated => 'प्लेटफ़ॉर्म शुल्क अपडेट हुआ।';

  @override
  String get couldNotUpdateFee => 'प्लेटफ़ॉर्म शुल्क अपडेट नहीं हो सका।';

  @override
  String get paymentRequiredFields =>
      'व्यापारी, सकारात्मक राशि और भुगतान संदर्भ आवश्यक हैं।';

  @override
  String get paymentDateFuture => 'भुगतान तिथि भविष्य में नहीं हो सकती।';

  @override
  String get manualPaymentRecorded => 'मैन्युअल भुगतान दर्ज हुआ।';

  @override
  String get couldNotRecordPayment =>
      'भुगतान दर्ज नहीं हो सका। शेष और संदर्भ जांचें।';

  @override
  String get couldNotChangeCoupon => 'कूपन स्थिति नहीं बदली जा सकी।';

  @override
  String get couldNotChangeCampaign => 'अभियान स्थिति नहीं बदली जा सकी।';

  @override
  String get couldNotReversePayment => 'भुगतान वापस नहीं हो सका।';

  @override
  String get enterValidCampaign => 'वैध अभियान विवरण और पुरस्कार दर्ज करें।';

  @override
  String get ewasteActivationEvidence =>
      'ई-वेस्ट चैंपियन को सत्यापित संग्रह प्रमाण चाहिए।';

  @override
  String get couldNotUpdateCampaign => 'अभियान अपडेट नहीं हो सका।';

  @override
  String get couldNotCreateCampaign => 'अभियान नहीं बन सका।';

  @override
  String get enterValidCoupon => 'वैध कूपन मूल्य और पात्रता दर्ज करें।';

  @override
  String get couldNotUpdateCoupon => 'कूपन अपडेट नहीं हो सका।';

  @override
  String get couldNotCreateCoupon => 'कूपन नहीं बन सका।';

  @override
  String get notProvided => 'उपलब्ध नहीं';

  @override
  String get pickupBookingType => 'बुकिंग का प्रकार';

  @override
  String get societyBooking => 'सोसायटी पिकअप';

  @override
  String get societyBookingHelp =>
      'एक आयोजक पूरे समूह के लिए एक पिकअप बुक करके कुल भुगतान की पुष्टि करता है।';

  @override
  String get convenienceFee => 'सुविधा शुल्क';

  @override
  String get netPayout => 'शुद्ध भुगतान';

  @override
  String get pickupFeeHelp =>
      'परिवार के संग्रह की पुष्टि करने पर कबाड़ के मूल्य से यह शुल्क एक बार कटेगा। मूल्य शुल्क के बराबर या उससे कम होने पर शुल्क नहीं लगेगा।';

  @override
  String get pickupFeeChanged =>
      'शुल्क बदल गया है। दोबारा भेजने से पहले नई राशि जाँचें।';

  @override
  String get feeSettlements => 'शुल्क निपटान';

  @override
  String get traderCharge => 'प्रति पिकअप व्यापारी शुल्क';

  @override
  String get withheldFees => 'भुगतान से काटा गया शुल्क';

  @override
  String get legacyTraderFee => 'पुराने व्यापारी शुल्क';

  @override
  String get settlementDue => 'भेजी जाने वाली राशि';

  @override
  String get feeSettlementHelp =>
      'व्यापारी परिवार के भुगतान से काटा गया शुल्क ScrapWise को भेजता है। व्यापारी और कलेक्टर पर कोई अतिरिक्त शुल्क नहीं है। भुगतान मैन्युअल रूप से दर्ज होते हैं।';

  @override
  String get grossScrapValue => 'कबाड़ का कुल मूल्य';
}
