import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_preferences.dart';
import '../services/local_auth_session.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storage = SharedPreferencesAsync();
  bool _signingIn = false;

  Future<void> _login() async {
    final username = _usernameController.text.trim().toLowerCase();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      _message('Enter your username and password.');
      return;
    }
    setState(() => _signingIn = true);
    try {
      final saved = await _storage.getString('local_profile');
      if (saved == null) {
        _message('No local profile found. Register on this device first.');
        return;
      }
      final profile = Map<String, dynamic>.from(jsonDecode(saved) as Map);
      final registeredName = (profile['username'] as String? ?? '')
          .trim()
          .toLowerCase();
      final salt = profile['passwordSalt'] as String?;
      final expectedHash = profile['passwordHash'] as String?;
      if (salt == null || expectedHash == null) {
        _message('This profile has no password credential. Register it again.');
        return;
      }
      final candidate = await _passwordHash(password, base64Url.decode(salt));
      if (username != registeredName || candidate != expectedHash) {
        _message('Username or password is incorrect.');
        return;
      }
      final verified = await _verifyDeveloperMfa();
      if (verified && mounted) {
        _passwordController.clear();
        LocalAuthSession.instance.signIn(username);
        Navigator.of(context).pop();
      }
    } catch (_) {
      _message('Could not verify local credentials. Try registering again.');
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<void> _message(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _verifyDeveloperMfa() async {
    final code = Random.secure().nextInt(1000000).toString().padLeft(6, '0');
    final expiresAt = DateTime.now().add(const Duration(minutes: 2));
    final input = TextEditingController();
    String? error;
    int attempts = 0;
    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Developer MFA · local demo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Copy this test code, then enter it below. The code is displayed on this device and is not sent to another device.',
              ),
              const SizedBox(height: 6),
              const Text(
                'Expires in 2 minutes · 5 attempts maximum',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              SelectableText(
                code,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 6,
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('MFA code copied.')),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy code'),
              ),
              TextField(
                controller: input,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Enter the 6 digit code',
                  counterText: '',
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: attempts >= 5
                  ? null
                  : () {
                      if (DateTime.now().isAfter(expiresAt)) {
                        setDialog(
                          () =>
                              error = 'Code expired. Cancel and sign in again.',
                        );
                      } else if (input.text.trim() == code) {
                        Navigator.pop(dialogContext, true);
                      } else {
                        setDialog(() {
                          attempts++;
                          error = attempts >= 5
                              ? 'Too many attempts. Cancel and sign in again.'
                              : 'Code does not match. ${5 - attempts} attempts remain.';
                        });
                      }
                    },
              child: const Text('Verify and sign in'),
            ),
          ],
        ),
      ),
    );
    input.dispose();
    return verified == true;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openRegistration() async {
    final registered = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (context) => const RegisterScreen()),
    );
    if (registered == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Local profile created. You can now sign in with its username, password, and developer MFA code.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Task Force HOME'),
      ),
      bottomNavigationBar: const _TaskForceBottomNav(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _UtilityBar(onMenuPressed: () => Navigator.maybePop(context)),
                const SizedBox(height: 16),
                _LoginCard(
                  usernameController: _usernameController,
                  passwordController: _passwordController,
                  onRegisterPressed: _openRegistration,
                  onLoginPressed: _login,
                  signingIn: _signingIn,
                ),
                const SizedBox(height: 16),
                const _BrandCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UtilityBar extends StatelessWidget {
  const _UtilityBar({required this.onMenuPressed});

  final VoidCallback onMenuPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6337FF), Color(0xFF3E57E3)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to menu',
            onPressed: onMenuPressed,
            icon: const Icon(Icons.menu, color: Colors.white),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Help',
            onPressed: () {},
            icon: const Icon(Icons.help_outline, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () {},
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: () {},
            icon: const Icon(Icons.search, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.usernameController,
    required this.passwordController,
    required this.onRegisterPressed,
    required this.onLoginPressed,
    required this.signingIn,
  });

  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final VoidCallback onRegisterPressed;
  final VoidCallback onLoginPressed;
  final bool signingIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF28518A),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Login',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const _GoldDivider(),
          const SizedBox(height: 16),
          const _FieldLabel('Username'),
          TextField(
            controller: usernameController,
            style: _registrationInputStyle,
            textInputAction: TextInputAction.next,
            decoration: _pillInputDecoration(),
          ),
          const SizedBox(height: 12),
          const _FieldLabel('Password'),
          TextField(
            controller: passwordController,
            obscureText: true,
            style: _registrationInputStyle,
            textInputAction: TextInputAction.done,
            decoration: _pillInputDecoration(),
            onSubmitted: (_) => onLoginPressed(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: signingIn ? null : onLoginPressed,
              icon: signingIn
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.login),
              label: const Text('Log in'),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No account?',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Center(
            child: FilledButton(
              onPressed: onRegisterPressed,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF45B69),
                foregroundColor: Colors.white,
              ),
              child: const Text('Register here'),
            ),
          ),
        ],
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storage = SharedPreferencesAsync();
  bool _saving = false;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
      final profile = <String, Object>{
        'username': _usernameController.text.trim(),
        'email': _emailController.text.trim(),
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'passwordSalt': base64UrlEncode(salt),
        'passwordHash': await _passwordHash(_passwordController.text, salt),
      };
      await _storage.setString('local_profile', jsonEncode(profile));
      await TaskForcePreferences.instance.setValue(
        'profile_name',
        _usernameController.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this local profile.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Register'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF28518A),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white24),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Create your local profile',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Local demo account only. A salted password hash is stored on this device; no online account is created.',
                        style: TextStyle(color: Colors.white70, height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      const _FieldLabel('Username'),
                      TextFormField(
                        controller: _usernameController,
                        maxLength: 40,
                        style: _registrationInputStyle,
                        decoration: _pillInputDecoration(
                          hint: 'Choose a username',
                        ),
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? 'Enter at least 2 characters.'
                            : null,
                      ),
                      const SizedBox(height: 8),
                      const _FieldLabel('Email'),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: _registrationInputStyle,
                        decoration: _pillInputDecoration(
                          hint: 'name@example.com',
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          return RegExp(
                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                              ).hasMatch(email)
                              ? null
                              : 'Enter a valid email address.';
                        },
                      ),
                      const SizedBox(height: 8),
                      const _FieldLabel('Password'),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        style: _registrationInputStyle,
                        decoration: _pillInputDecoration(
                          hint: 'At least 8 characters',
                        ),
                        validator: (value) => (value?.length ?? 0) < 8
                            ? 'Use at least 8 characters.'
                            : null,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Password must be at least 8 characters. The password itself is never stored.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _saving ? null : _register,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Create local profile'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandCard extends StatelessWidget {
  const _BrandCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      alignment: Alignment.bottomCenter,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF183B81), Color(0xFF080D1C)],
        ),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            'TASK FORCE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
              letterSpacing: 5,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'ACCESS YOUR SMART PRODUCTIVITY ASSISTANT',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskForceBottomNav extends StatelessWidget {
  const _TaskForceBottomNav();

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: 2,
      backgroundColor: const Color(0xFFF4C95D),
      indicatorColor: const Color(0xFF163A70).withValues(alpha: 0.16),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          label: 'Settings',
        ),
        NavigationDestination(icon: Icon(Icons.login), label: 'Login'),
        NavigationDestination(icon: Icon(Icons.task_alt), label: 'Tasks'),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _GoldDivider extends StatelessWidget {
  const _GoldDivider();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 110,
        height: 3,
        decoration: BoxDecoration(
          color: const Color(0xFFF4C95D),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}

InputDecoration _pillInputDecoration({String? hint}) {
  return InputDecoration(
    filled: true,
    fillColor: Colors.white,
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFF5B6472)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide.none,
    ),
  );
}

const TextStyle _registrationInputStyle = TextStyle(color: Color(0xFF111827));

final Pbkdf2 _passwordHasher = Pbkdf2.hmacSha256(iterations: 120000, bits: 256);
Future<String> _passwordHash(String password, List<int> salt) async {
  final key = await _passwordHasher.deriveKeyFromPassword(
    password: password,
    nonce: salt,
  );
  return base64UrlEncode(await key.extractBytes());
}
