import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lottie/lottie.dart';
import 'package:pronto_delivery_services/screen/forgotpassword.dart';
import 'package:pronto_delivery_services/screen/subscribe.dart';
import 'package:pronto_delivery_services/screen/menu.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart'; // Añadido

class PrincipalScreen extends StatefulWidget {
  const PrincipalScreen({super.key});

  @override
  State<PrincipalScreen> createState() => _PrincipalScreenState();
}

class _PrincipalScreenState extends State<PrincipalScreen> {
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _isLoading = false;

  // Usar colores centrales desde AppColors
  // final Color _bg = AppColors.background;
  final Color accent = AppColors.accent;
  final Color grisOscuro = AppColors.darkGrey;

  String _errorMessage = '';

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _errorMessage = '';
      _isLoading = true;
    });

    final email = _userCtrl.text.trim();
    final password = _passCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor, complete todos los campos';
        _isLoading = false;
      });
      return;
    }

    try {
      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user != null) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const MenuScreen(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(
                opacity: animation,
                child: child,
              );
            },
            transitionDuration: const Duration(milliseconds: 300),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        switch (e.code) {
          case 'user-not-found':
            _errorMessage = 'No existe usuario con este correo';
            break;
          case 'wrong-password':
          case 'invalid-credential':
          case 'invalid-login-credentials':
            _errorMessage = 'Contraseña incorrecta';
            break;
          case 'invalid-email':
            _errorMessage = 'Correo electrónico inválido';
            break;
          case 'user-disabled':
            _errorMessage = 'Este usuario ha sido deshabilitado';
            break;
          case 'too-many-requests':
            _errorMessage = 'Demasiados intentos. Inténtalo más tarde';
            break;
          case 'network-request-failed':
            _errorMessage = 'No se pudo conectar con Firebase';
            break;
          default:
            _errorMessage = 'Error de autenticación';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Ocurrió un error inesperado';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Crear un FocusNode para manejar el foco
    final FocusNode passwordFocusNode = FocusNode();

    // Función para manejar el submit
    void handleSubmit() {
      _login();
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >= 1200;
          final double formMaxWidth = wide ? 480 : constraints.maxWidth * 0.92;
          final EdgeInsetsGeometry pagePadding = EdgeInsets.symmetric(
            horizontal: wide ? 48 : 16,
            vertical: 0,
          );
          Widget form = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Visibility(
                visible: true,
                child: Lottie.asset(
                  'assets/Animations/lottiesProntoApp.json',
                  // width: formMaxWidth * 0.6,
                  height: 180,
                  fit: BoxFit.contain,
                  repeat: false,
                ),
              ),
              SizedBox(height: 0),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: formMaxWidth),
                  child: Card(
                    color: Colors.grey[850],
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 20, left: 20, right: 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 10),                          
                          Text(
                            'Te damos la bienvenida',
                            style: TextStyle(
                              color: accent,
                              fontSize: wide ? 32 : 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            textAlign: TextAlign.center,
                            controller: _userCtrl,
                            style: const TextStyle(color: Colors.white),
                            cursorColor: accent,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            enableSuggestions: false,
                            // Añadir onSubmitted para manejar la tecla Enter
                            onSubmitted: (_) {
                              // Mover el foco al campo de contraseña
                              FocusScope.of(context).requestFocus(passwordFocusNode);
                            },
                            decoration: InputDecoration(
                              contentPadding: EdgeInsets.only(left: 30),
                              prefixIcon: Icon(
                                Icons.email,
                                color: Colors.grey[400],
                              ),
                              labelText: 'Correo electrónico',
                              labelStyle: TextStyle(color: Colors.grey[300]),
                              filled: true,
                              fillColor: Colors.black,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                  color: Colors.black,
                                ),
                                onPressed: null,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Colors.grey[800]!,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: accent),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            focusNode: passwordFocusNode, // Asignar el FocusNode
                            onSubmitted: (_) => handleSubmit(), // Manejar Enter en contraseña
                            textAlign: TextAlign.center,
                            controller: _passCtrl,
                            obscureText: _obscure,
                            style: const TextStyle(color: Colors.white),
                            cursorColor: accent,
                            decoration: InputDecoration(
                              contentPadding: EdgeInsets.only(left: 30),
                              prefixIcon: Icon(
                                Icons.lock,
                                color: Colors.grey[400],
                              ),
                              labelText: 'Contraseña',
                              labelStyle: TextStyle(color: Colors.grey[300]),
                              filled: true,
                              fillColor: Colors.black,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                  color: Colors.grey[400],
                                ),
                                onPressed: () {
                                  if (_passCtrl.text.isNotEmpty) {
                                    setState(() => _obscure = !_obscure);
                                  }
                                },
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Colors.grey[800]!,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: accent),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // MENSAJE DE ERROR AGREGADO
                          if (_errorMessage.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Text(
                                _errorMessage,
                                style: TextStyle(color: Colors.red[400], fontSize: 14),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : handleSubmit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: AppColors.darkGrey,
                                      ),
                                    )
                                  : const Text(
                                      'Iniciar sesión',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.darkGrey,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: Divider(color: Colors.grey[600])),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  'o',
                                  style: TextStyle(color: Colors.grey[400]),
                                ),
                              ),
                              Expanded(child: Divider(color: Colors.grey[600])),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                PageRouteBuilder(
                                  pageBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                      ) => const RecuperarContrasenaScreen(),
                                  transitionsBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                        child,
                                      ) {
                                        return FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        );
                                      },
                                  transitionDuration: const Duration(
                                    milliseconds: 300,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              '¿Olvidaste tu contraseña?',
                              style: TextStyle(color: accent),
                            ),
                          ),

                          // BOTÓN DE REGISTRO AGREGADO
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 50,
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  PageRouteBuilder(
                                    pageBuilder:
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                        ) => const RegistroScreen(),
                                    transitionsBuilder:
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                          child,
                                        ) {
                                          return FadeTransition(
                                            opacity: animation,
                                            child: child,
                                          );
                                        },
                                    transitionDuration: const Duration(
                                      milliseconds: 300,
                                    ),
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: accent),
                                foregroundColor: accent,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text('Registrarse'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          if (wide) {
            return Padding(
              padding: pagePadding,
              child: Row(
                children: [
                  Expanded(flex: 5, child: form),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 7,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(0),
                      child: Center(
                        child: Lottie.asset(
                          height: 400,
                          'assets/Animations/food2.json',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          } else {
            return SingleChildScrollView(
              padding: pagePadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 36),
                  form,
                  const SizedBox(height: 24),
                  Text(
                    'Bienvenido a Pronto la plataforma de delivery local',
                    style: TextStyle(color: Colors.grey[400]),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }
}
