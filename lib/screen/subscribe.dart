import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
//import 'package:pronto_delivery_services/screen/forgotpassword.dart';
//import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Pantalla de registro reemplazada: formulario con nombre, apellidos, teléfono y correo
class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final TextEditingController _nombreCtrl = TextEditingController();
  final TextEditingController _apellidosCtrl = TextEditingController();
  final TextEditingController _telefonoCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  final Color _accent = const Color(0xFFFFD600);

  // Añadir formatter para teléfono (máx 10 dígitos): (000) 000 0000
  final MaskTextInputFormatter _phoneFormatter = MaskTextInputFormatter(
    mask: '(###) ### ####',
    filter: {"#": RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.eager,
  );

  Future<void> _registrar() async {
    final nombre = _nombreCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final apellidos = _apellidosCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final telefono = _telefonoCtrl.text.trim();
    final email = _emailCtrl.text.trim().toLowerCase();
    final password = _passwordCtrl.text;

    if (nombre.isEmpty ||
        apellidos.isEmpty ||
        telefono.isEmpty ||
        email.isEmpty ||
        password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor completa todos los campos')),
      );
      return;
    }

    final telefonoDigitos = telefono.replaceAll(RegExp(r'\D'), '');
    if (telefonoDigitos.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El teléfono debe contener 10 dígitos'),
        ),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La contraseña debe tener al menos 6 caracteres'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    User? createdUser;

    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      createdUser = credential.user;

      if (createdUser == null) {
        throw Exception('No se pudo obtener el usuario creado');
      }

      await createdUser.updateDisplayName('$nombre $apellidos');
      await createdUser.reload();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(createdUser.uid)
          .set({
        'uid': createdUser.uid,
        'nombre': nombre,
        'apellidos': apellidos,
        'nombreCompleto': '$nombre $apellidos',
        'telefono': telefono,
        'telefonoDigitos': telefonoDigitos,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cuenta creada correctamente')),
      );
      Navigator.of(context).maybePop();
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'Ya existe una cuenta con este correo';
          break;
        case 'invalid-email':
          message = 'El correo electrónico no es válido';
          break;
        case 'weak-password':
          message = 'La contraseña es demasiado débil';
          break;
        case 'network-request-failed':
          message = 'No se pudo conectar con Firebase';
          break;
        default:
          message = 'No se pudo crear la cuenta';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (_) {
      if (createdUser != null) {
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(createdUser.uid)
              .delete();
        } catch (_) {}

        try {
          await createdUser.delete();
        } catch (_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar el perfil en Firestore. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidosCtrl.dispose();
    _telefonoCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Layout único (igual formato que forgotpassword)
    final double formMaxWidth = 800;
    const EdgeInsetsGeometry pagePadding = EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 20,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF212121)),
        title: const Text('', style: TextStyle(color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: pagePadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 36),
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
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Registro de usuario',
                            style: TextStyle(
                              color: _accent,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 0),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Completa todos los campos para tu registro.',
                            textAlign: TextAlign.left,
                            style: TextStyle(color: Colors.grey[300]),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          textAlign: TextAlign.center,
                          controller: _nombreCtrl,
                          style: const TextStyle(color: Colors.white),
                          cursorColor: _accent,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r"[A-Za-zÀ-ÿ\s-]")),
                            UpperCaseLettersFormatter(),
                          ],
                          decoration: InputDecoration(
                            contentPadding: EdgeInsets.only(left: 30),
                            labelText: 'Nombre completo',
                            labelStyle: TextStyle(color: Colors.grey[300]),
                            filled: true,
                            fillColor: Colors.black,
                            prefixIcon: Icon(
                              Icons.person,
                              color: Colors.grey[400],
                            ),
                            suffixIcon: SizedBox(width: 0),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.grey[800]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _accent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          textAlign: TextAlign.center,
                          controller: _apellidosCtrl,
                          style: const TextStyle(color: Colors.white),
                          cursorColor: _accent,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r"[A-Za-zÀ-ÿ\s-]")),
                            UpperCaseLettersFormatter(),
                          ],
                          decoration: InputDecoration(
                            contentPadding: EdgeInsets.only(left: 30),
                            labelText: 'Apellidos',
                            labelStyle: TextStyle(color: Colors.grey[300]),
                            filled: true,
                            fillColor: Colors.black,
                            prefixIcon: Icon(
                              Icons.badge,
                              color: Colors.grey[400],
                            ),
                            suffixIcon: SizedBox(width: 0),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.grey[800]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _accent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          textAlign: TextAlign.center,
                          controller: _telefonoCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            // aplicamos la máscara
                            _phoneFormatter,
                          ],
                          style: const TextStyle(color: Colors.white),
                          cursorColor: _accent,
                          decoration: InputDecoration(
                            contentPadding: EdgeInsets.only(left: 30),
                            labelText: 'Número de teléfono',
                            labelStyle: TextStyle(color: Colors.grey[300]),
                            filled: true,
                            fillColor: Colors.black,
                            prefixIcon: Icon(
                              Icons.phone,
                              color: Colors.grey[400],
                            ),
                            suffixIcon: SizedBox(
                              width: 0,
                              height: 0,
                            ),
                            // ocultar contador visual
                            counterText: '',
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.grey[800]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _accent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          textAlign: TextAlign.center,
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textCapitalization: TextCapitalization.none, // no mayúsculas automáticas
                          autocorrect: false,
                          enableSuggestions: false,
                          style: const TextStyle(color: Colors.white),
                          cursorColor: _accent,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.only(left: 30),
                            labelText: 'Correo electrónico',
                            labelStyle: TextStyle(color: Colors.grey[300]),
                            filled: true,
                            fillColor: Colors.black,
                            prefixIcon: Icon(
                              Icons.email,
                              color: Colors.grey[400],
                            ),
                            suffixIcon: SizedBox(width: 0),
                            // sin inputFormatters que conviertan a mayúsculas
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.grey[800]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _accent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          textAlign: TextAlign.center,
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          style: const TextStyle(color: Colors.white),
                          cursorColor: _accent,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.only(left: 30),
                            labelText: 'Contraseña',
                            labelStyle: TextStyle(color: Colors.grey[300]),
                            filled: true,
                            fillColor: Colors.black,
                            prefixIcon: Icon(
                              Icons.lock,
                              color: Colors.grey[400],
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: Colors.grey[400],
                              ),
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.grey[800]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _accent),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 50),
                        SizedBox(
                          height: 50,
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _registrar,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 14),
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
                                      color: Colors.black,
                                    ),
                                  )
                                : const Text(
                                    'Crear cuenta',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text(
                            'Volver',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// Formatter: deja solo letras (incluye acentos), espacios y guiones, y convierte a MAYÚSCULAS
class UpperCaseLettersFormatter extends TextInputFormatter {
  final RegExp _allowed = RegExp(r'[A-Za-zÀ-ÿ\s-]'); // letras, acentos, espacio y guion
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    // filtrar caracteres no permitidos
    final filteredChars = newValue.text.characters.where((c) => _allowed.hasMatch(c)).join();
    final upper = filteredChars.toUpperCase();
    // ajustar la posición del cursor
    final int selectionIndex = upper.length < newValue.selection.end ? upper.length : newValue.selection.end;
    return TextEditingValue(
      text: upper,
      selection: TextSelection.collapsed(offset: selectionIndex),
    );
  }
}