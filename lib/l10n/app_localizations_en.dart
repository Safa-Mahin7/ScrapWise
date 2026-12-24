// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'ScrapWise';

  @override
  String get tagline => 'Smart Scrap. Cleaner Future.';

  @override
  String get selectLanguage => 'Select Your Language';

  @override
  String get continueButton => 'Continue';

  @override
  String get signIn => 'Sign In';

  @override
  String get createAccount => 'Create Account';

  @override
  String get mobileNumber => 'Mobile Number';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get noAccount => 'Don\'t have an account?';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get authPendingTitle => 'Authentication Pending';

  @override
  String get authPendingMessage =>
      'Backend authentication integration is in progress. Sign-in functionality will be available once the FastAPI service is connected.';

  @override
  String get ok => 'OK';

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
  String get loading => 'Loading…';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get retryButton => 'Retry';

  @override
  String get welcomeTo => 'Welcome to';

  @override
  String get appDescription =>
      'Connecting households, collectors and traders for a smarter, greener tomorrow.';

  @override
  String get mobileHint => 'Enter your mobile number';

  @override
  String get passwordHint => 'Enter your password';

  @override
  String get signInToAccount => 'Sign in to your account';

  @override
  String get dontHaveAccount => 'Don\'t have an account? Create one';

  @override
  String get selfRegisterNote =>
      'Only Household users can self-register. Collector and Trader accounts are activated through controlled onboarding.';

  @override
  String get fullName => 'Full Name';

  @override
  String get locality => 'Locality';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get nameHint => 'Enter your full name';

  @override
  String get localityHint => 'Enter your locality';

  @override
  String get passwordCreateHint => 'Create a password';

  @override
  String get confirmPasswordHint => 'Re-enter your password';

  @override
  String get nameRequired => 'Please enter your full name';

  @override
  String get localityRequired => 'Please enter your locality';

  @override
  String get mobileRequired => 'Please enter your mobile number';

  @override
  String get mobileInvalid => 'Enter a valid 10-digit number';

  @override
  String get passwordRequired => 'Please enter your password';

  @override
  String get passwordTooShort => 'Password must be at least 10 characters';

  @override
  String get confirmPasswordRequired => 'Please confirm your password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get authUnavailable =>
      'Sign-in isn\'t available until the authentication service is connected. No account session was created.';

  @override
  String get forgotPasswordTitle => 'Reset your password';

  @override
  String get forgotPasswordHelp =>
      'Enter the mobile number for your account. If it has a password, a verification code will be requested. Google-only accounts should use Continue with Google.';

  @override
  String get recoveryDeliveryNotice =>
      'For privacy, this message is the same for every number. If you do not receive a code, sign in with Google if your account uses Google.';

  @override
  String get sendCode => 'Continue';

  @override
  String get otpTitle => 'Verify your phone';

  @override
  String get otpCode => 'Verification code';

  @override
  String get otpCodeHint => 'Enter the 6-digit code';

  @override
  String get otpCodeRequired => 'Enter the 6-digit code';

  @override
  String get otpNotSentMessage =>
      'This screen is ready for phone verification, but no code has been sent or verified because the authentication backend is not connected.';

  @override
  String get verificationUnavailable =>
      'Verification isn\'t available until the authentication backend is connected. Nothing has been verified.';

  @override
  String get resendCode => 'Resend code';

  @override
  String get verifyCode => 'Verify code';

  @override
  String get newPasswordTitle => 'Create a new password';

  @override
  String get newPasswordHelp =>
      'Choose a password with at least 10 characters. Your other sessions will be signed out.';

  @override
  String get newPassword => 'New Password';

  @override
  String get confirmNewPassword => 'Confirm New Password';

  @override
  String get changeMobileTitle => 'Change mobile number';

  @override
  String get changeMobileHelp =>
      'Confirm your identity with your current password or Google, then verify the new number by SMS. You will need to sign in again.';

  @override
  String get currentMobile => 'Current mobile number';

  @override
  String get newMobileNumber => 'New mobile number';

  @override
  String get collectorInvitationTitle => 'Activate collector invitation';

  @override
  String get collectorInvitationHelp =>
      'Collector access requires a valid invitation. This form does not create public collector accounts.';

  @override
  String get invitationCode => 'Invitation code';

  @override
  String get invitationCodeRequired => 'Enter your invitation code';

  @override
  String get activateInvitation => 'Activate invitation';

  @override
  String get collectorInvitationRequiredNote =>
      'Collector activation requires server-side invitation verification. No invitation has been checked.';

  @override
  String get traderApplicationTitle => 'Trader business application';

  @override
  String get traderApplicationHelp =>
      'Submit a business application for review. Trader privileges are not granted automatically.';

  @override
  String get businessName => 'Business name';

  @override
  String get businessNameRequired => 'Please enter your business name';

  @override
  String get submitApplication => 'Submit application';

  @override
  String get pendingApprovalTitle => 'Trader approval review';

  @override
  String get pendingApprovalHelp =>
      'Trader access is granted only after an application is reviewed. No application has been submitted from this screen.';

  @override
  String get illustrativeStatus =>
      'Example status: Pending review. No application is linked to this device.';

  @override
  String get approvalInfo => 'View approval information';

  @override
  String get collectorInviteLink => 'Have a collector invitation?';

  @override
  String get traderApplicationLink => 'Apply as a trader';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get phoneChangeAction => 'Send verification code';

  @override
  String get accountSettings => 'Account Settings';

  @override
  String get changeMobileAction => 'Change Mobile Number';

  @override
  String get mobileChangeReauth =>
      'Re-enter your password or continue with Google to confirm it is you.';

  @override
  String get mobileChangeConflict =>
      'This number is already in use or another mobile change is pending.';

  @override
  String get mobileChangeSuccess =>
      'Mobile number changed. Sign in again with the new number.';

  @override
  String get passwordResetSuccess =>
      'Password changed. Sign in with your new password.';

  @override
  String get sessionExpired =>
      'Your session expired. Sign in again to continue.';

  @override
  String get smsDeliveryUnavailable =>
      'The SMS service is temporarily unavailable. No verification code was sent.';

  @override
  String get previewNewPassword => 'Preview new password form';

  @override
  String get accountCreationUnavailable =>
      'Account creation isn\'t available until the authentication service is connected. No account was created.';

  @override
  String get applicationUnavailable =>
      'Application submission is unavailable until the backend is connected. No application was submitted.';

  @override
  String get passwordResetUnavailable =>
      'Password reset could not be completed. Request a new verification code and try again.';

  @override
  String get mobileAlreadyRegistered =>
      'This mobile number is already registered.';

  @override
  String get registrationDetailsInvalid =>
      'Please check your details and try again.';

  @override
  String get smsUnavailable =>
      'SMS verification is temporarily unavailable. No account was activated. Please try again later.';

  @override
  String get authNetworkUnavailable =>
      'Cannot connect to the authentication service. Check your connection.';

  @override
  String get otpInvalid => 'The code is invalid, expired, or already used.';

  @override
  String get otpRateLimited =>
      'Too many requests or attempts. Please wait and try again.';

  @override
  String get verificationWorkflowUnavailable =>
      'This verification workflow is not connected yet.';

  @override
  String get verificationWorkflowNotice =>
      'This verification workflow is not integrated yet.';

  @override
  String get otpRequestAccepted =>
      'If eligible, your code request was accepted by the SMS provider. Delivery may take a moment.';

  @override
  String get mobileVerified => 'Mobile number verified. Please sign in.';

  @override
  String get mobileMissing =>
      'Mobile number is missing. Please register again.';

  @override
  String get accountStatusChanged =>
      'Account status changed. Please try again.';

  @override
  String get verificationFailed => 'Verification failed. Please try again.';

  @override
  String get requestingCode => 'Requesting code...';

  @override
  String resendCodeCountdown(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get orContinueWithGoogle => 'Or continue with Google';

  @override
  String get orContinueWithMobile =>
      'Or create an account with mobile and password';

  @override
  String get googleSignupHelp =>
      'A verified mobile number is required to activate your Household account.';

  @override
  String get useMobilePasswordInstead => 'Use mobile and password instead';

  @override
  String get googleAccountNotLinked =>
      'This Google account is not linked to ScrapWise. Sign up or link it to an existing account.';

  @override
  String get googleAccountUnavailable =>
      'This account is not active or its mobile number is not verified.';

  @override
  String get googleSignInFailed =>
      'Google sign-in could not be completed. Please try again.';

  @override
  String get googleConfigurationMissing =>
      'Google sign-in is not configured for this app. Contact support.';

  @override
  String get googleIdentityInvalid =>
      'Google sign-in expired or could not be verified. Please try again.';

  @override
  String get googleVerificationUnavailable =>
      'Google verification is temporarily unavailable. Please try again later.';

  @override
  String get googleAccountConflict =>
      'This mobile number or Google identity already belongs to an account. Sign in with your existing method.';

  @override
  String get linkGoogleTitle => 'Link your Google account';

  @override
  String get linkGoogleHelp =>
      'Enter your mobile number and password to confirm ownership before linking Google.';

  @override
  String get linkGoogleAccount => 'Link Google to an existing account';

  @override
  String get googleLinkSuccess =>
      'Google account linked. You can now sign in with Google.';

  @override
  String get reauthenticationFailed =>
      'The password is incorrect. Google was not linked.';

  @override
  String get loginInvalid => 'Invalid mobile number or password.';

  @override
  String get accountAwaitingVerification =>
      'Your account is awaiting verification or approval.';

  @override
  String get loginDetailsInvalid =>
      'Invalid login details. Please check your input.';

  @override
  String get authRateLimited => 'Too many attempts. Please try again later.';

  @override
  String get authServiceUnavailable =>
      'Authentication is temporarily unavailable. Please try again later.';

  @override
  String get hhLocation => 'Pickup location';

  @override
  String get hhPinHelp =>
      'Choose a locality, then place the pin at your doorstep.';

  @override
  String get hhLocality => 'Locality';

  @override
  String get hhSchedule => 'Schedule a pickup';

  @override
  String get hhHousehold => 'Household';

  @override
  String get hhBallari => 'Ballari, Karnataka';

  @override
  String get hhCollection => 'Community Collection';

  @override
  String get hhCollectionHelp => 'Requests, tracking and collection history';

  @override
  String get hhEWaste => 'E-Waste Intelligence';

  @override
  String get hhEWasteHelp => 'Device photos and condition questionnaire';

  @override
  String get hhPrices => 'Local Price Board';

  @override
  String get hhPricesHelp => 'Material rates in Ballari';

  @override
  String get hhGuide => 'Safe Recovery Guide';

  @override
  String get hhGuideHelp => 'Prepare electronics for safe recycling';

  @override
  String get hhRecent => 'Recent activity';

  @override
  String get hhPickups => 'My Pickups';

  @override
  String get hhNoPickups => 'No pickups scheduled yet';

  @override
  String get hhPickupError => 'Could not load your pickups.';

  @override
  String get hhTransactionError => 'Could not load your transactions.';

  @override
  String get hhTransactions => 'Transactions';

  @override
  String get hhRefresh => 'Refresh';

  @override
  String get hhConfirm => 'Confirm transaction';

  @override
  String get hhDispute => 'Dispute transaction';

  @override
  String get hhShowMap => 'Show on map';

  @override
  String get hhZoomIn => 'Zoom in';

  @override
  String get hhZoomOut => 'Zoom out';

  @override
  String get hhDeviceLocation => 'Use device location';

  @override
  String get hhDeviceError =>
      'Device location unavailable. Choose a point on the map.';

  @override
  String get hhChoosePoint => 'Choose your pickup location';

  @override
  String get hhHome => 'Home';

  @override
  String get hhProfile => 'Profile';

  @override
  String get hhWaste => 'E-Waste';

  @override
  String get hhLanguage => 'Language';

  @override
  String hhGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get hhPending => 'Pending';

  @override
  String get hhAssigned => 'Assigned';

  @override
  String get hhAccepted => 'Accepted';

  @override
  String get hhAwaiting => 'Awaiting confirmation';

  @override
  String get hhCompleted => 'Completed';

  @override
  String get hhCancelled => 'Cancelled';

  @override
  String get hhDisputed => 'Disputed';

  @override
  String get hhDecisionError =>
      'Could not update the transaction. Refresh and try again.';

  @override
  String get hhDataPrep => 'Prepare your device';

  @override
  String get hhBackup =>
      'Back up photos and files you want to keep. Check that you can open the backup.';

  @override
  String get hhErase =>
      'Sign out of accounts, remove SIM and memory cards, and follow the manufacturer\'s instructions to erase the device.';

  @override
  String get hhShortNotes =>
      'Shorten your address and notes to 500 characters combined.';

  @override
  String get hhImageError => 'Could not open the image picker.';

  @override
  String get hhReview => 'Review';

  @override
  String get hhScheduleStep => 'Schedule';

  @override
  String get hhLocationStep => 'Location';

  @override
  String get hhMaterialsStep => 'Materials';

  @override
  String get hhMissingPoint => 'Choose your pickup location on the map.';

  @override
  String get hhPinCenter => 'Pin map center';

  @override
  String get hhChoosePhoto => 'Choose a device photo';

  @override
  String hhDecisionTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get hhMorning => 'Morning';

  @override
  String get hhAfternoon => 'Afternoon';

  @override
  String get hhEvening => 'Evening';

  @override
  String get hhHeroTitle => 'Recycling starts at home.';

  @override
  String get hhHeroHelp =>
      'Book a doorstep scrap pickup or find out how to pass on old electronics safely.';

  @override
  String get hhExplore => 'Explore ScrapWise';

  @override
  String get hhActivity => 'My Activity';

  @override
  String get adminTitle => 'Administration';

  @override
  String get adminOverview => 'Platform overview';

  @override
  String get adminUsers => 'Users';

  @override
  String get adminTraders => 'Traders';

  @override
  String get adminCollectors => 'Collectors';

  @override
  String get adminInvites => 'Invitations';

  @override
  String get adminAccount => 'Account and security';

  @override
  String get adminActive => 'Active';

  @override
  String get adminApplications => 'Awaiting approval';

  @override
  String get adminRejected => 'Rejected';

  @override
  String get adminSuspended => 'Suspended';

  @override
  String get adminExpired => 'Expired';

  @override
  String get adminApprove => 'Approve application';

  @override
  String get adminReject => 'Reject application';

  @override
  String get adminReason => 'Rejection reason';

  @override
  String get adminRegistered => 'Registration date';

  @override
  String get adminTeam => 'Trader team';

  @override
  String get adminDate => 'Requested date';

  @override
  String get adminAssignedBy => 'Assigned by';

  @override
  String get adminInvite => 'Create invitation';

  @override
  String get adminSelectTrader => 'Select an active trader';

  @override
  String get adminDeliver =>
      'Share this one-time code privately with the invitee. It expires in seven days.';

  @override
  String get adminInviteConflict =>
      'An account or invitation already exists, or the trader is ineligible.';

  @override
  String get adminFailure => 'The request could not be completed. Try again.';

  @override
  String get adminSearch => 'Search by name or mobile';

  @override
  String get adminAll => 'All';

  @override
  String get adminEmpty => 'No matching records';

  @override
  String get adminPrevious => 'Previous page';

  @override
  String get adminNext => 'Next page';

  @override
  String get adminHouseholds => 'Registered households';

  @override
  String get adminSignOut => 'Sign out';

  @override
  String get traderInvitationTitle => 'Activate trader invitation';

  @override
  String get invitationSteps =>
      'Enter your invitation code and mobile number to request a verification code.';

  @override
  String get invitationRequestOtp => 'Request verification code';

  @override
  String get invitationOtp => 'Mobile verification code';

  @override
  String get invitationWait =>
      'Wait before requesting or trying another verification code.';

  @override
  String get invitationCheckFailed =>
      'Check your details, invitation and verification code.';

  @override
  String get invitationActivated =>
      'Your account is active. Sign in with your mobile number and password.';

  @override
  String get businessAddress => 'Business address';

  @override
  String get traderApplicationVerified =>
      'Mobile verified. Your application is awaiting review.';

  @override
  String get adminPickupOversight => 'Pickup oversight';

  @override
  String get adminPendingPickups => 'Pending pickups';

  @override
  String get adminPendingTransactions => 'Transactions awaiting confirmation';

  @override
  String get adminActiveTraders => 'Active traders';

  @override
  String get adminActiveCollectors => 'Active collectors';

  @override
  String get priceIndicative =>
      'Indicative reference rates. Agree the final rate during physical weighing.';

  @override
  String get priceEmpty => 'No verified reference rates are available.';

  @override
  String get priceTraderBuying => 'Trader buying';

  @override
  String get priceTraderSelling => 'Trader selling';

  @override
  String get priceHouseholdBuying => 'Household buying reference';

  @override
  String get priceStale => 'Previous available rate';

  @override
  String pricePerKg(String rate) {
    return '₹$rate/kg';
  }

  @override
  String get priceManagement => 'Daily Market Prices';

  @override
  String get priceRecord => 'Record market rate';

  @override
  String get priceGrade => 'Quality grade';

  @override
  String get priceMarket => 'Market or locality';

  @override
  String get priceSource => 'Source name';

  @override
  String get priceObserved => 'Observed at (ISO 8601)';

  @override
  String get priceReason => 'Reason';

  @override
  String get priceReports => 'Price reports';

  @override
  String get priceHistory => 'Price history';

  @override
  String get priceApprove => 'Verify and publish';

  @override
  String get priceReject => 'Reject report';

  @override
  String get priceCorrect => 'Correct rate';

  @override
  String get priceInvalid => 'Enter a valid value';

  @override
  String get collectionOpportunities => 'Eligible pickups';

  @override
  String get collectionAssign => 'Assign collector';

  @override
  String get collectionLocalityPoints =>
      'Map markers show locality reference points.';

  @override
  String get collectionWeigh => 'Record collection';

  @override
  String get collectionWeight => 'Measured weight (kg)';

  @override
  String get collectionRate => 'Agreed rate per kg';

  @override
  String get collectionIntelligence => 'Collection Intelligence';

  @override
  String get collectionDemand => 'Live pending demand';

  @override
  String get collectionClusters => 'Stored DBSCAN clusters';

  @override
  String get collectionDemo => 'Demonstration forecast — synthetic data';

  @override
  String get collectionAllSlots => 'All time slots';

  @override
  String collectionWeightValue(String weight) {
    return '$weight kg';
  }

  @override
  String get adminSuspendUser => 'Suspend account';

  @override
  String get adminReactivateUser => 'Reactivate account';

  @override
  String get adminServiceProfile => 'Verified service profile';

  @override
  String get platformRecoveryPartners => 'E-waste recovery partners';

  @override
  String get platformAudit => 'Audit history';

  @override
  String get platformReports => 'Collection reports';

  @override
  String get platformDisplayName => 'Display name';

  @override
  String get platformCategory => 'Category';

  @override
  String get platformNotes => 'Notes and guidance';

  @override
  String get platformAuthorization => 'Authorization reference';

  @override
  String get platformRecycler => 'Recycler';

  @override
  String get platformRefurbisher => 'Refurbisher';

  @override
  String get platformCollectionCenter => 'Collection centre';

  @override
  String get platformVerified => 'Verified';

  @override
  String get platformOutcomes => 'Transaction outcomes';

  @override
  String get platformAdd => 'Add';

  @override
  String platformDays(String days) {
    return '$days days';
  }

  @override
  String get priceEvidence => 'Source reference (optional)';

  @override
  String get collectionMapUnavailable => 'Map tiles are unavailable.';

  @override
  String pricePublishedAt(String when) {
    return 'Published $when';
  }

  @override
  String get collectionForecastMapUnavailable =>
      'Geographic overlay is unavailable for these demo localities.';

  @override
  String collectionDemandCount(String count) {
    return '$count pending requests';
  }

  @override
  String get collectionDemandLegend =>
      'Darker areas show more pending pickup requests.';

  @override
  String collectionRefreshed(String when) {
    return 'Last refreshed $when';
  }

  @override
  String get adminUserManagement => 'User Management';

  @override
  String get adminTraderManagement => 'Trader Management';

  @override
  String get adminCollectorManagement => 'Collector Management';

  @override
  String get adminPickupManagement => 'Pickup Management';

  @override
  String get adminMaterialManagement => 'Material Management';

  @override
  String get adminLocalityManagement => 'Locality Management';

  @override
  String get adminEwasteManagement => 'E-Waste Management';

  @override
  String get adminReportsAnalytics => 'Reports and Analytics';

  @override
  String get adminModuleRestricted =>
      'Your account does not have permission for this module.';

  @override
  String get adminPlatformUnavailable =>
      'The connected API is missing platform capabilities. Check the FastAPI version and API address.';

  @override
  String get adminOpenPriceManagement => 'Manage market prices';

  @override
  String get priceEffectiveDate =>
      'Choose effective date (default: today in Ballari)';

  @override
  String priceEffectiveDateValue(String date) {
    return 'Effective date: $date';
  }

  @override
  String get collectionRunCluster => 'Run DBSCAN';

  @override
  String get collectionRunClusterConfirm =>
      'Group all eligible pending pickups and store a new cluster run?';

  @override
  String get priceCategoryPaper => 'Paper';

  @override
  String get priceCategoryPlastic => 'Plastic';

  @override
  String get priceCategoryMetal => 'Metal';

  @override
  String get priceCategoryGlass => 'Glass';

  @override
  String get priceCategoryTextile => 'Textile';

  @override
  String get priceCategoryOther => 'Other';

  @override
  String get priceReviewBatch => 'Review daily prices';

  @override
  String get pricePublishBatch => 'Publish Daily Prices';

  @override
  String get priceBatchPublished => 'Daily prices published.';

  @override
  String get priceBatchConflict =>
      'Rates changed. Refresh and review the latest rates.';

  @override
  String get priceDraft => 'Unpublished change';

  @override
  String get priceDiscard => 'Discard changes';

  @override
  String get priceAdvanced => 'Advanced pricing controls';

  @override
  String get priceStage => 'Market stage';

  @override
  String get priceOnlyChanged => 'Changed rates only';

  @override
  String get priceUnavailable => 'No published rate';

  @override
  String pricePrevious(String rate) {
    return 'Previous: $rate';
  }

  @override
  String get priceMarketIntelligence => 'Market Intelligence';

  @override
  String get adminActivityLogs => 'Activity Logs';

  @override
  String get intelForecast => 'Forecast';

  @override
  String get intelNoise => 'DBSCAN noise';

  @override
  String get intelUnclustered => 'Unclustered';

  @override
  String get intelEligible => 'Mappable requests';

  @override
  String get intelInvalid => 'Invalid coordinates';

  @override
  String get intelGridLegend => 'Pending requests per approximately 250 m cell';

  @override
  String get intelNoMappedDemand =>
      'No mappable pending requests match these filters.';

  @override
  String get intelNoRun =>
      'No cluster run is available. Unclustered points are shown.';

  @override
  String get intelNoEligible => 'No eligible map points match this selection.';

  @override
  String get intelNoCluster =>
      'No clusters match this selection. Check the noise and unclustered counts. A group needs enough compatible nearby requests.';

  @override
  String get intelMaterialDemand => 'Requests by material';

  @override
  String get intelParametersUnavailable =>
      'Algorithm parameters were not recorded for this run.';

  @override
  String intelRunSize(String count) {
    return 'Original run size: $count';
  }

  @override
  String get intelLocalityForecast => 'Forecast by locality';

  @override
  String get intelMaterialForecast => 'Forecast by material';

  @override
  String get intelHistoricalForecast => 'Historical demonstration forecast';

  @override
  String get intelUpcomingDemo => 'Upcoming demonstration forecast';

  @override
  String get intelWeeklyOnly =>
      'Weekly totals only. Daily forecast values are unavailable.';

  @override
  String get intelForecastTotal => 'Forecast total';

  @override
  String get intelForecastTable => 'Sortable forecast table';

  @override
  String get commandIntelligence => 'Intelligence';

  @override
  String get commandOperations => 'Operations';

  @override
  String get commandPlatform => 'Platform Management';

  @override
  String get commandSettings => 'Settings';

  @override
  String get commandGeospatial => 'Geospatial Analytics';

  @override
  String get commandPredictive => 'Predictive Analytics';

  @override
  String get commandCollections => 'Collection Analytics';

  @override
  String get commandPerformance => 'Model Performance';

  @override
  String get commandQuality => 'Data Quality';

  @override
  String get commandSidebar => 'Toggle sidebar';

  @override
  String get commandBias => 'Forecast bias';

  @override
  String get commandSample => 'Sample size';

  @override
  String get commandTargetCaveat =>
      'Synthetic evaluation. The artifact reports a 100% match between the target and current observed value.';

  @override
  String get commandActualPredicted => 'Actual versus predicted';

  @override
  String get commandResiduals => 'Forecast residuals';

  @override
  String get commandActualKg => 'Actual (kg)';

  @override
  String get commandPredictedKg => 'Predicted (kg)';

  @override
  String get commandResidualKg => 'Residual (kg)';

  @override
  String get commandMissingSchedule => 'Missing pickup schedule';

  @override
  String get commandUnverifiedLocalities => 'Unverified pickup locality';

  @override
  String get commandConfirmedValue => 'Confirmed value (INR)';

  @override
  String get commandRecovered => 'Confirmed recovered weight';

  @override
  String get commandVolatility => 'Rate volatility';

  @override
  String get commandChange => 'Period change';

  @override
  String get priceSearchMaterials => 'Search scrap materials';

  @override
  String priceChangedCount(int count) {
    return 'Changed materials: $count';
  }

  @override
  String get hhHomePending => 'Pending pickups';

  @override
  String get hhHomeCollections => 'Confirmed collections';

  @override
  String get hhHomeValue => 'Confirmed value';

  @override
  String get hhHomePriceUpdated => 'Price board updated';

  @override
  String get hhHomeCurrent => 'Current rates';

  @override
  String get hhHomeUnavailable => 'Unavailable';

  @override
  String get hhHomeImpact => 'Your recycling impact';

  @override
  String get hhHomeWeight => 'Recovered weight';

  @override
  String get hhHomeAllPrices => 'View all prices';

  @override
  String get hhHomeAllActivity => 'View all activity';

  @override
  String get hhHomeRateNote =>
      'The final amount depends on measured weight, material quality and the agreed rate.';

  @override
  String get hhHomeRequested => 'Pickup requested';

  @override
  String get hhHomeConfirmed => 'Transaction confirmed';

  @override
  String get hhHomeMore => 'More';

  @override
  String get hhHomePriceDate => 'Effective date';

  @override
  String get traderDeskWorkspace => 'Trader workspace';

  @override
  String get traderDeskManagement => 'Collection Management';

  @override
  String get traderDeskTeam => 'My Collectors';

  @override
  String get traderDeskMarket => 'Market Intelligence';

  @override
  String get traderDeskAnalytics => 'Business Analytics';

  @override
  String get traderDeskProfile => 'Business Profile';

  @override
  String get traderDeskSetup =>
      'Ask an administrator to verify your service localities and supported materials.';

  @override
  String get traderDeskDemand => 'Eligible requests by locality';

  @override
  String get traderDeskCoverage => 'Verified service coverage';

  @override
  String get traderDeskAssigned => 'Assigned collections';

  @override
  String get traderDeskUnknown =>
      'Trader access to stored cluster coordinates is unavailable.';

  @override
  String get traderDeskWorkload => 'Active assignments';

  @override
  String get traderDeskPayout => 'Confirmed Household payouts';

  @override
  String get traderDeskMaterial => 'Material';

  @override
  String get traderDeskWeekly => 'Weekly collections';

  @override
  String get traderDeskMonthly => 'Monthly collections';

  @override
  String get traderDeskWelcome =>
      'Plan collections, review verified market rates and coordinate your team.';

  @override
  String get traderDeskCodeCopied => 'Invitation code copied';

  @override
  String get inventoryTitle => 'Scrap Inventory';

  @override
  String get inventoryMonitor => 'Inventory Monitoring';

  @override
  String get inventoryStock => 'Stock overview';

  @override
  String get inventoryAwaiting => 'Awaiting receipt';

  @override
  String get inventoryIn => 'Stock in';

  @override
  String get inventoryOut => 'Stock out';

  @override
  String get inventoryAdjust => 'Adjustments';

  @override
  String get inventoryQuantity => 'Quantity (kg)';

  @override
  String get inventorySale => 'External sale';

  @override
  String get inventoryTransfer => 'Transfer';

  @override
  String get inventoryHandover => 'Recycling handover';

  @override
  String get inventoryAdd => 'Increase';

  @override
  String get inventoryRemove => 'Decrease';

  @override
  String get inventoryEstimate => 'Estimated resale value';

  @override
  String get inventoryProcurement => 'Procurement-reference value';

  @override
  String get inventoryReconcile => 'Requires reconciliation';

  @override
  String get inventoryCoverageRequest => 'Request service coverage';

  @override
  String get inventoryLocalityDemand =>
      'Locality demand · requests per locality';

  @override
  String get inventorySelectedDate => 'Movement date';

  @override
  String get inventoryReference => 'Destination or source reference';

  @override
  String get inventoryTrends => 'Stock movement trends';

  @override
  String get traderDemandGrid =>
      'Eligible pickup requests per approximately 1 km cell';

  @override
  String get traderLegacyCoverage =>
      'This legacy Trader profile has no approved service coverage. Check the missing localities and materials in Business Profile.';

  @override
  String get collectorHistory => 'History';

  @override
  String get collectorEmpty => 'No pickups assigned yet.';

  @override
  String get collectorCall => 'Call Household';

  @override
  String get collectorDirections => 'Get Directions';

  @override
  String get collectorCollect => 'Collect Scrap';

  @override
  String get collectorComplete => 'Complete Collection';

  @override
  String get collectorSubmitted =>
      'Collection submitted. Waiting for Household confirmation.';

  @override
  String get collectorConflict =>
      'This pickup was already processed. Go back and refresh.';

  @override
  String get collectorConfirmed => 'Confirmed';

  @override
  String get collectorReceiptRecorded => 'Trader receipt recorded';

  @override
  String get householdRewards => 'Household Rewards';

  @override
  String get simulatedRewardBalance => 'Simulated reward credit balance';

  @override
  String get rewardHistory => 'Reward history';

  @override
  String get availableCoupons => 'Available coupons';

  @override
  String get platformFees => 'Platform Fees';

  @override
  String get revenueManagement => 'Revenue Management';

  @override
  String get rewardsManagement => 'Rewards Management';

  @override
  String get rewardCreditDisclosure =>
      'Simulated promotional credits only. No cash withdrawal, transfer, or external voucher.';

  @override
  String get updatePlatformFee => 'Update platform fee';

  @override
  String get feePerCompletedPickup => 'Fee per completed pickup (INR)';

  @override
  String get changeReason => 'Change reason';

  @override
  String get recordManualPayment => 'Record manual payment';

  @override
  String get traderId => 'Trader ID';

  @override
  String get amountInr => 'Amount (INR)';

  @override
  String get paymentReference => 'Payment reference';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get record => 'Record';

  @override
  String get campaign => 'Campaign';

  @override
  String get coupon => 'Coupon';

  @override
  String get activeStatus => 'Active';

  @override
  String get inactiveStatus => 'Inactive';

  @override
  String get activate => 'Activate';

  @override
  String get deactivate => 'Deactivate';

  @override
  String get feeConfiguration => 'Fee configuration';

  @override
  String get manualPaymentHistory => 'Manual payment history';

  @override
  String get noPaymentRecords => 'No payment records.';

  @override
  String get outstandingTraderBalances => 'Outstanding Trader balances';

  @override
  String get noOutstandingBalances => 'No outstanding balances.';

  @override
  String get assessedRevenue => 'Assessed revenue';

  @override
  String get genuinelyPaid => 'Genuinely paid';

  @override
  String get outstandingBalance => 'Outstanding';

  @override
  String get completedPickups => 'Completed pickups';

  @override
  String get feeAssessments => 'Fee assessments';

  @override
  String get paymentRecords => 'Payment records';

  @override
  String get reverse => 'Reverse';

  @override
  String get redeem => 'Redeem';

  @override
  String get noCouponsAvailable => 'No coupons available.';

  @override
  String get noRewardActivity => 'No reward activity yet.';

  @override
  String get noRewardsIssued => 'No rewards issued.';

  @override
  String get noCouponRedemptions => 'No coupon redemptions.';

  @override
  String get couponRedemptionHistory => 'Coupon redemption history';

  @override
  String get currentFee => 'Current fee';

  @override
  String get eligibleFor => 'Eligible for';

  @override
  String get expiresAt => 'Expires';

  @override
  String get expiredCoupons => 'Expired coupons';

  @override
  String get noExpiredCoupons => 'No expired coupons.';

  @override
  String get redeemedStatus => 'Redeemed';

  @override
  String get reversedStatus => 'Reversed';

  @override
  String get redemptionHistory => 'Redemption history';

  @override
  String get noRedemptionHistory => 'No coupon redemptions.';

  @override
  String get campaigns => 'Campaigns';

  @override
  String get noCampaigns => 'No campaigns.';

  @override
  String get edit => 'Edit';

  @override
  String get inactiveUntilVerified => 'Inactive until verified';

  @override
  String get couldLoadCampaigns => 'Could not load campaigns.';

  @override
  String get couldLoadFeeConfiguration => 'Could not load fee configuration.';

  @override
  String get feePerPickup => 'Fee per pickup';

  @override
  String get assessed => 'Assessed';

  @override
  String get paid => 'Paid';

  @override
  String get feeAssessmentHistory => 'Fee assessment history';

  @override
  String get noFeeAssessments => 'No fee assessments yet.';

  @override
  String get paymentHistory => 'Payment history';

  @override
  String get noRecordedPayments => 'No recorded payments.';

  @override
  String get recordedPayment => 'Recorded payment';

  @override
  String get transaction => 'Transaction';

  @override
  String get simulatedBalance => 'Simulated balance';

  @override
  String get totalEarned => 'Total earned';

  @override
  String get totalRedeemed => 'Total redeemed';

  @override
  String get couldNotLoadRewards => 'Could not load rewards.';

  @override
  String get couldNotLoadRevenue => 'Could not load revenue.';

  @override
  String get rewardCredit => 'Reward credit';

  @override
  String get couldNotLoadPayments => 'Could not load payments.';

  @override
  String get noMonthlyAnalytics => 'No monthly analytics.';

  @override
  String get monthlyAssessedRevenue => 'Monthly assessed revenue';

  @override
  String get monthlyCollectedRevenue => 'Monthly collected revenue';

  @override
  String get paymentDate => 'Payment date';

  @override
  String get eligibleServices => 'Eligible services';

  @override
  String get save => 'Save';

  @override
  String get create => 'Create';

  @override
  String get cancel => 'Cancel';

  @override
  String get reversalReason => 'Reversal reason';

  @override
  String get reversePayment => 'Reverse payment';

  @override
  String get editRewardCampaign => 'Edit reward campaign';

  @override
  String get createRewardCampaign => 'Create reward campaign';

  @override
  String get campaignKey => 'Campaign key';

  @override
  String get campaignName => 'Campaign name';

  @override
  String get description => 'Description';

  @override
  String get rewardAmount => 'Reward (INR)';

  @override
  String get editCoupon => 'Edit coupon';

  @override
  String get createCoupon => 'Create coupon';

  @override
  String get couponCode => 'Coupon code';

  @override
  String get couponName => 'Coupon name';

  @override
  String get discountType => 'Discount type';

  @override
  String get percentage => 'Percentage';

  @override
  String get fixedPromotionalValue => 'Fixed promotional value';

  @override
  String get discountValue => 'Discount value';

  @override
  String get totalUsageLimit => 'Total usage limit (optional)';

  @override
  String get perUserLimit => 'Per-user usage limit';

  @override
  String get eligibleScrapWiseService => 'Eligible ScrapWise service';

  @override
  String get chooseExpiryDate => 'Choose expiry date';

  @override
  String get enterValidFee =>
      'Enter a valid non-negative fee and change reason.';

  @override
  String get platformFeeUpdated => 'Platform fee updated.';

  @override
  String get couldNotUpdateFee => 'Could not update the platform fee.';

  @override
  String get paymentRequiredFields =>
      'Trader, positive amount and payment reference are required.';

  @override
  String get paymentDateFuture => 'Payment date cannot be in the future.';

  @override
  String get manualPaymentRecorded => 'Manual payment recorded.';

  @override
  String get couldNotRecordPayment =>
      'Could not record the payment. Check the balance and reference.';

  @override
  String get couldNotChangeCoupon => 'Could not change coupon status.';

  @override
  String get couldNotChangeCampaign => 'Could not change campaign status.';

  @override
  String get couldNotReversePayment => 'Could not reverse the payment.';

  @override
  String get enterValidCampaign =>
      'Enter valid campaign details and reward value.';

  @override
  String get ewasteActivationEvidence =>
      'E-waste Champion requires verified collection completion evidence.';

  @override
  String get couldNotUpdateCampaign => 'Could not update the campaign.';

  @override
  String get couldNotCreateCampaign => 'Could not create the campaign.';

  @override
  String get enterValidCoupon => 'Enter valid coupon values and eligibility.';

  @override
  String get couldNotUpdateCoupon => 'Could not update the coupon.';

  @override
  String get couldNotCreateCoupon => 'Could not create the coupon.';

  @override
  String get notProvided => 'Not provided';

  @override
  String get pickupBookingType => 'Booking type';

  @override
  String get societyBooking => 'Society pickup';

  @override
  String get societyBookingHelp =>
      'One organiser books a single collection and confirms one combined payout for the group.';

  @override
  String get convenienceFee => 'Convenience fee';

  @override
  String get netPayout => 'Net payout';

  @override
  String get pickupFeeHelp =>
      'We deduct this fee once from the scrap value when the household confirms collection. We waive it if the value is at or below the fee.';

  @override
  String get pickupFeeChanged =>
      'The fee changed. Review the new amount before submitting again.';

  @override
  String get feeSettlements => 'Fee settlements';

  @override
  String get traderCharge => 'Trader fee per pickup';

  @override
  String get withheldFees => 'Fees withheld from payouts';

  @override
  String get legacyTraderFee => 'Previous trader fees';

  @override
  String get settlementDue => 'Amount to forward';

  @override
  String get feeSettlementHelp =>
      'The trader forwards the fee withheld from the household payout to ScrapWise. Traders and collectors pay no extra fee. Payments are recorded manually.';

  @override
  String get grossScrapValue => 'Gross scrap value';
}
