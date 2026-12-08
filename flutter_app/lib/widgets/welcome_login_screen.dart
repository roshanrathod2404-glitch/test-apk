import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/countries_languages.dart';
import '../firebase_options.dart';
import '../firebase_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

const String _kPrefSelectedCountry = 'smartfit_selected_country';
const String _kPrefSelectedLanguage = 'smartfit_selected_language';
const String _kPrefWelcomeSeen = 'smartfit_welcome_seen';

const String _sparkleLogoSvg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z" stroke="#F5ECE6" stroke-width="2.0" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M20 3v4" stroke="#F5ECE6" stroke-width="2.0" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M22 5h-4" stroke="#F5ECE6" stroke-width="2.0" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="5.5" cy="18.5" r="1.7" stroke="#F5ECE6" stroke-width="1.9"/>
</svg>
''';

const String _googleLogoSvg = '''
<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
  <path d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" fill="#4285F4"/>
  <path d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" fill="#34A853"/>
  <path d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" fill="#FBBC05"/>
  <path d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" fill="#EA4335"/>
</svg>
''';

const String _appleLogoSvg = '''
<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
  <path d="M16.365 1.43c0 1.14-.493 2.27-1.177 3.08-.744.9-1.99 1.57-2.987 1.57-.12 0-.23-.02-.3-.03-.01-.06-.04-.22-.04-.39 0-1.15.572-2.27 1.206-2.98.804-.94 2.142-1.64 3.248-1.68.03.13.05.28.05.43zm4.565 15.71c-.03.07-.463 1.58-1.518 3.12-.945 1.34-1.94 2.71-3.43 2.71-1.517 0-1.9-.88-3.63-.88-1.698 0-2.302.91-3.67.91-1.377 0-2.332-1.26-3.428-2.8-1.287-1.82-2.323-4.63-2.323-7.28 0-4.28 2.797-6.55 5.552-6.55 1.448 0 2.675.95 3.6.95.865 0 2.222-1.01 3.902-1.01.613 0 2.886.06 4.374 2.19-.13.09-2.383 1.37-2.383 4.19 0 3.26 2.854 4.42 2.955 4.45z" fill="#FFFFFF"/>
