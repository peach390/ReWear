import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false, busy = false, hidden = true;
  String? message;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool reset = false}) async {
    if (busy) return;
    final address = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => message = 'Introdu o adresă de email validă.');
      return;
    }
    if (!reset && password.text.isEmpty) {
      setState(() => message = 'Introdu parola.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (reset) {
        await auth.sendPasswordResetEmail(email: address);
        message = 'Dacă există un cont, vei primi un email pentru resetare.';
      } else if (register) {
        await auth.createUserWithEmailAndPassword(
          email: address,
          password: password.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: address,
          password: password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      message = switch (e.code) {
        'network-request-failed' => 'Verifică conexiunea la internet.',
        'weak-password' => 'Alege o parolă mai puternică.',
        'too-many-requests' => 'Prea multe încercări. Revino mai târziu.',
        'operation-not-allowed' =>
          'Autentificarea prin email nu este activată.',
        'email-already-in-use' =>
          'Încearcă autentificarea sau resetarea parolei.',
        _ =>
          reset
              ? 'Nu am putut trimite emailul.'
              : register
              ? 'Nu am putut crea contul.'
              : 'Verifică adresa de email și parola.',
      };
    } catch (_) {
      message = 'Serviciul este indisponibil. Încearcă din nou.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              children: [
                Image.asset('assets/images/logo.jpg', height: 130),
                Text(
                  register ? 'Creează un cont' : 'Autentificare',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: email,
                  enabled: !busy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: password,
                  enabled: !busy,
                  obscureText: hidden,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) => submit(),
                  decoration: InputDecoration(
                    labelText: 'Parolă',
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Arată parola' : 'Ascunde parola',
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden ? Icons.visibility : Icons.visibility_off,
                      ),
                    ),
                  ),
                ),
                if (!register)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : () => submit(reset: true),
                      child: const Text('Ai uitat parola?'),
                    ),
                  ),
                if (message != null)
                  Text(message!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: busy ? null : () => submit(),
                  child: Text(
                    busy
                        ? 'Se procesează…'
                        : register
                        ? 'Creează cont'
                        : 'Intră în cont',
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          register = !register;
                          password.clear();
                          message = null;
                        }),
                  child: Text(
                    register
                        ? 'Ai cont? Autentifică-te'
                        : 'Nu ai cont? Înregistrează-te',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
