import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_te.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('kn'),
    Locale('te'),
    Locale('ur')
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'ScrapWise'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Smart Scrap. Cleaner Future.'**
  String get tagline;

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select Your Language'**
  String get selectLanguage;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @mobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Mobile Number'**
  String get mobileNumber;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @authPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Authentication Pending'**
  String get authPendingTitle;

  /// No description provided for @authPendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Backend authentication integration is in progress. Sign-in functionality will be available once the FastAPI service is connected.'**
  String get authPendingMessage;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @hindi.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get hindi;

  /// No description provided for @kannada.
  ///
  /// In en, this message translates to:
  /// **'ಕನ್ನಡ'**
  String get kannada;

  /// No description provided for @telugu.
  ///
  /// In en, this message translates to:
  /// **'తెలుగు'**
  String get telugu;

  /// No description provided for @urdu.
  ///
  /// In en, this message translates to:
  /// **'اردو'**
  String get urdu;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryButton;

  /// No description provided for @welcomeTo.
  ///
  /// In en, this message translates to:
  /// **'Welcome to'**
  String get welcomeTo;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'Connecting households, collectors and traders for a smarter, greener tomorrow.'**
  String get appDescription;

  /// No description provided for @mobileHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number'**
  String get mobileHint;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passwordHint;

  /// No description provided for @signInToAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account'**
  String get signInToAccount;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Create one'**
  String get dontHaveAccount;

  /// No description provided for @selfRegisterNote.
  ///
  /// In en, this message translates to:
  /// **'Only Household users can self-register. Collector and Trader accounts are activated through controlled onboarding.'**
  String get selfRegisterNote;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @locality.
  ///
  /// In en, this message translates to:
  /// **'Locality'**
  String get locality;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your full name'**
  String get nameHint;

  /// No description provided for @localityHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your locality'**
  String get localityHint;

  /// No description provided for @passwordCreateHint.
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get passwordCreateHint;

  /// No description provided for @confirmPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password'**
  String get confirmPasswordHint;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name'**
  String get nameRequired;

  /// No description provided for @localityRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your locality'**
  String get localityRequired;

  /// No description provided for @mobileRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your mobile number'**
  String get mobileRequired;

  /// No description provided for @mobileInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit number'**
  String get mobileInvalid;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get passwordRequired;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 10 characters'**
  String get passwordTooShort;

  /// No description provided for @confirmPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password'**
  String get confirmPasswordRequired;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @authUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sign-in isn\'t available until the authentication service is connected. No account session was created.'**
  String get authUnavailable;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the mobile number for your account. If it has a password, a verification code will be requested. Google-only accounts should use Continue with Google.'**
  String get forgotPasswordHelp;

  /// No description provided for @recoveryDeliveryNotice.
  ///
  /// In en, this message translates to:
  /// **'For privacy, this message is the same for every number. If you do not receive a code, sign in with Google if your account uses Google.'**
  String get recoveryDeliveryNotice;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get sendCode;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your phone'**
  String get otpTitle;

  /// No description provided for @otpCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get otpCode;

  /// No description provided for @otpCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get otpCodeHint;

  /// No description provided for @otpCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get otpCodeRequired;

  /// No description provided for @otpNotSentMessage.
  ///
  /// In en, this message translates to:
  /// **'This screen is ready for phone verification, but no code has been sent or verified because the authentication backend is not connected.'**
  String get otpNotSentMessage;

  /// No description provided for @verificationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Verification isn\'t available until the authentication backend is connected. Nothing has been verified.'**
  String get verificationUnavailable;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @verifyCode.
  ///
  /// In en, this message translates to:
  /// **'Verify code'**
  String get verifyCode;

  /// No description provided for @newPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a new password'**
  String get newPasswordTitle;

  /// No description provided for @newPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a password with at least 10 characters. Your other sessions will be signed out.'**
  String get newPasswordHelp;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get confirmNewPassword;

  /// No description provided for @changeMobileTitle.
  ///
  /// In en, this message translates to:
  /// **'Change mobile number'**
  String get changeMobileTitle;

  /// No description provided for @changeMobileHelp.
  ///
  /// In en, this message translates to:
  /// **'Confirm your identity with your current password or Google, then verify the new number by SMS. You will need to sign in again.'**
  String get changeMobileHelp;

  /// No description provided for @currentMobile.
  ///
  /// In en, this message translates to:
  /// **'Current mobile number'**
  String get currentMobile;

  /// No description provided for @newMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'New mobile number'**
  String get newMobileNumber;

  /// No description provided for @collectorInvitationTitle.
  ///
  /// In en, this message translates to:
  /// **'Activate collector invitation'**
  String get collectorInvitationTitle;

  /// No description provided for @collectorInvitationHelp.
  ///
  /// In en, this message translates to:
  /// **'Collector access requires a valid invitation. This form does not create public collector accounts.'**
  String get collectorInvitationHelp;

  /// No description provided for @invitationCode.
  ///
  /// In en, this message translates to:
  /// **'Invitation code'**
  String get invitationCode;

  /// No description provided for @invitationCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your invitation code'**
  String get invitationCodeRequired;

  /// No description provided for @activateInvitation.
  ///
  /// In en, this message translates to:
  /// **'Activate invitation'**
  String get activateInvitation;

  /// No description provided for @collectorInvitationRequiredNote.
  ///
  /// In en, this message translates to:
  /// **'Collector activation requires server-side invitation verification. No invitation has been checked.'**
  String get collectorInvitationRequiredNote;

  /// No description provided for @traderApplicationTitle.
  ///
  /// In en, this message translates to:
  /// **'Trader business application'**
  String get traderApplicationTitle;

  /// No description provided for @traderApplicationHelp.
  ///
  /// In en, this message translates to:
  /// **'Submit a business application for review. Trader privileges are not granted automatically.'**
  String get traderApplicationHelp;

  /// No description provided for @businessName.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get businessName;

  /// No description provided for @businessNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your business name'**
  String get businessNameRequired;

  /// No description provided for @submitApplication.
  ///
  /// In en, this message translates to:
  /// **'Submit application'**
  String get submitApplication;

  /// No description provided for @pendingApprovalTitle.
  ///
  /// In en, this message translates to:
  /// **'Trader approval review'**
  String get pendingApprovalTitle;

  /// No description provided for @pendingApprovalHelp.
  ///
  /// In en, this message translates to:
  /// **'Trader access is granted only after an application is reviewed. No application has been submitted from this screen.'**
  String get pendingApprovalHelp;

  /// No description provided for @illustrativeStatus.
  ///
  /// In en, this message translates to:
  /// **'Example status: Pending review. No application is linked to this device.'**
  String get illustrativeStatus;

  /// No description provided for @approvalInfo.
  ///
  /// In en, this message translates to:
  /// **'View approval information'**
  String get approvalInfo;

  /// No description provided for @collectorInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Have a collector invitation?'**
  String get collectorInviteLink;

  /// No description provided for @traderApplicationLink.
  ///
  /// In en, this message translates to:
  /// **'Apply as a trader'**
  String get traderApplicationLink;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @phoneChangeAction.
  ///
  /// In en, this message translates to:
  /// **'Send verification code'**
  String get phoneChangeAction;

  /// No description provided for @accountSettings.
  ///
  /// In en, this message translates to:
  /// **'Account Settings'**
  String get accountSettings;

  /// No description provided for @changeMobileAction.
  ///
  /// In en, this message translates to:
  /// **'Change Mobile Number'**
  String get changeMobileAction;

  /// No description provided for @mobileChangeReauth.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password or continue with Google to confirm it is you.'**
  String get mobileChangeReauth;

  /// No description provided for @mobileChangeConflict.
  ///
  /// In en, this message translates to:
  /// **'This number is already in use or another mobile change is pending.'**
  String get mobileChangeConflict;

  /// No description provided for @mobileChangeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Mobile number changed. Sign in again with the new number.'**
  String get mobileChangeSuccess;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed. Sign in with your new password.'**
  String get passwordResetSuccess;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Sign in again to continue.'**
  String get sessionExpired;

  /// No description provided for @smsDeliveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The SMS service is temporarily unavailable. No verification code was sent.'**
  String get smsDeliveryUnavailable;

  /// No description provided for @previewNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Preview new password form'**
  String get previewNewPassword;

  /// No description provided for @accountCreationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Account creation isn\'t available until the authentication service is connected. No account was created.'**
  String get accountCreationUnavailable;

  /// No description provided for @applicationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Application submission is unavailable until the backend is connected. No application was submitted.'**
  String get applicationUnavailable;

  /// No description provided for @passwordResetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Password reset could not be completed. Request a new verification code and try again.'**
  String get passwordResetUnavailable;

  /// No description provided for @mobileAlreadyRegistered.
  ///
  /// In en, this message translates to:
  /// **'This mobile number is already registered.'**
  String get mobileAlreadyRegistered;

  /// No description provided for @registrationDetailsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please check your details and try again.'**
  String get registrationDetailsInvalid;

  /// No description provided for @smsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SMS verification is temporarily unavailable. No account was activated. Please try again later.'**
  String get smsUnavailable;

  /// No description provided for @authNetworkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to the authentication service. Check your connection.'**
  String get authNetworkUnavailable;

  /// No description provided for @otpInvalid.
  ///
  /// In en, this message translates to:
  /// **'The code is invalid, expired, or already used.'**
  String get otpInvalid;

  /// No description provided for @otpRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests or attempts. Please wait and try again.'**
  String get otpRateLimited;

  /// No description provided for @verificationWorkflowUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This verification workflow is not connected yet.'**
  String get verificationWorkflowUnavailable;

  /// No description provided for @verificationWorkflowNotice.
  ///
  /// In en, this message translates to:
  /// **'This verification workflow is not integrated yet.'**
  String get verificationWorkflowNotice;

  /// No description provided for @otpRequestAccepted.
  ///
  /// In en, this message translates to:
  /// **'If eligible, your code request was accepted by the SMS provider. Delivery may take a moment.'**
  String get otpRequestAccepted;

  /// No description provided for @mobileVerified.
  ///
  /// In en, this message translates to:
  /// **'Mobile number verified. Please sign in.'**
  String get mobileVerified;

  /// No description provided for @mobileMissing.
  ///
  /// In en, this message translates to:
  /// **'Mobile number is missing. Please register again.'**
  String get mobileMissing;

  /// No description provided for @accountStatusChanged.
  ///
  /// In en, this message translates to:
  /// **'Account status changed. Please try again.'**
  String get accountStatusChanged;

  /// No description provided for @verificationFailed.
  ///
  /// In en, this message translates to:
  /// **'Verification failed. Please try again.'**
  String get verificationFailed;

  /// No description provided for @requestingCode.
  ///
  /// In en, this message translates to:
  /// **'Requesting code...'**
  String get requestingCode;

  /// No description provided for @resendCodeCountdown.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String resendCodeCountdown(int seconds);

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @orContinueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Or continue with Google'**
  String get orContinueWithGoogle;

  /// No description provided for @orContinueWithMobile.
  ///
  /// In en, this message translates to:
  /// **'Or create an account with mobile and password'**
  String get orContinueWithMobile;

  /// No description provided for @googleSignupHelp.
  ///
  /// In en, this message translates to:
  /// **'A verified mobile number is required to activate your Household account.'**
  String get googleSignupHelp;

  /// No description provided for @useMobilePasswordInstead.
  ///
  /// In en, this message translates to:
  /// **'Use mobile and password instead'**
  String get useMobilePasswordInstead;

  /// No description provided for @googleAccountNotLinked.
  ///
  /// In en, this message translates to:
  /// **'This Google account is not linked to ScrapWise. Sign up or link it to an existing account.'**
  String get googleAccountNotLinked;

  /// No description provided for @googleAccountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This account is not active or its mobile number is not verified.'**
  String get googleAccountUnavailable;

  /// No description provided for @googleSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in could not be completed. Please try again.'**
  String get googleSignInFailed;

  /// No description provided for @googleConfigurationMissing.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not configured for this app. Contact support.'**
  String get googleConfigurationMissing;

  /// No description provided for @googleIdentityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in expired or could not be verified. Please try again.'**
  String get googleIdentityInvalid;

  /// No description provided for @googleVerificationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Google verification is temporarily unavailable. Please try again later.'**
  String get googleVerificationUnavailable;

  /// No description provided for @googleAccountConflict.
  ///
  /// In en, this message translates to:
  /// **'This mobile number or Google identity already belongs to an account. Sign in with your existing method.'**
  String get googleAccountConflict;

  /// No description provided for @linkGoogleTitle.
  ///
  /// In en, this message translates to:
  /// **'Link your Google account'**
  String get linkGoogleTitle;

  /// No description provided for @linkGoogleHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number and password to confirm ownership before linking Google.'**
  String get linkGoogleHelp;

  /// No description provided for @linkGoogleAccount.
  ///
  /// In en, this message translates to:
  /// **'Link Google to an existing account'**
  String get linkGoogleAccount;

  /// No description provided for @googleLinkSuccess.
  ///
  /// In en, this message translates to:
  /// **'Google account linked. You can now sign in with Google.'**
  String get googleLinkSuccess;

  /// No description provided for @reauthenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'The password is incorrect. Google was not linked.'**
  String get reauthenticationFailed;

  /// No description provided for @loginInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid mobile number or password.'**
  String get loginInvalid;

  /// No description provided for @accountAwaitingVerification.
  ///
  /// In en, this message translates to:
  /// **'Your account is awaiting verification or approval.'**
  String get accountAwaitingVerification;

  /// No description provided for @loginDetailsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid login details. Please check your input.'**
  String get loginDetailsInvalid;

  /// No description provided for @authRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get authRateLimited;

  /// No description provided for @authServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Authentication is temporarily unavailable. Please try again later.'**
  String get authServiceUnavailable;

  /// No description provided for @hhLocation.
  ///
  /// In en, this message translates to:
  /// **'Pickup location'**
  String get hhLocation;

  /// No description provided for @hhPinHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a locality, then place the pin at your doorstep.'**
  String get hhPinHelp;

  /// No description provided for @hhLocality.
  ///
  /// In en, this message translates to:
  /// **'Locality'**
  String get hhLocality;

  /// No description provided for @hhSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule a pickup'**
  String get hhSchedule;

  /// No description provided for @hhHousehold.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get hhHousehold;

  /// No description provided for @hhBallari.
  ///
  /// In en, this message translates to:
  /// **'Ballari, Karnataka'**
  String get hhBallari;

  /// No description provided for @hhCollection.
  ///
  /// In en, this message translates to:
  /// **'Community Collection'**
  String get hhCollection;

  /// No description provided for @hhCollectionHelp.
  ///
  /// In en, this message translates to:
  /// **'Requests, tracking and collection history'**
  String get hhCollectionHelp;

  /// No description provided for @hhEWaste.
  ///
  /// In en, this message translates to:
  /// **'E-Waste Intelligence'**
  String get hhEWaste;

  /// No description provided for @hhEWasteHelp.
  ///
  /// In en, this message translates to:
  /// **'Device photos and condition questionnaire'**
  String get hhEWasteHelp;

  /// No description provided for @hhPrices.
  ///
  /// In en, this message translates to:
  /// **'Local Price Board'**
  String get hhPrices;

  /// No description provided for @hhPricesHelp.
  ///
  /// In en, this message translates to:
  /// **'Material rates in Ballari'**
  String get hhPricesHelp;

  /// No description provided for @hhGuide.
  ///
  /// In en, this message translates to:
  /// **'Safe Recovery Guide'**
  String get hhGuide;

  /// No description provided for @hhGuideHelp.
  ///
  /// In en, this message translates to:
  /// **'Prepare electronics for safe recycling'**
  String get hhGuideHelp;

  /// No description provided for @hhRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get hhRecent;

  /// No description provided for @hhPickups.
  ///
  /// In en, this message translates to:
  /// **'My Pickups'**
  String get hhPickups;

  /// No description provided for @hhNoPickups.
  ///
  /// In en, this message translates to:
  /// **'No pickups scheduled yet'**
  String get hhNoPickups;

  /// No description provided for @hhPickupError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your pickups.'**
  String get hhPickupError;

  /// No description provided for @hhTransactionError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your transactions.'**
  String get hhTransactionError;

  /// No description provided for @hhTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get hhTransactions;

  /// No description provided for @hhRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get hhRefresh;

  /// No description provided for @hhConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm transaction'**
  String get hhConfirm;

  /// No description provided for @hhDispute.
  ///
  /// In en, this message translates to:
  /// **'Dispute transaction'**
  String get hhDispute;

  /// No description provided for @hhShowMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get hhShowMap;

  /// No description provided for @hhZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get hhZoomIn;

  /// No description provided for @hhZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get hhZoomOut;

  /// No description provided for @hhDeviceLocation.
  ///
  /// In en, this message translates to:
  /// **'Use device location'**
  String get hhDeviceLocation;

  /// No description provided for @hhDeviceError.
  ///
  /// In en, this message translates to:
  /// **'Device location unavailable. Choose a point on the map.'**
  String get hhDeviceError;

  /// No description provided for @hhChoosePoint.
  ///
  /// In en, this message translates to:
  /// **'Choose your pickup location'**
  String get hhChoosePoint;

  /// No description provided for @hhHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get hhHome;

  /// No description provided for @hhProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get hhProfile;

  /// No description provided for @hhWaste.
  ///
  /// In en, this message translates to:
  /// **'E-Waste'**
  String get hhWaste;

  /// No description provided for @hhLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get hhLanguage;

  /// No description provided for @hhGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String hhGreeting(String name);

  /// No description provided for @hhPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get hhPending;

  /// No description provided for @hhAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned'**
  String get hhAssigned;

  /// No description provided for @hhAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get hhAccepted;

  /// No description provided for @hhAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Awaiting confirmation'**
  String get hhAwaiting;

  /// No description provided for @hhCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get hhCompleted;

  /// No description provided for @hhCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get hhCancelled;

  /// No description provided for @hhDisputed.
  ///
  /// In en, this message translates to:
  /// **'Disputed'**
  String get hhDisputed;

  /// No description provided for @hhDecisionError.
  ///
  /// In en, this message translates to:
  /// **'Could not update the transaction. Refresh and try again.'**
  String get hhDecisionError;

  /// No description provided for @hhDataPrep.
  ///
  /// In en, this message translates to:
  /// **'Prepare your device'**
  String get hhDataPrep;

  /// No description provided for @hhBackup.
  ///
  /// In en, this message translates to:
  /// **'Back up photos and files you want to keep. Check that you can open the backup.'**
  String get hhBackup;

  /// No description provided for @hhErase.
  ///
  /// In en, this message translates to:
  /// **'Sign out of accounts, remove SIM and memory cards, and follow the manufacturer\'s instructions to erase the device.'**
  String get hhErase;

  /// No description provided for @hhShortNotes.
  ///
  /// In en, this message translates to:
  /// **'Shorten your address and notes to 500 characters combined.'**
  String get hhShortNotes;

  /// No description provided for @hhImageError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the image picker.'**
  String get hhImageError;

  /// No description provided for @hhReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get hhReview;

  /// No description provided for @hhScheduleStep.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get hhScheduleStep;

  /// No description provided for @hhLocationStep.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get hhLocationStep;

  /// No description provided for @hhMaterialsStep.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get hhMaterialsStep;

  /// No description provided for @hhMissingPoint.
  ///
  /// In en, this message translates to:
  /// **'Choose your pickup location on the map.'**
  String get hhMissingPoint;

  /// No description provided for @hhPinCenter.
  ///
  /// In en, this message translates to:
  /// **'Pin map center'**
  String get hhPinCenter;

  /// No description provided for @hhChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a device photo'**
  String get hhChoosePhoto;

  /// No description provided for @hhDecisionTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String hhDecisionTotal(String amount);

  /// No description provided for @hhMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get hhMorning;

  /// No description provided for @hhAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get hhAfternoon;

  /// No description provided for @hhEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get hhEvening;

  /// No description provided for @hhHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Recycling starts at home.'**
  String get hhHeroTitle;

  /// No description provided for @hhHeroHelp.
  ///
  /// In en, this message translates to:
  /// **'Book a doorstep scrap pickup or find out how to pass on old electronics safely.'**
  String get hhHeroHelp;

  /// No description provided for @hhExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore ScrapWise'**
  String get hhExplore;

  /// No description provided for @hhActivity.
  ///
  /// In en, this message translates to:
  /// **'My Activity'**
  String get hhActivity;

  /// No description provided for @adminTitle.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get adminTitle;

  /// No description provided for @adminOverview.
  ///
  /// In en, this message translates to:
  /// **'Platform overview'**
  String get adminOverview;

  /// No description provided for @adminUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get adminUsers;

  /// No description provided for @adminTraders.
  ///
  /// In en, this message translates to:
  /// **'Traders'**
  String get adminTraders;

  /// No description provided for @adminCollectors.
  ///
  /// In en, this message translates to:
  /// **'Collectors'**
  String get adminCollectors;

  /// No description provided for @adminInvites.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get adminInvites;

  /// No description provided for @adminAccount.
  ///
  /// In en, this message translates to:
  /// **'Account and security'**
  String get adminAccount;

  /// No description provided for @adminActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminActive;

  /// No description provided for @adminApplications.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval'**
  String get adminApplications;

  /// No description provided for @adminRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get adminRejected;

  /// No description provided for @adminSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get adminSuspended;

  /// No description provided for @adminExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get adminExpired;

  /// No description provided for @adminApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve application'**
  String get adminApprove;

  /// No description provided for @adminReject.
  ///
  /// In en, this message translates to:
  /// **'Reject application'**
  String get adminReject;

  /// No description provided for @adminReason.
  ///
  /// In en, this message translates to:
  /// **'Rejection reason'**
  String get adminReason;

  /// No description provided for @adminRegistered.
  ///
  /// In en, this message translates to:
  /// **'Registration date'**
  String get adminRegistered;

  /// No description provided for @adminTeam.
  ///
  /// In en, this message translates to:
  /// **'Trader team'**
  String get adminTeam;

  /// No description provided for @adminDate.
  ///
  /// In en, this message translates to:
  /// **'Requested date'**
  String get adminDate;

  /// No description provided for @adminAssignedBy.
  ///
  /// In en, this message translates to:
  /// **'Assigned by'**
  String get adminAssignedBy;

  /// No description provided for @adminInvite.
  ///
  /// In en, this message translates to:
  /// **'Create invitation'**
  String get adminInvite;

  /// No description provided for @adminSelectTrader.
  ///
  /// In en, this message translates to:
  /// **'Select an active trader'**
  String get adminSelectTrader;

  /// No description provided for @adminDeliver.
  ///
  /// In en, this message translates to:
  /// **'Share this one-time code privately with the invitee. It expires in seven days.'**
  String get adminDeliver;

  /// No description provided for @adminInviteConflict.
  ///
  /// In en, this message translates to:
  /// **'An account or invitation already exists, or the trader is ineligible.'**
  String get adminInviteConflict;

  /// No description provided for @adminFailure.
  ///
  /// In en, this message translates to:
  /// **'The request could not be completed. Try again.'**
  String get adminFailure;

  /// No description provided for @adminSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name or mobile'**
  String get adminSearch;

  /// No description provided for @adminAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get adminAll;

  /// No description provided for @adminEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching records'**
  String get adminEmpty;

  /// No description provided for @adminPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get adminPrevious;

  /// No description provided for @adminNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get adminNext;

  /// No description provided for @adminHouseholds.
  ///
  /// In en, this message translates to:
  /// **'Registered households'**
  String get adminHouseholds;

  /// No description provided for @adminSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get adminSignOut;

  /// No description provided for @traderInvitationTitle.
  ///
  /// In en, this message translates to:
  /// **'Activate trader invitation'**
  String get traderInvitationTitle;

  /// No description provided for @invitationSteps.
  ///
  /// In en, this message translates to:
  /// **'Enter your invitation code and mobile number to request a verification code.'**
  String get invitationSteps;

  /// No description provided for @invitationRequestOtp.
  ///
  /// In en, this message translates to:
  /// **'Request verification code'**
  String get invitationRequestOtp;

  /// No description provided for @invitationOtp.
  ///
  /// In en, this message translates to:
  /// **'Mobile verification code'**
  String get invitationOtp;

  /// No description provided for @invitationWait.
  ///
  /// In en, this message translates to:
  /// **'Wait before requesting or trying another verification code.'**
  String get invitationWait;

  /// No description provided for @invitationCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Check your details, invitation and verification code.'**
  String get invitationCheckFailed;

  /// No description provided for @invitationActivated.
  ///
  /// In en, this message translates to:
  /// **'Your account is active. Sign in with your mobile number and password.'**
  String get invitationActivated;

  /// No description provided for @businessAddress.
  ///
  /// In en, this message translates to:
  /// **'Business address'**
  String get businessAddress;

  /// No description provided for @traderApplicationVerified.
  ///
  /// In en, this message translates to:
  /// **'Mobile verified. Your application is awaiting review.'**
  String get traderApplicationVerified;

  /// No description provided for @adminPickupOversight.
  ///
  /// In en, this message translates to:
  /// **'Pickup oversight'**
  String get adminPickupOversight;

  /// No description provided for @adminPendingPickups.
  ///
  /// In en, this message translates to:
  /// **'Pending pickups'**
  String get adminPendingPickups;

  /// No description provided for @adminPendingTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions awaiting confirmation'**
  String get adminPendingTransactions;

  /// No description provided for @adminActiveTraders.
  ///
  /// In en, this message translates to:
  /// **'Active traders'**
  String get adminActiveTraders;

  /// No description provided for @adminActiveCollectors.
  ///
  /// In en, this message translates to:
  /// **'Active collectors'**
  String get adminActiveCollectors;

  /// No description provided for @priceIndicative.
  ///
  /// In en, this message translates to:
  /// **'Indicative reference rates. Agree the final rate during physical weighing.'**
  String get priceIndicative;

  /// No description provided for @priceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No verified reference rates are available.'**
  String get priceEmpty;

  /// No description provided for @priceTraderBuying.
  ///
  /// In en, this message translates to:
  /// **'Trader buying'**
  String get priceTraderBuying;

  /// No description provided for @priceTraderSelling.
  ///
  /// In en, this message translates to:
  /// **'Trader selling'**
  String get priceTraderSelling;

  /// No description provided for @priceHouseholdBuying.
  ///
  /// In en, this message translates to:
  /// **'Household buying reference'**
  String get priceHouseholdBuying;

  /// No description provided for @priceStale.
  ///
  /// In en, this message translates to:
  /// **'Previous available rate'**
  String get priceStale;

  /// No description provided for @pricePerKg.
  ///
  /// In en, this message translates to:
  /// **'₹{rate}/kg'**
  String pricePerKg(String rate);

  /// No description provided for @priceManagement.
  ///
  /// In en, this message translates to:
  /// **'Daily Market Prices'**
  String get priceManagement;

  /// No description provided for @priceRecord.
  ///
  /// In en, this message translates to:
  /// **'Record market rate'**
  String get priceRecord;

  /// No description provided for @priceGrade.
  ///
  /// In en, this message translates to:
  /// **'Quality grade'**
  String get priceGrade;

  /// No description provided for @priceMarket.
  ///
  /// In en, this message translates to:
  /// **'Market or locality'**
  String get priceMarket;

  /// No description provided for @priceSource.
  ///
  /// In en, this message translates to:
  /// **'Source name'**
  String get priceSource;

  /// No description provided for @priceObserved.
  ///
  /// In en, this message translates to:
  /// **'Observed at (ISO 8601)'**
  String get priceObserved;

  /// No description provided for @priceReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get priceReason;

  /// No description provided for @priceReports.
  ///
  /// In en, this message translates to:
  /// **'Price reports'**
  String get priceReports;

  /// No description provided for @priceHistory.
  ///
  /// In en, this message translates to:
  /// **'Price history'**
  String get priceHistory;

  /// No description provided for @priceApprove.
  ///
  /// In en, this message translates to:
  /// **'Verify and publish'**
  String get priceApprove;

  /// No description provided for @priceReject.
  ///
  /// In en, this message translates to:
  /// **'Reject report'**
  String get priceReject;

  /// No description provided for @priceCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct rate'**
  String get priceCorrect;

  /// No description provided for @priceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid value'**
  String get priceInvalid;

  /// No description provided for @collectionOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Eligible pickups'**
  String get collectionOpportunities;

  /// No description provided for @collectionAssign.
  ///
  /// In en, this message translates to:
  /// **'Assign collector'**
  String get collectionAssign;

  /// No description provided for @collectionLocalityPoints.
  ///
  /// In en, this message translates to:
  /// **'Map markers show locality reference points.'**
  String get collectionLocalityPoints;

  /// No description provided for @collectionWeigh.
  ///
  /// In en, this message translates to:
  /// **'Record collection'**
  String get collectionWeigh;

  /// No description provided for @collectionWeight.
  ///
  /// In en, this message translates to:
  /// **'Measured weight (kg)'**
  String get collectionWeight;

  /// No description provided for @collectionRate.
  ///
  /// In en, this message translates to:
  /// **'Agreed rate per kg'**
  String get collectionRate;

  /// No description provided for @collectionIntelligence.
  ///
  /// In en, this message translates to:
  /// **'Collection Intelligence'**
  String get collectionIntelligence;

  /// No description provided for @collectionDemand.
  ///
  /// In en, this message translates to:
  /// **'Live pending demand'**
  String get collectionDemand;

  /// No description provided for @collectionClusters.
  ///
  /// In en, this message translates to:
  /// **'Stored DBSCAN clusters'**
  String get collectionClusters;

  /// No description provided for @collectionDemo.
  ///
  /// In en, this message translates to:
  /// **'Demonstration forecast — synthetic data'**
  String get collectionDemo;

  /// No description provided for @collectionAllSlots.
  ///
  /// In en, this message translates to:
  /// **'All time slots'**
  String get collectionAllSlots;

  /// No description provided for @collectionWeightValue.
  ///
  /// In en, this message translates to:
  /// **'{weight} kg'**
  String collectionWeightValue(String weight);

  /// No description provided for @adminSuspendUser.
  ///
  /// In en, this message translates to:
  /// **'Suspend account'**
  String get adminSuspendUser;

  /// No description provided for @adminReactivateUser.
  ///
  /// In en, this message translates to:
  /// **'Reactivate account'**
  String get adminReactivateUser;

  /// No description provided for @adminServiceProfile.
  ///
  /// In en, this message translates to:
  /// **'Verified service profile'**
  String get adminServiceProfile;

  /// No description provided for @platformRecoveryPartners.
  ///
  /// In en, this message translates to:
  /// **'E-waste recovery partners'**
  String get platformRecoveryPartners;

  /// No description provided for @platformAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit history'**
  String get platformAudit;

  /// No description provided for @platformReports.
  ///
  /// In en, this message translates to:
  /// **'Collection reports'**
  String get platformReports;

  /// No description provided for @platformDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get platformDisplayName;

  /// No description provided for @platformCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get platformCategory;

  /// No description provided for @platformNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes and guidance'**
  String get platformNotes;

  /// No description provided for @platformAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Authorization reference'**
  String get platformAuthorization;

  /// No description provided for @platformRecycler.
  ///
  /// In en, this message translates to:
  /// **'Recycler'**
  String get platformRecycler;

  /// No description provided for @platformRefurbisher.
  ///
  /// In en, this message translates to:
  /// **'Refurbisher'**
  String get platformRefurbisher;

  /// No description provided for @platformCollectionCenter.
  ///
  /// In en, this message translates to:
  /// **'Collection centre'**
  String get platformCollectionCenter;

  /// No description provided for @platformVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get platformVerified;

  /// No description provided for @platformOutcomes.
  ///
  /// In en, this message translates to:
  /// **'Transaction outcomes'**
  String get platformOutcomes;

  /// No description provided for @platformAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get platformAdd;

  /// No description provided for @platformDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String platformDays(String days);

  /// No description provided for @priceEvidence.
  ///
  /// In en, this message translates to:
  /// **'Source reference (optional)'**
  String get priceEvidence;

  /// No description provided for @collectionMapUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Map tiles are unavailable.'**
  String get collectionMapUnavailable;

  /// No description provided for @pricePublishedAt.
  ///
  /// In en, this message translates to:
  /// **'Published {when}'**
  String pricePublishedAt(String when);

  /// No description provided for @collectionForecastMapUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Geographic overlay is unavailable for these demo localities.'**
  String get collectionForecastMapUnavailable;

  /// No description provided for @collectionDemandCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pending requests'**
  String collectionDemandCount(String count);

  /// No description provided for @collectionDemandLegend.
  ///
  /// In en, this message translates to:
  /// **'Darker areas show more pending pickup requests.'**
  String get collectionDemandLegend;

  /// No description provided for @collectionRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Last refreshed {when}'**
  String collectionRefreshed(String when);

  /// No description provided for @adminUserManagement.
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get adminUserManagement;

  /// No description provided for @adminTraderManagement.
  ///
  /// In en, this message translates to:
  /// **'Trader Management'**
  String get adminTraderManagement;

  /// No description provided for @adminCollectorManagement.
  ///
  /// In en, this message translates to:
  /// **'Collector Management'**
  String get adminCollectorManagement;

  /// No description provided for @adminPickupManagement.
  ///
  /// In en, this message translates to:
  /// **'Pickup Management'**
  String get adminPickupManagement;

  /// No description provided for @adminMaterialManagement.
  ///
  /// In en, this message translates to:
  /// **'Material Management'**
  String get adminMaterialManagement;

  /// No description provided for @adminLocalityManagement.
  ///
  /// In en, this message translates to:
  /// **'Locality Management'**
  String get adminLocalityManagement;

  /// No description provided for @adminEwasteManagement.
  ///
  /// In en, this message translates to:
  /// **'E-Waste Management'**
  String get adminEwasteManagement;

  /// No description provided for @adminReportsAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Reports and Analytics'**
  String get adminReportsAnalytics;

  /// No description provided for @adminModuleRestricted.
  ///
  /// In en, this message translates to:
  /// **'Your account does not have permission for this module.'**
  String get adminModuleRestricted;

  /// No description provided for @adminPlatformUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The connected API is missing platform capabilities. Check the FastAPI version and API address.'**
  String get adminPlatformUnavailable;

  /// No description provided for @adminOpenPriceManagement.
  ///
  /// In en, this message translates to:
  /// **'Manage market prices'**
  String get adminOpenPriceManagement;

  /// No description provided for @priceEffectiveDate.
  ///
  /// In en, this message translates to:
  /// **'Choose effective date (default: today in Ballari)'**
  String get priceEffectiveDate;

  /// No description provided for @priceEffectiveDateValue.
  ///
  /// In en, this message translates to:
  /// **'Effective date: {date}'**
  String priceEffectiveDateValue(String date);

  /// No description provided for @collectionRunCluster.
  ///
  /// In en, this message translates to:
  /// **'Run DBSCAN'**
  String get collectionRunCluster;

  /// No description provided for @collectionRunClusterConfirm.
  ///
  /// In en, this message translates to:
  /// **'Group all eligible pending pickups and store a new cluster run?'**
  String get collectionRunClusterConfirm;

  /// No description provided for @priceCategoryPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get priceCategoryPaper;

  /// No description provided for @priceCategoryPlastic.
  ///
  /// In en, this message translates to:
  /// **'Plastic'**
  String get priceCategoryPlastic;

  /// No description provided for @priceCategoryMetal.
  ///
  /// In en, this message translates to:
  /// **'Metal'**
  String get priceCategoryMetal;

  /// No description provided for @priceCategoryGlass.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get priceCategoryGlass;

  /// No description provided for @priceCategoryTextile.
  ///
  /// In en, this message translates to:
  /// **'Textile'**
  String get priceCategoryTextile;

  /// No description provided for @priceCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get priceCategoryOther;

  /// No description provided for @priceReviewBatch.
  ///
  /// In en, this message translates to:
  /// **'Review daily prices'**
  String get priceReviewBatch;

  /// No description provided for @pricePublishBatch.
  ///
  /// In en, this message translates to:
  /// **'Publish Daily Prices'**
  String get pricePublishBatch;

  /// No description provided for @priceBatchPublished.
  ///
  /// In en, this message translates to:
  /// **'Daily prices published.'**
  String get priceBatchPublished;

  /// No description provided for @priceBatchConflict.
  ///
  /// In en, this message translates to:
  /// **'Rates changed. Refresh and review the latest rates.'**
  String get priceBatchConflict;

  /// No description provided for @priceDraft.
  ///
  /// In en, this message translates to:
  /// **'Unpublished change'**
  String get priceDraft;

  /// No description provided for @priceDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get priceDiscard;

  /// No description provided for @priceAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced pricing controls'**
  String get priceAdvanced;

  /// No description provided for @priceStage.
  ///
  /// In en, this message translates to:
  /// **'Market stage'**
  String get priceStage;

  /// No description provided for @priceOnlyChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed rates only'**
  String get priceOnlyChanged;

  /// No description provided for @priceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No published rate'**
  String get priceUnavailable;

  /// No description provided for @pricePrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous: {rate}'**
  String pricePrevious(String rate);

  /// No description provided for @priceMarketIntelligence.
  ///
  /// In en, this message translates to:
  /// **'Market Intelligence'**
  String get priceMarketIntelligence;

  /// No description provided for @adminActivityLogs.
  ///
  /// In en, this message translates to:
  /// **'Activity Logs'**
  String get adminActivityLogs;

  /// No description provided for @intelForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get intelForecast;

  /// No description provided for @intelNoise.
  ///
  /// In en, this message translates to:
  /// **'DBSCAN noise'**
  String get intelNoise;

  /// No description provided for @intelUnclustered.
  ///
  /// In en, this message translates to:
  /// **'Unclustered'**
  String get intelUnclustered;

  /// No description provided for @intelEligible.
  ///
  /// In en, this message translates to:
  /// **'Mappable requests'**
  String get intelEligible;

  /// No description provided for @intelInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid coordinates'**
  String get intelInvalid;

  /// No description provided for @intelGridLegend.
  ///
  /// In en, this message translates to:
  /// **'Pending requests per approximately 250 m cell'**
  String get intelGridLegend;

  /// No description provided for @intelNoMappedDemand.
  ///
  /// In en, this message translates to:
  /// **'No mappable pending requests match these filters.'**
  String get intelNoMappedDemand;

  /// No description provided for @intelNoRun.
  ///
  /// In en, this message translates to:
  /// **'No cluster run is available. Unclustered points are shown.'**
  String get intelNoRun;

  /// No description provided for @intelNoEligible.
  ///
  /// In en, this message translates to:
  /// **'No eligible map points match this selection.'**
  String get intelNoEligible;

  /// No description provided for @intelNoCluster.
  ///
  /// In en, this message translates to:
  /// **'No clusters match this selection. Check the noise and unclustered counts. A group needs enough compatible nearby requests.'**
  String get intelNoCluster;

  /// No description provided for @intelMaterialDemand.
  ///
  /// In en, this message translates to:
  /// **'Requests by material'**
  String get intelMaterialDemand;

  /// No description provided for @intelParametersUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Algorithm parameters were not recorded for this run.'**
  String get intelParametersUnavailable;

  /// No description provided for @intelRunSize.
  ///
  /// In en, this message translates to:
  /// **'Original run size: {count}'**
  String intelRunSize(String count);

  /// No description provided for @intelLocalityForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast by locality'**
  String get intelLocalityForecast;

  /// No description provided for @intelMaterialForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast by material'**
  String get intelMaterialForecast;

  /// No description provided for @intelHistoricalForecast.
  ///
  /// In en, this message translates to:
  /// **'Historical demonstration forecast'**
  String get intelHistoricalForecast;

  /// No description provided for @intelUpcomingDemo.
  ///
  /// In en, this message translates to:
  /// **'Upcoming demonstration forecast'**
  String get intelUpcomingDemo;

  /// No description provided for @intelWeeklyOnly.
  ///
  /// In en, this message translates to:
  /// **'Weekly totals only. Daily forecast values are unavailable.'**
  String get intelWeeklyOnly;

  /// No description provided for @intelForecastTotal.
  ///
  /// In en, this message translates to:
  /// **'Forecast total'**
  String get intelForecastTotal;

  /// No description provided for @intelForecastTable.
  ///
  /// In en, this message translates to:
  /// **'Sortable forecast table'**
  String get intelForecastTable;

  /// No description provided for @commandIntelligence.
  ///
  /// In en, this message translates to:
  /// **'Intelligence'**
  String get commandIntelligence;

  /// No description provided for @commandOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get commandOperations;

  /// No description provided for @commandPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform Management'**
  String get commandPlatform;

  /// No description provided for @commandSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get commandSettings;

  /// No description provided for @commandGeospatial.
  ///
  /// In en, this message translates to:
  /// **'Geospatial Analytics'**
  String get commandGeospatial;

  /// No description provided for @commandPredictive.
  ///
  /// In en, this message translates to:
  /// **'Predictive Analytics'**
  String get commandPredictive;

  /// No description provided for @commandCollections.
  ///
  /// In en, this message translates to:
  /// **'Collection Analytics'**
  String get commandCollections;

  /// No description provided for @commandPerformance.
  ///
  /// In en, this message translates to:
  /// **'Model Performance'**
  String get commandPerformance;

  /// No description provided for @commandQuality.
  ///
  /// In en, this message translates to:
  /// **'Data Quality'**
  String get commandQuality;

  /// No description provided for @commandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Toggle sidebar'**
  String get commandSidebar;

  /// No description provided for @commandBias.
  ///
  /// In en, this message translates to:
  /// **'Forecast bias'**
  String get commandBias;

  /// No description provided for @commandSample.
  ///
  /// In en, this message translates to:
  /// **'Sample size'**
  String get commandSample;

  /// No description provided for @commandTargetCaveat.
  ///
  /// In en, this message translates to:
  /// **'Synthetic evaluation. The artifact reports a 100% match between the target and current observed value.'**
  String get commandTargetCaveat;

  /// No description provided for @commandActualPredicted.
  ///
  /// In en, this message translates to:
  /// **'Actual versus predicted'**
  String get commandActualPredicted;

  /// No description provided for @commandResiduals.
  ///
  /// In en, this message translates to:
  /// **'Forecast residuals'**
  String get commandResiduals;

  /// No description provided for @commandActualKg.
  ///
  /// In en, this message translates to:
  /// **'Actual (kg)'**
  String get commandActualKg;

  /// No description provided for @commandPredictedKg.
  ///
  /// In en, this message translates to:
  /// **'Predicted (kg)'**
  String get commandPredictedKg;

  /// No description provided for @commandResidualKg.
  ///
  /// In en, this message translates to:
  /// **'Residual (kg)'**
  String get commandResidualKg;

  /// No description provided for @commandMissingSchedule.
  ///
  /// In en, this message translates to:
  /// **'Missing pickup schedule'**
  String get commandMissingSchedule;

  /// No description provided for @commandUnverifiedLocalities.
  ///
  /// In en, this message translates to:
  /// **'Unverified pickup locality'**
  String get commandUnverifiedLocalities;

  /// No description provided for @commandConfirmedValue.
  ///
  /// In en, this message translates to:
  /// **'Confirmed value (INR)'**
  String get commandConfirmedValue;

  /// No description provided for @commandRecovered.
  ///
  /// In en, this message translates to:
  /// **'Confirmed recovered weight'**
  String get commandRecovered;

  /// No description provided for @commandVolatility.
  ///
  /// In en, this message translates to:
  /// **'Rate volatility'**
  String get commandVolatility;

  /// No description provided for @commandChange.
  ///
  /// In en, this message translates to:
  /// **'Period change'**
  String get commandChange;

  /// No description provided for @priceSearchMaterials.
  ///
  /// In en, this message translates to:
  /// **'Search scrap materials'**
  String get priceSearchMaterials;

  /// No description provided for @priceChangedCount.
  ///
  /// In en, this message translates to:
  /// **'Changed materials: {count}'**
  String priceChangedCount(int count);

  /// No description provided for @hhHomePending.
  ///
  /// In en, this message translates to:
  /// **'Pending pickups'**
  String get hhHomePending;

  /// No description provided for @hhHomeCollections.
  ///
  /// In en, this message translates to:
  /// **'Confirmed collections'**
  String get hhHomeCollections;

  /// No description provided for @hhHomeValue.
  ///
  /// In en, this message translates to:
  /// **'Confirmed value'**
  String get hhHomeValue;

  /// No description provided for @hhHomePriceUpdated.
  ///
  /// In en, this message translates to:
  /// **'Price board updated'**
  String get hhHomePriceUpdated;

  /// No description provided for @hhHomeCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current rates'**
  String get hhHomeCurrent;

  /// No description provided for @hhHomeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get hhHomeUnavailable;

  /// No description provided for @hhHomeImpact.
  ///
  /// In en, this message translates to:
  /// **'Your recycling impact'**
  String get hhHomeImpact;

  /// No description provided for @hhHomeWeight.
  ///
  /// In en, this message translates to:
  /// **'Recovered weight'**
  String get hhHomeWeight;

  /// No description provided for @hhHomeAllPrices.
  ///
  /// In en, this message translates to:
  /// **'View all prices'**
  String get hhHomeAllPrices;

  /// No description provided for @hhHomeAllActivity.
  ///
  /// In en, this message translates to:
  /// **'View all activity'**
  String get hhHomeAllActivity;

  /// No description provided for @hhHomeRateNote.
  ///
  /// In en, this message translates to:
  /// **'The final amount depends on measured weight, material quality and the agreed rate.'**
  String get hhHomeRateNote;

  /// No description provided for @hhHomeRequested.
  ///
  /// In en, this message translates to:
  /// **'Pickup requested'**
  String get hhHomeRequested;

  /// No description provided for @hhHomeConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Transaction confirmed'**
  String get hhHomeConfirmed;

  /// No description provided for @hhHomeMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get hhHomeMore;

  /// No description provided for @hhHomePriceDate.
  ///
  /// In en, this message translates to:
  /// **'Effective date'**
  String get hhHomePriceDate;

  /// No description provided for @traderDeskWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Trader workspace'**
  String get traderDeskWorkspace;

  /// No description provided for @traderDeskManagement.
  ///
  /// In en, this message translates to:
  /// **'Collection Management'**
  String get traderDeskManagement;

  /// No description provided for @traderDeskTeam.
  ///
  /// In en, this message translates to:
  /// **'My Collectors'**
  String get traderDeskTeam;

  /// No description provided for @traderDeskMarket.
  ///
  /// In en, this message translates to:
  /// **'Market Intelligence'**
  String get traderDeskMarket;

  /// No description provided for @traderDeskAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Business Analytics'**
  String get traderDeskAnalytics;

  /// No description provided for @traderDeskProfile.
  ///
  /// In en, this message translates to:
  /// **'Business Profile'**
  String get traderDeskProfile;

  /// No description provided for @traderDeskSetup.
  ///
  /// In en, this message translates to:
  /// **'Ask an administrator to verify your service localities and supported materials.'**
  String get traderDeskSetup;

  /// No description provided for @traderDeskDemand.
  ///
  /// In en, this message translates to:
  /// **'Eligible requests by locality'**
  String get traderDeskDemand;

  /// No description provided for @traderDeskCoverage.
  ///
  /// In en, this message translates to:
  /// **'Verified service coverage'**
  String get traderDeskCoverage;

  /// No description provided for @traderDeskAssigned.
  ///
  /// In en, this message translates to:
  /// **'Assigned collections'**
  String get traderDeskAssigned;

  /// No description provided for @traderDeskUnknown.
  ///
  /// In en, this message translates to:
  /// **'Trader access to stored cluster coordinates is unavailable.'**
  String get traderDeskUnknown;

  /// No description provided for @traderDeskWorkload.
  ///
  /// In en, this message translates to:
  /// **'Active assignments'**
  String get traderDeskWorkload;

  /// No description provided for @traderDeskPayout.
  ///
  /// In en, this message translates to:
  /// **'Confirmed Household payouts'**
  String get traderDeskPayout;

  /// No description provided for @traderDeskMaterial.
  ///
  /// In en, this message translates to:
  /// **'Material'**
  String get traderDeskMaterial;

  /// No description provided for @traderDeskWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly collections'**
  String get traderDeskWeekly;

  /// No description provided for @traderDeskMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly collections'**
  String get traderDeskMonthly;

  /// No description provided for @traderDeskWelcome.
  ///
  /// In en, this message translates to:
  /// **'Plan collections, review verified market rates and coordinate your team.'**
  String get traderDeskWelcome;

  /// No description provided for @traderDeskCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Invitation code copied'**
  String get traderDeskCodeCopied;

  /// No description provided for @inventoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Scrap Inventory'**
  String get inventoryTitle;

  /// No description provided for @inventoryMonitor.
  ///
  /// In en, this message translates to:
  /// **'Inventory Monitoring'**
  String get inventoryMonitor;

  /// No description provided for @inventoryStock.
  ///
  /// In en, this message translates to:
  /// **'Stock overview'**
  String get inventoryStock;

  /// No description provided for @inventoryAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Awaiting receipt'**
  String get inventoryAwaiting;

  /// No description provided for @inventoryIn.
  ///
  /// In en, this message translates to:
  /// **'Stock in'**
  String get inventoryIn;

  /// No description provided for @inventoryOut.
  ///
  /// In en, this message translates to:
  /// **'Stock out'**
  String get inventoryOut;

  /// No description provided for @inventoryAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjustments'**
  String get inventoryAdjust;

  /// No description provided for @inventoryQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity (kg)'**
  String get inventoryQuantity;

  /// No description provided for @inventorySale.
  ///
  /// In en, this message translates to:
  /// **'External sale'**
  String get inventorySale;

  /// No description provided for @inventoryTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get inventoryTransfer;

  /// No description provided for @inventoryHandover.
  ///
  /// In en, this message translates to:
  /// **'Recycling handover'**
  String get inventoryHandover;

  /// No description provided for @inventoryAdd.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get inventoryAdd;

  /// No description provided for @inventoryRemove.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get inventoryRemove;

  /// No description provided for @inventoryEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimated resale value'**
  String get inventoryEstimate;

  /// No description provided for @inventoryProcurement.
  ///
  /// In en, this message translates to:
  /// **'Procurement-reference value'**
  String get inventoryProcurement;

  /// No description provided for @inventoryReconcile.
  ///
  /// In en, this message translates to:
  /// **'Requires reconciliation'**
  String get inventoryReconcile;

  /// No description provided for @inventoryCoverageRequest.
  ///
  /// In en, this message translates to:
  /// **'Request service coverage'**
  String get inventoryCoverageRequest;

  /// No description provided for @inventoryLocalityDemand.
  ///
  /// In en, this message translates to:
  /// **'Locality demand · requests per locality'**
  String get inventoryLocalityDemand;

  /// No description provided for @inventorySelectedDate.
  ///
  /// In en, this message translates to:
  /// **'Movement date'**
  String get inventorySelectedDate;

  /// No description provided for @inventoryReference.
  ///
  /// In en, this message translates to:
  /// **'Destination or source reference'**
  String get inventoryReference;

  /// No description provided for @inventoryTrends.
  ///
  /// In en, this message translates to:
  /// **'Stock movement trends'**
  String get inventoryTrends;

  /// No description provided for @traderDemandGrid.
  ///
  /// In en, this message translates to:
  /// **'Eligible pickup requests per approximately 1 km cell'**
  String get traderDemandGrid;

  /// No description provided for @traderLegacyCoverage.
  ///
  /// In en, this message translates to:
  /// **'This legacy Trader profile has no approved service coverage. Check the missing localities and materials in Business Profile.'**
  String get traderLegacyCoverage;

  /// No description provided for @collectorHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get collectorHistory;

  /// No description provided for @collectorEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pickups assigned yet.'**
  String get collectorEmpty;

  /// No description provided for @collectorCall.
  ///
  /// In en, this message translates to:
  /// **'Call Household'**
  String get collectorCall;

  /// No description provided for @collectorDirections.
  ///
  /// In en, this message translates to:
  /// **'Get Directions'**
  String get collectorDirections;

  /// No description provided for @collectorCollect.
  ///
  /// In en, this message translates to:
  /// **'Collect Scrap'**
  String get collectorCollect;

  /// No description provided for @collectorComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete Collection'**
  String get collectorComplete;

  /// No description provided for @collectorSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Collection submitted. Waiting for Household confirmation.'**
  String get collectorSubmitted;

  /// No description provided for @collectorConflict.
  ///
  /// In en, this message translates to:
  /// **'This pickup was already processed. Go back and refresh.'**
  String get collectorConflict;

  /// No description provided for @collectorConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get collectorConfirmed;

  /// No description provided for @collectorReceiptRecorded.
  ///
  /// In en, this message translates to:
  /// **'Trader receipt recorded'**
  String get collectorReceiptRecorded;

  /// No description provided for @householdRewards.
  ///
  /// In en, this message translates to:
  /// **'Household Rewards'**
  String get householdRewards;

  /// No description provided for @simulatedRewardBalance.
  ///
  /// In en, this message translates to:
  /// **'Simulated reward credit balance'**
  String get simulatedRewardBalance;

  /// No description provided for @rewardHistory.
  ///
  /// In en, this message translates to:
  /// **'Reward history'**
  String get rewardHistory;

  /// No description provided for @availableCoupons.
  ///
  /// In en, this message translates to:
  /// **'Available coupons'**
  String get availableCoupons;

  /// No description provided for @platformFees.
  ///
  /// In en, this message translates to:
  /// **'Platform Fees'**
  String get platformFees;

  /// No description provided for @revenueManagement.
  ///
  /// In en, this message translates to:
  /// **'Revenue Management'**
  String get revenueManagement;

  /// No description provided for @rewardsManagement.
  ///
  /// In en, this message translates to:
  /// **'Rewards Management'**
  String get rewardsManagement;

  /// No description provided for @rewardCreditDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Simulated promotional credits only. No cash withdrawal, transfer, or external voucher.'**
  String get rewardCreditDisclosure;

  /// No description provided for @updatePlatformFee.
  ///
  /// In en, this message translates to:
  /// **'Update platform fee'**
  String get updatePlatformFee;

  /// No description provided for @feePerCompletedPickup.
  ///
  /// In en, this message translates to:
  /// **'Fee per completed pickup (INR)'**
  String get feePerCompletedPickup;

  /// No description provided for @changeReason.
  ///
  /// In en, this message translates to:
  /// **'Change reason'**
  String get changeReason;

  /// No description provided for @recordManualPayment.
  ///
  /// In en, this message translates to:
  /// **'Record manual payment'**
  String get recordManualPayment;

  /// No description provided for @traderId.
  ///
  /// In en, this message translates to:
  /// **'Trader ID'**
  String get traderId;

  /// No description provided for @amountInr.
  ///
  /// In en, this message translates to:
  /// **'Amount (INR)'**
  String get amountInr;

  /// No description provided for @paymentReference.
  ///
  /// In en, this message translates to:
  /// **'Payment reference'**
  String get paymentReference;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @record.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get record;

  /// No description provided for @campaign.
  ///
  /// In en, this message translates to:
  /// **'Campaign'**
  String get campaign;

  /// No description provided for @coupon.
  ///
  /// In en, this message translates to:
  /// **'Coupon'**
  String get coupon;

  /// No description provided for @activeStatus.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeStatus;

  /// No description provided for @inactiveStatus.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactiveStatus;

  /// No description provided for @activate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get activate;

  /// No description provided for @deactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get deactivate;

  /// No description provided for @feeConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Fee configuration'**
  String get feeConfiguration;

  /// No description provided for @manualPaymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Manual payment history'**
  String get manualPaymentHistory;

  /// No description provided for @noPaymentRecords.
  ///
  /// In en, this message translates to:
  /// **'No payment records.'**
  String get noPaymentRecords;

  /// No description provided for @outstandingTraderBalances.
  ///
  /// In en, this message translates to:
  /// **'Outstanding Trader balances'**
  String get outstandingTraderBalances;

  /// No description provided for @noOutstandingBalances.
  ///
  /// In en, this message translates to:
  /// **'No outstanding balances.'**
  String get noOutstandingBalances;

  /// No description provided for @assessedRevenue.
  ///
  /// In en, this message translates to:
  /// **'Assessed revenue'**
  String get assessedRevenue;

  /// No description provided for @genuinelyPaid.
  ///
  /// In en, this message translates to:
  /// **'Genuinely paid'**
  String get genuinelyPaid;

  /// No description provided for @outstandingBalance.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get outstandingBalance;

  /// No description provided for @completedPickups.
  ///
  /// In en, this message translates to:
  /// **'Completed pickups'**
  String get completedPickups;

  /// No description provided for @feeAssessments.
  ///
  /// In en, this message translates to:
  /// **'Fee assessments'**
  String get feeAssessments;

  /// No description provided for @paymentRecords.
  ///
  /// In en, this message translates to:
  /// **'Payment records'**
  String get paymentRecords;

  /// No description provided for @reverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get reverse;

  /// No description provided for @redeem.
  ///
  /// In en, this message translates to:
  /// **'Redeem'**
  String get redeem;

  /// No description provided for @noCouponsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No coupons available.'**
  String get noCouponsAvailable;

  /// No description provided for @noRewardActivity.
  ///
  /// In en, this message translates to:
  /// **'No reward activity yet.'**
  String get noRewardActivity;

  /// No description provided for @noRewardsIssued.
  ///
  /// In en, this message translates to:
  /// **'No rewards issued.'**
  String get noRewardsIssued;

  /// No description provided for @noCouponRedemptions.
  ///
  /// In en, this message translates to:
  /// **'No coupon redemptions.'**
  String get noCouponRedemptions;

  /// No description provided for @couponRedemptionHistory.
  ///
  /// In en, this message translates to:
  /// **'Coupon redemption history'**
  String get couponRedemptionHistory;

  /// No description provided for @currentFee.
  ///
  /// In en, this message translates to:
  /// **'Current fee'**
  String get currentFee;

  /// No description provided for @eligibleFor.
  ///
  /// In en, this message translates to:
  /// **'Eligible for'**
  String get eligibleFor;

  /// No description provided for @expiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get expiresAt;

  /// No description provided for @expiredCoupons.
  ///
  /// In en, this message translates to:
  /// **'Expired coupons'**
  String get expiredCoupons;

  /// No description provided for @noExpiredCoupons.
  ///
  /// In en, this message translates to:
  /// **'No expired coupons.'**
  String get noExpiredCoupons;

  /// No description provided for @redeemedStatus.
  ///
  /// In en, this message translates to:
  /// **'Redeemed'**
  String get redeemedStatus;

  /// No description provided for @reversedStatus.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get reversedStatus;

  /// No description provided for @redemptionHistory.
  ///
  /// In en, this message translates to:
  /// **'Redemption history'**
  String get redemptionHistory;

  /// No description provided for @noRedemptionHistory.
  ///
  /// In en, this message translates to:
  /// **'No coupon redemptions.'**
  String get noRedemptionHistory;

  /// No description provided for @campaigns.
  ///
  /// In en, this message translates to:
  /// **'Campaigns'**
  String get campaigns;

  /// No description provided for @noCampaigns.
  ///
  /// In en, this message translates to:
  /// **'No campaigns.'**
  String get noCampaigns;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @inactiveUntilVerified.
  ///
  /// In en, this message translates to:
  /// **'Inactive until verified'**
  String get inactiveUntilVerified;

  /// No description provided for @couldLoadCampaigns.
  ///
  /// In en, this message translates to:
  /// **'Could not load campaigns.'**
  String get couldLoadCampaigns;

  /// No description provided for @couldLoadFeeConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Could not load fee configuration.'**
  String get couldLoadFeeConfiguration;

  /// No description provided for @feePerPickup.
  ///
  /// In en, this message translates to:
  /// **'Fee per pickup'**
  String get feePerPickup;

  /// No description provided for @assessed.
  ///
  /// In en, this message translates to:
  /// **'Assessed'**
  String get assessed;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @feeAssessmentHistory.
  ///
  /// In en, this message translates to:
  /// **'Fee assessment history'**
  String get feeAssessmentHistory;

  /// No description provided for @noFeeAssessments.
  ///
  /// In en, this message translates to:
  /// **'No fee assessments yet.'**
  String get noFeeAssessments;

  /// No description provided for @paymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get paymentHistory;

  /// No description provided for @noRecordedPayments.
  ///
  /// In en, this message translates to:
  /// **'No recorded payments.'**
  String get noRecordedPayments;

  /// No description provided for @recordedPayment.
  ///
  /// In en, this message translates to:
  /// **'Recorded payment'**
  String get recordedPayment;

  /// No description provided for @transaction.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get transaction;

  /// No description provided for @simulatedBalance.
  ///
  /// In en, this message translates to:
  /// **'Simulated balance'**
  String get simulatedBalance;

  /// No description provided for @totalEarned.
  ///
  /// In en, this message translates to:
  /// **'Total earned'**
  String get totalEarned;

  /// No description provided for @totalRedeemed.
  ///
  /// In en, this message translates to:
  /// **'Total redeemed'**
  String get totalRedeemed;

  /// No description provided for @couldNotLoadRewards.
  ///
  /// In en, this message translates to:
  /// **'Could not load rewards.'**
  String get couldNotLoadRewards;

  /// No description provided for @couldNotLoadRevenue.
  ///
  /// In en, this message translates to:
  /// **'Could not load revenue.'**
  String get couldNotLoadRevenue;

  /// No description provided for @rewardCredit.
  ///
  /// In en, this message translates to:
  /// **'Reward credit'**
  String get rewardCredit;

  /// No description provided for @couldNotLoadPayments.
  ///
  /// In en, this message translates to:
  /// **'Could not load payments.'**
  String get couldNotLoadPayments;

  /// No description provided for @noMonthlyAnalytics.
  ///
  /// In en, this message translates to:
  /// **'No monthly analytics.'**
  String get noMonthlyAnalytics;

  /// No description provided for @monthlyAssessedRevenue.
  ///
  /// In en, this message translates to:
  /// **'Monthly assessed revenue'**
  String get monthlyAssessedRevenue;

  /// No description provided for @monthlyCollectedRevenue.
  ///
  /// In en, this message translates to:
  /// **'Monthly collected revenue'**
  String get monthlyCollectedRevenue;

  /// No description provided for @paymentDate.
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get paymentDate;

  /// No description provided for @eligibleServices.
  ///
  /// In en, this message translates to:
  /// **'Eligible services'**
  String get eligibleServices;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @reversalReason.
  ///
  /// In en, this message translates to:
  /// **'Reversal reason'**
  String get reversalReason;

  /// No description provided for @reversePayment.
  ///
  /// In en, this message translates to:
  /// **'Reverse payment'**
  String get reversePayment;

  /// No description provided for @editRewardCampaign.
  ///
  /// In en, this message translates to:
  /// **'Edit reward campaign'**
  String get editRewardCampaign;

  /// No description provided for @createRewardCampaign.
  ///
  /// In en, this message translates to:
  /// **'Create reward campaign'**
  String get createRewardCampaign;

  /// No description provided for @campaignKey.
  ///
  /// In en, this message translates to:
  /// **'Campaign key'**
  String get campaignKey;

  /// No description provided for @campaignName.
  ///
  /// In en, this message translates to:
  /// **'Campaign name'**
  String get campaignName;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @rewardAmount.
  ///
  /// In en, this message translates to:
  /// **'Reward (INR)'**
  String get rewardAmount;

  /// No description provided for @editCoupon.
  ///
  /// In en, this message translates to:
  /// **'Edit coupon'**
  String get editCoupon;

  /// No description provided for @createCoupon.
  ///
  /// In en, this message translates to:
  /// **'Create coupon'**
  String get createCoupon;

  /// No description provided for @couponCode.
  ///
  /// In en, this message translates to:
  /// **'Coupon code'**
  String get couponCode;

  /// No description provided for @couponName.
  ///
  /// In en, this message translates to:
  /// **'Coupon name'**
  String get couponName;

  /// No description provided for @discountType.
  ///
  /// In en, this message translates to:
  /// **'Discount type'**
  String get discountType;

  /// No description provided for @percentage.
  ///
  /// In en, this message translates to:
  /// **'Percentage'**
  String get percentage;

  /// No description provided for @fixedPromotionalValue.
  ///
  /// In en, this message translates to:
  /// **'Fixed promotional value'**
  String get fixedPromotionalValue;

  /// No description provided for @discountValue.
  ///
  /// In en, this message translates to:
  /// **'Discount value'**
  String get discountValue;

  /// No description provided for @totalUsageLimit.
  ///
  /// In en, this message translates to:
  /// **'Total usage limit (optional)'**
  String get totalUsageLimit;

  /// No description provided for @perUserLimit.
  ///
  /// In en, this message translates to:
  /// **'Per-user usage limit'**
  String get perUserLimit;

  /// No description provided for @eligibleScrapWiseService.
  ///
  /// In en, this message translates to:
  /// **'Eligible ScrapWise service'**
  String get eligibleScrapWiseService;

  /// No description provided for @chooseExpiryDate.
  ///
  /// In en, this message translates to:
  /// **'Choose expiry date'**
  String get chooseExpiryDate;

  /// No description provided for @enterValidFee.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid non-negative fee and change reason.'**
  String get enterValidFee;

  /// No description provided for @platformFeeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Platform fee updated.'**
  String get platformFeeUpdated;

  /// No description provided for @couldNotUpdateFee.
  ///
  /// In en, this message translates to:
  /// **'Could not update the platform fee.'**
  String get couldNotUpdateFee;

  /// No description provided for @paymentRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Trader, positive amount and payment reference are required.'**
  String get paymentRequiredFields;

  /// No description provided for @paymentDateFuture.
  ///
  /// In en, this message translates to:
  /// **'Payment date cannot be in the future.'**
  String get paymentDateFuture;

  /// No description provided for @manualPaymentRecorded.
  ///
  /// In en, this message translates to:
  /// **'Manual payment recorded.'**
  String get manualPaymentRecorded;

  /// No description provided for @couldNotRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Could not record the payment. Check the balance and reference.'**
  String get couldNotRecordPayment;

  /// No description provided for @couldNotChangeCoupon.
  ///
  /// In en, this message translates to:
  /// **'Could not change coupon status.'**
  String get couldNotChangeCoupon;

  /// No description provided for @couldNotChangeCampaign.
  ///
  /// In en, this message translates to:
  /// **'Could not change campaign status.'**
  String get couldNotChangeCampaign;

  /// No description provided for @couldNotReversePayment.
  ///
  /// In en, this message translates to:
  /// **'Could not reverse the payment.'**
  String get couldNotReversePayment;

  /// No description provided for @enterValidCampaign.
  ///
  /// In en, this message translates to:
  /// **'Enter valid campaign details and reward value.'**
  String get enterValidCampaign;

  /// No description provided for @ewasteActivationEvidence.
  ///
  /// In en, this message translates to:
  /// **'E-waste Champion requires verified collection completion evidence.'**
  String get ewasteActivationEvidence;

  /// No description provided for @couldNotUpdateCampaign.
  ///
  /// In en, this message translates to:
  /// **'Could not update the campaign.'**
  String get couldNotUpdateCampaign;

  /// No description provided for @couldNotCreateCampaign.
  ///
  /// In en, this message translates to:
  /// **'Could not create the campaign.'**
  String get couldNotCreateCampaign;

  /// No description provided for @enterValidCoupon.
  ///
  /// In en, this message translates to:
  /// **'Enter valid coupon values and eligibility.'**
  String get enterValidCoupon;

  /// No description provided for @couldNotUpdateCoupon.
  ///
  /// In en, this message translates to:
  /// **'Could not update the coupon.'**
  String get couldNotUpdateCoupon;

  /// No description provided for @couldNotCreateCoupon.
  ///
  /// In en, this message translates to:
  /// **'Could not create the coupon.'**
  String get couldNotCreateCoupon;

  /// No description provided for @notProvided.
  ///
  /// In en, this message translates to:
  /// **'Not provided'**
  String get notProvided;

  /// No description provided for @pickupBookingType.
  ///
  /// In en, this message translates to:
  /// **'Booking type'**
  String get pickupBookingType;

  /// No description provided for @societyBooking.
  ///
  /// In en, this message translates to:
  /// **'Society pickup'**
  String get societyBooking;

  /// No description provided for @societyBookingHelp.
  ///
  /// In en, this message translates to:
  /// **'One organiser books a single collection and confirms one combined payout for the group.'**
  String get societyBookingHelp;

  /// No description provided for @convenienceFee.
  ///
  /// In en, this message translates to:
  /// **'Convenience fee'**
  String get convenienceFee;

  /// No description provided for @netPayout.
  ///
  /// In en, this message translates to:
  /// **'Net payout'**
  String get netPayout;

  /// No description provided for @pickupFeeHelp.
  ///
  /// In en, this message translates to:
  /// **'We deduct this fee once from the scrap value when the household confirms collection. We waive it if the value is at or below the fee.'**
  String get pickupFeeHelp;

  /// No description provided for @pickupFeeChanged.
  ///
  /// In en, this message translates to:
  /// **'The fee changed. Review the new amount before submitting again.'**
  String get pickupFeeChanged;

  /// No description provided for @feeSettlements.
  ///
  /// In en, this message translates to:
  /// **'Fee settlements'**
  String get feeSettlements;

  /// No description provided for @traderCharge.
  ///
  /// In en, this message translates to:
  /// **'Trader fee per pickup'**
  String get traderCharge;

  /// No description provided for @withheldFees.
  ///
  /// In en, this message translates to:
  /// **'Fees withheld from payouts'**
  String get withheldFees;

  /// No description provided for @legacyTraderFee.
  ///
  /// In en, this message translates to:
  /// **'Previous trader fees'**
  String get legacyTraderFee;

  /// No description provided for @settlementDue.
  ///
  /// In en, this message translates to:
  /// **'Amount to forward'**
  String get settlementDue;

  /// No description provided for @feeSettlementHelp.
  ///
  /// In en, this message translates to:
  /// **'The trader forwards the fee withheld from the household payout to ScrapWise. Traders and collectors pay no extra fee. Payments are recorded manually.'**
  String get feeSettlementHelp;

  /// No description provided for @grossScrapValue.
  ///
  /// In en, this message translates to:
  /// **'Gross scrap value'**
  String get grossScrapValue;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'kn', 'te', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'kn':
      return AppLocalizationsKn();
    case 'te':
      return AppLocalizationsTe();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