</svg>
''';

enum _OnboardingStep {
  welcome,
  country,
  language,
  signin,
}

/// Mobile-first SmartFit Sign-In screen with region/language selector,
/// Email/Password Firebase authentication, Google OAuth, Apple Sign-In,
/// security routing notice, and interactive first-time welcome tour.
class WelcomeLoginScreen extends StatefulWidget {
  const WelcomeLoginScreen({super.key});

  @override
  State<WelcomeLoginScreen> createState() => _WelcomeLoginScreenState();
}

class _WelcomeLoginScreenState extends State<WelcomeLoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _pickerSearchController = TextEditingController();
  final FocusNode _passwordFocusNode = FocusNode();

  _OnboardingStep _currentStep = _OnboardingStep.signin;
  CountryOption _selectedCountry = findCountryByCode('MX');
  LanguageOption _selectedLanguage = findLanguageByCode('es');
  String _searchQuery = '';

  bool _obscurePassword = true;
  bool _isCreateAccountMode = false;
  bool _isEmailSubmitting = false;
  bool _isResettingPassword = false;
  bool _isGoogleSubmitting = false;
  bool _isAppleSubmitting = false;
  String? _authError;
  String? _authSuccess;

  static final RegExp _emailPattern = RegExp(
    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
  );

  bool get _isBusy =>
      _isEmailSubmitting ||
      _isResettingPassword ||
      _isGoogleSubmitting ||
      _isAppleSubmitting;

  @override
  void initState() {
    super.initState();
    _loadSavedRegionPreferences();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _pickerSearchController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadSavedRegionPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCountryCode = prefs.getString(_kPrefSelectedCountry);
      final savedLanguageCode = prefs.getString(_kPrefSelectedLanguage);
      if (!mounted) return;
      setState(() {
        if (savedCountryCode != null && savedCountryCode.isNotEmpty) {
          _selectedCountry = findCountryByCode(savedCountryCode);
        }
        if (savedLanguageCode != null && savedLanguageCode.isNotEmpty) {
          _selectedLanguage = findLanguageByCode(savedLanguageCode);
        }
      });
    } catch (_) {
      // Fall back to Mexico / Spanish defaults
    }
  }

  Future<void> _saveCountryPreference(CountryOption country) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefSelectedCountry, country.code);
    } catch (_) {}
  }

  Future<void> _saveLanguagePreference(LanguageOption language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefSelectedLanguage, language.code);
    } catch (_) {}
  }

  Future<void> _saveWelcomeSeen(bool seen) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPrefWelcomeSeen, seen);
    } catch (_) {}
  }

  void _clearAuthFeedback() {
    if (_authError != null || _authSuccess != null) {
      setState(() {
        _authError = null;
        _authSuccess = null;
      });
    }
  }

  String _mapAuthError(FirebaseAuthException err) {
    final code = err.code.toLowerCase();
    if (code.contains('invalid-email')) {
      return 'Invalid email format. Please check your email address.';
    }
    if (code.contains('wrong-password')) {
      return 'Incorrect password. Please check your details and try again.';
    }
    if (code.contains('user-not-found')) {
      return 'No account found with this email. Please check your details.';
    }
    if (code.contains('invalid-credential') ||
        code.contains('invalid-login-credentials')) {
      return 'Incorrect email or password. Please check your details and try again.';
    }
    if (code.contains('user-disabled')) {
      return 'This account has been disabled. Please contact support.';
    }
    if (code.contains('email-already-in-use')) {
      return 'An account already exists with this email. Try signing in.';
    }
    if (code.contains('weak-password')) {
      return 'Password should be at least 6 characters.';
    }
    if (code.contains('operation-not-allowed')) {
      return 'This sign-in method is not enabled in Firebase Console yet.';
    }
    if (code.contains('too-many-requests')) {
      return 'Too many attempts. Please wait a moment before trying again.';
    }
    if (code.contains('popup-closed-by-user') ||
        code.contains('cancelled-popup-request') ||
        code.contains('canceled')) {
      return 'Sign-in was cancelled before completing.';
    }
    if (code.contains('popup-blocked')) {
      return 'Sign-in prompt was blocked. Please allow popups and retry.';
    }
    if (code.contains('network-request-failed') || code.contains('network')) {
      return 'Network error. Check your connection and try again.';
    }
    return 'Authentication failed. Please check your details and try again.';
  }

  Future<void> _handleEmailSubmit() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    sounds.playTap();

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty) {
      setState(() {
        _authSuccess = null;
        _authError = 'Please enter your email address.';
      });
      return;
    }
    if (!_emailPattern.hasMatch(email)) {
      setState(() {
        _authSuccess = null;
        _authError = 'Incorrect email format. Please check your details.';
      });
      return;
    }
    if (password.isEmpty) {
      setState(() {
        _authSuccess = null;
        _authError = 'Please enter your password.';
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authSuccess = null;
        _authError =
            'Password must be at least 6 characters. Please check your details.';
      });
      return;
    }

    setState(() {
      _authError = null;
      _authSuccess = null;
      _isEmailSubmitting = true;
    });
    await _saveWelcomeSeen(true);

    try {
      if (_isCreateAccountMode) {
        final cred = await firebaseService.auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = cred.user;
        if (user != null) {
          try {
            await user.sendEmailVerification();
          } catch (_) {}
          await firebaseService.auth.signOut();
        }
        sounds.playChime();
        if (!mounted) return;
        setState(() {
          _isEmailSubmitting = false;
          _authError = null;
          _authSuccess =
              'Account created. We sent a verification link to $email. Verify it, then sign in.';
        });
        return;
      }

      final cred = await firebaseService.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user;
      if (user == null || !user.emailVerified) {
        if (user != null) {
          try {
            await user.sendEmailVerification();
          } catch (_) {}
          await firebaseService.auth.signOut();
        }
        if (!mounted) return;
        setState(() {
          _isEmailSubmitting = false;
          _authError =
              'Verify your email address first. A verification link was sent to $email.';
        });
        return;
      }

      sounds.playChime();
      if (mounted) {
        setState(() => _isEmailSubmitting = false);
      }
    } on FirebaseAuthException catch (err) {
      if (!mounted) return;
      setState(() {
        _authError = _mapAuthError(err);
        _isEmailSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authError = _isCreateAccountMode
            ? 'Unable to create account right now. Please check your details and try again.'
            : 'Unable to sign in right now. Please check your details and try again.';
        _isEmailSubmitting = false;
      });
    }
  }

  void _handleToggleAuthMode() {
    if (_isBusy) return;
    sounds.playTap();
    setState(() {
      _isCreateAccountMode = !_isCreateAccountMode;
      _authError = null;
      _authSuccess = null;
    });
  }

  Future<void> _handleForgotPassword() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    sounds.playTap();

    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _authSuccess = null;
        _authError = 'Please enter your email address.';
      });
      return;
    }
    if (!_emailPattern.hasMatch(email)) {
      setState(() {
        _authSuccess = null;
        _authError = 'Incorrect email format. Please check your details.';
      });
      return;
    }

    setState(() {
      _authError = null;
      _authSuccess = null;
      _isResettingPassword = true;
    });

    try {
      await firebaseService.auth.sendPasswordResetEmail(email: email);
      sounds.playChime();
      if (!mounted) return;
      setState(() {
        _isResettingPassword = false;
        _authSuccess = 'Password reset link sent to $email.';
      });
    } on FirebaseAuthException catch (err) {
      if (!mounted) return;
      setState(() {
        _authError = _mapAuthError(err);
        _isResettingPassword = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authError =
            'Unable to send password reset link right now. Please try again.';
        _isResettingPassword = false;
      });
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isBusy) return;
    if (!kIsWeb && DefaultFirebaseOptions.oAuthClientId.trim().isEmpty) {
      FocusScope.of(context).unfocus();
      sounds.playTap();
      setState(() {
        _authSuccess = null;
        _authError =
            'Google sign-in is not set up yet. Please use your email and password.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    sounds.playTap();
    setState(() {
      _authError = null;
      _authSuccess = null;
      _isGoogleSubmitting = true;
    });
    await _saveWelcomeSeen(true);

    try {
      final googleUser = await firebaseService.googleSignIn.signIn();
      if (googleUser == null) {
        if (!mounted) return;
        setState(() {
          _authError = 'Google sign-in was cancelled.';
          _isGoogleSubmitting = false;
        });
        return;
      }

      final googleAuth = await googleUser.authentication;
      final oauthCred = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final cred = await firebaseService.auth.signInWithCredential(oauthCred);

      final user = cred.user;
      if (user == null || !user.emailVerified) {
        await firebaseService.auth.signOut();
        try {
          await firebaseService.googleSignIn.signOut();
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _authError = 'A verified Google email address is required.';
          _isGoogleSubmitting = false;
        });
        return;
      }

      sounds.playChime();
      if (mounted) {
        setState(() => _isGoogleSubmitting = false);
      }
    } on FirebaseAuthException catch (err) {
      if (!mounted) return;
      setState(() {
        _authError = _mapAuthError(err);
        _isGoogleSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authError = 'Unable to sign in with Google right now.';
        _isGoogleSubmitting = false;
      });
    }
  }

  void _handleOpenCountryPicker() {
    if (_isBusy) return;
    sounds.playTap();
    _pickerSearchController.clear();
    setState(() {
      _searchQuery = '';
      _currentStep = _OnboardingStep.country;
    });
  }

  void _handleSelectCountry(CountryOption country) {
    sounds.playTap();
    _saveCountryPreference(country);
    _pickerSearchController.clear();
    setState(() {
      _selectedCountry = country;
      _searchQuery = '';
      _currentStep = _OnboardingStep.language;
    });
  }

  void _handleSelectLanguage(LanguageOption language) {
    sounds.playTap();
    _saveLanguagePreference(language);
    _pickerSearchController.clear();
    setState(() {
      _selectedLanguage = language;
      _searchQuery = '';
      _currentStep = _OnboardingStep.signin;
    });
  }

  void _handleReplayWelcomeTour() {
    if (_isBusy) return;
    sounds.playTap();
    _saveWelcomeSeen(false);
    setState(() {
      _authError = null;
      _authSuccess = null;
      _searchQuery = '';
      _currentStep = _OnboardingStep.welcome;
    });
  }

  void _handleCompleteWelcome() {
    sounds.playTap();
    _saveWelcomeSeen(true);
    _pickerSearchController.clear();
    setState(() {
      _searchQuery = '';
      _currentStep = _OnboardingStep.country;
    });
  }

  Future<void> _handleAppleSignIn() async {
    if (_isBusy) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      FocusScope.of(context).unfocus();
      sounds.playTap();
      setState(() {
        _authSuccess = null;
        _authError =
            'Apple sign-in is not available on this device. Please use your email and password.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    sounds.playTap();
    setState(() {
      _authError = null;
      _authSuccess = null;
      _isAppleSubmitting = true;
    });
    await _saveWelcomeSeen(true);

    try {
      final appleProvider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      final cred =
          await firebaseService.auth.signInWithProvider(appleProvider);

      final user = cred.user;
      if (user == null || !user.emailVerified) {
        await firebaseService.auth.signOut();
        if (!mounted) return;
        setState(() {
          _authError = 'A verified Apple email address is required.';
          _isAppleSubmitting = false;
        });
        return;
      }

      sounds.playChime();
      if (mounted) {
        setState(() => _isAppleSubmitting = false);
      }
    } on FirebaseAuthException catch (err) {
      if (!mounted) return;
      setState(() {
        _authError = _mapAuthError(err);
        _isAppleSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authError = 'Unable to sign in with Apple right now.';
        _isAppleSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.bgBase,
              AppColors.bgDeep,
            ],
          ),
        ),
        child: Stack(
          children: [
            // Subtle warm ambient radial background glow matching SmartFit UI
            Positioned(
              top: -80,
              right: -76,
              child: IgnorePointer(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color.fromRGBO(145, 107, 96, 0.24),
                        Color.fromRGBO(145, 107, 96, 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -96,
              left: -96,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color.fromRGBO(56, 42, 40, 0.36),
                        Color.fromRGBO(56, 42, 40, 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  if (_currentStep == _OnboardingStep.signin)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 6, 18, 2),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'SmartFit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: switch (_currentStep) {
                        _OnboardingStep.welcome => _buildWelcomeTourStep(),
                        _OnboardingStep.country => _buildCountryPickerStep(),
                        _OnboardingStep.language => _buildLanguagePickerStep(),
                        _OnboardingStep.signin => _buildSignInStep(),
                      },
                    ),
                  ),

                  // Bottom Pinned Footer
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppColors.bgDeep,
                      border: Border(
                        top: BorderSide(
                          color: Color.fromRGBO(96, 67, 61, 0.35),
                        ),
                      ),
                    ),
                    child: const SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          'SmartFit Wellness Platform · Secured by Firebase',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInStep() {
    return LayoutBuilder(
      key: const ValueKey('step_signin'),
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 20).clamp(0.0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: AutofillGroup(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Centered App Logo Icon
                      Center(
                        child: Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.bottomLeft,
                              end: Alignment.topRight,
                              colors: [
                                Color(0xFF6B4D45),
                                AppColors.accentPrimary,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color.fromRGBO(193, 160, 148, 0.22),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.34),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: SvgPicture.string(
                              _sparkleLogoSvg,
                              width: 34,
                              height: 34,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Title
                      const Text(
                        'Sign In to SmartFit',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.35,
                          color: AppColors.textBright,
                        ),
                      ),

                      const SizedBox(height: 6),

                      // Subtitle
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 295),
                          child: const Text(
                            'Use your account to access real-time\ncoaching, chats, and reports.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textMuted,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Region & Language Selector Pill
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cardDark,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF423330),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _selectedCountry.flag,
                                style: const TextStyle(fontSize: 14),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _selectedCountry.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textBright,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                '·',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.accentPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _selectedLanguage.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(width: 10),
                              InkWell(
                                onTap: _isBusy ? null : _handleOpenCountryPicker,
                                borderRadius: BorderRadius.circular(6),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 1,
                                  ),
                                  child: Text(
                                    'Change',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.accentLight,
                                      decoration: TextDecoration.underline,
                                      decorationColor: AppColors.accentLight,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Inline Error / Success Feedback Banner
                      if (_authError != null) ...[
                        _StatusBanner(
                          message: _authError!,
                          isError: true,
                        ),
                        const SizedBox(height: 14),
                      ] else if (_authSuccess != null) ...[
                        _StatusBanner(
                          message: _authSuccess!,
                          isError: false,
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Email Input Field
                      TextField(
                        controller: _emailController,
                        enabled: !_isBusy,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        onChanged: (_) => _clearAuthFeedback(),
                        onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
                        ),
                        decoration: _pillInputDecoration(
                          hintText: 'Enter your email address',
                          prefixIcon: Icons.mail_outline_rounded,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Password Input Field
                      TextField(
                        controller: _passwordController,
                        focusNode: _passwordFocusNode,
                        enabled: !_isBusy,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onChanged: (_) => _clearAuthFeedback(),
                        onSubmitted: (_) => _handleEmailSubmit(),
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
                        ),
                        decoration: _pillInputDecoration(
                          hintText: 'Enter your password',
                          prefixIcon: Icons.lock_outline_rounded,
                          suffixIcon: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Prominent Continue Button
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isBusy ? null : _handleEmailSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.textPrimary,
                            disabledBackgroundColor:
                                AppColors.textPrimary.withAlpha(155),
                            foregroundColor: AppColors.bgDeep,
                            elevation: 2,
                            shadowColor: const Color.fromRGBO(0, 0, 0, 0.35),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: _isEmailSubmitting
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.bgDeep,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _isCreateAccountMode
                                          ? 'Creating account...'
                                          : 'Signing in...',
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.bgDeep,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Continue',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.bgDeep,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Mode Toggle & Forgot Password Links
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: _isBusy ? null : _handleToggleAuthMode,
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Text(
                                  _isCreateAccountMode
                                      ? 'Already have an account? Sign in'
                                      : 'New here? Create an account',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textMuted,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: _isBusy ? null : _handleForgotPassword,
                              borderRadius: BorderRadius.circular(6),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textMuted,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // "or" Divider
                      const Row(
                        children: [
                          Expanded(
                            child: Divider(
                              height: 1,
                              color: Color.fromRGBO(96, 67, 61, 0.45),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              'or',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Divider(
                              height: 1,
                              color: Color.fromRGBO(96, 67, 61, 0.45),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Social Login Buttons (Google & Apple)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Google Sign-In Rounded Pill Button
                          Material(
                            color: const Color(0xFF231C1B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                              side: const BorderSide(
                                color: Color(0xFF453633),
                              ),
                            ),
                            child: InkWell(
                              onTap: _isBusy ? null : _handleGoogleSignIn,
                              borderRadius: BorderRadius.circular(24),
                              child: SizedBox(
                                width: 74,
                                height: 46,
                                child: Center(
                                  child: _isGoogleSubmitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.accentPrimary,
                                          ),
                                        )
                                      : SvgPicture.string(
                                          _googleLogoSvg,
                                          width: 21,
                                          height: 21,
                                        ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 16),

                          // Apple Sign-In Rounded Pill Button
                          Material(
                            color: const Color(0xFF231C1B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                              side: const BorderSide(
                                color: Color(0xFF453633),
                              ),
                            ),
                            child: InkWell(
                              onTap: _isBusy ? null : _handleAppleSignIn,
                              borderRadius: BorderRadius.circular(24),
                              child: SizedBox(
                                width: 74,
                                height: 46,
                                child: Center(
                                  child: _isAppleSubmitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.accentPrimary,
                                          ),
                                        )
                                      : SvgPicture.string(
                                          _appleLogoSvg,
                                          width: 21,
                                          height: 21,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Secure Routing Info Box with Green Shield Icon
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color.fromRGBO(33, 27, 26, 0.72),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                                color: AppColors.success,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Your Google or Apple account securely routes your workspace and keeps messages, check-ins, and reports synchronized in real time.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                  height: 1.42,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Replay First-Time Welcome Tour Button
                      Center(
                        child: TextButton.icon(
                          onPressed: _isBusy ? null : _handleReplayWelcomeTour,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textMuted,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                          ),
                          icon: const Icon(
                            Icons.replay_rounded,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                          label: const Text(
                            'Replay First-Time Welcome Tour',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWelcomeTourStep() {
    return SingleChildScrollView(
      key: const ValueKey('step_welcome'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () {
                  sounds.playTap();
                  setState(() => _currentStep = _OnboardingStep.signin);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_back_rounded,
                        size: 15,
                        color: AppColors.accentLight,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Back to Sign In',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.accentLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.bottomLeft,
                        end: Alignment.topRight,
                        colors: [
                          AppColors.cardElevated,
                          AppColors.accentPrimary,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: const Color.fromRGBO(193, 160, 148, 0.35),
                      ),
                    ),
                    child: Center(
                      child: SvgPicture.string(
                        _sparkleLogoSvg,
                        width: 32,
                        height: 32,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -4,
                    right: -4,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.cardElevated),
                      ),
                      child: const Icon(
                        Icons.favorite_border_rounded,
                        size: 13,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'SmartFit',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Mindful Health & Direct Wellness Coaching',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.accentLight,
              ),
            ),
            const SizedBox(height: 22),
            const _WelcomeFeatureCard(
              icon: Icons.monitor_heart_outlined,
              iconColor: AppColors.textBright,
              title: 'Direct Coach Sync',
              description:
                  'Instant 1-on-1 messaging, voice notes, photos, and reports synced live with your wellness coach.',
            ),
            const SizedBox(height: 10),
            const _WelcomeFeatureCard(
              icon: Icons.water_drop_outlined,
              iconColor: AppColors.accentLight,
              title: 'Tracked Reports & Focus',
              description:
                  'Submit meal logs, walking updates, and BCA scans smoothly while keeping screen time mindful.',
            ),
            const SizedBox(height: 10),
            const _WelcomeFeatureCard(
              icon: Icons.verified_user_outlined,
              iconColor: AppColors.success,
              title: 'Firebase Account Security',
              description:
                  'Protected with verified authentication and per-account Firestore privacy rules.',
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _handleCompleteWelcome,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  foregroundColor: AppColors.textBright,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Get Started',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 17),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountryPickerStep() {
    final query = _searchQuery.trim().toLowerCase();
    final filteredCountries = kCountriesList.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.dialCode.contains(query) ||
          c.code.toLowerCase().contains(query);
    }).toList();

    return Padding(
      key: const ValueKey('step_country'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          sounds.playTap();
                          setState(() {
                            _searchQuery = '';
                            _currentStep = _OnboardingStep.signin;
                          });
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Country',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Tap a country to proceed to language',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color.fromRGBO(96, 67, 61, 0.6),
                      ),
                    ),
                    child: const Text(
                      'Step 1 of 2',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pickerSearchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search country name or dial code...',
                  hintStyle: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.accentPrimary,
                  ),
                  filled: true,
                  fillColor: AppColors.bgInput,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: AppColors.accentLight,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _pickerSearchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                        )
                      : null,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardElevated),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.accentPrimary),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filteredCountries.isEmpty
                    ? Center(
                        child: Text(
                          'No countries match "$_searchQuery"',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.accentLight,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredCountries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 7),
                        itemBuilder: (context, index) {
                          final country = filteredCountries[index];
                          final isSelected =
                              _selectedCountry.code == country.code;
                          return Material(
                            color: isSelected
                                ? AppColors.cardSurface
                                : const Color.fromRGBO(42, 31, 29, 0.6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.accentPrimary
                                    : const Color.fromRGBO(96, 67, 61, 0.45),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _handleSelectCountry(country),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      country.flag,
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            country.name,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            country.dialCode,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 6),
                                        child: Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: AppColors.cardElevated,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguagePickerStep() {
    final query = _searchQuery.trim().toLowerCase();
    final filteredLanguages = kLanguagesList.where((l) {
      if (query.isEmpty) return true;
      return l.name.toLowerCase().contains(query) ||
          l.nativeName.toLowerCase().contains(query);
    }).toList();

    return Padding(
      key: const ValueKey('step_language'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          sounds.playTap();
                          _pickerSearchController.clear();
                          setState(() {
                            _searchQuery = '';
                            _currentStep = _OnboardingStep.country;
                          });
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Select Language',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Country: ${_selectedCountry.flag} ${_selectedCountry.name}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color.fromRGBO(96, 67, 61, 0.6),
                      ),
                    ),
                    child: const Text(
                      'Step 2 of 2',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pickerSearchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search language name...',
                  hintStyle: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.accentPrimary,
                  ),
                  filled: true,
                  fillColor: AppColors.bgInput,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: AppColors.accentLight,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _pickerSearchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                        )
                      : null,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardElevated),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.accentPrimary),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filteredLanguages.isEmpty
                    ? Center(
                        child: Text(
                          'No languages match "$_searchQuery"',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.accentLight,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredLanguages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 7),
                        itemBuilder: (context, index) {
                          final language = filteredLanguages[index];
                          final isSelected =
                              _selectedLanguage.code == language.code;
                          return Material(
                            color: isSelected
                                ? AppColors.cardSurface
                                : const Color.fromRGBO(42, 31, 29, 0.6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.accentPrimary
                                    : const Color.fromRGBO(96, 67, 61, 0.45),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _handleSelectLanguage(language),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            language.nativeName,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            language.name,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 6),
                                        child: Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: AppColors.cardElevated,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _pillInputDecoration({
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        fontSize: 14.5,
        color: AppColors.textSecondary,
      ),
      filled: true,
      fillColor: const Color(0xFF231C1B),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 18, right: 12),
        child: Icon(
          prefixIcon,
          size: 20,
          color: AppColors.textSecondary,
        ),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 24),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFF423330)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFF423330)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(
          color: AppColors.accentPrimary,
          width: 1.5,
        ),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(
          color: const Color(0xFF423330).withAlpha(120),
        ),
      ),
    );
  }
}

class _WelcomeFeatureCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  const _WelcomeFeatureCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderWarm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.cardElevDark,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderHighlight),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textBright,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.4,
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

class _StatusBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _StatusBanner({
    required this.message,
    required this.isError,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isError
            ? const Color.fromRGBO(217, 107, 82, 0.14)
            : const Color.fromRGBO(52, 211, 153, 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isError
              ? const Color.fromRGBO(217, 107, 82, 0.42)
              : const Color.fromRGBO(52, 211, 153, 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 16,
              color: isError ? AppColors.dangerLight : AppColors.success,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textBright,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
