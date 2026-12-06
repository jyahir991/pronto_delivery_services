import 'package:flutter/material.dart';

class RecuperarContrasenaScreen extends StatefulWidget {
  const RecuperarContrasenaScreen({super.key});

  @override
  State<RecuperarContrasenaScreen> createState() => _RecuperarContrasenaScreenState();
}

class _RecuperarContrasenaScreenState extends State<RecuperarContrasenaScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final Color _bg = Colors.white;
  final Color _accent = const Color.fromARGB(220, 255, 213, 0);
  final Color grisOscuro = const Color(0xFF212121); // gris oscuro

  void _enviarEnlace() {
    // TODO: implementar envío de enlace de recuperación
    debugPrint('Enviar enlace a: ${_emailCtrl.text}');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Si existe el correo, se enviará un enlace de recuperación.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF212121) ),
        title: const Text('', style: TextStyle(color: Colors.white)),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >=800000;
          //final double formMaxWidth = wide ? 480 : constraints.maxWidth * 0.92;
          final EdgeInsetsGeometry pagePadding = EdgeInsets.symmetric(
            horizontal: wide ? 48 : 16,
            vertical: wide ? 32 : 20,
          );
          Widget form = Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 800),
              child: Card(                       
                color: Colors.grey[850],
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      Text(
                        'Recuperar contraseña',
                        style: TextStyle(color: _accent, fontSize: wide ? 28 : 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 40),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Introduce tu correo para recibir un enlace de recuperación.',
                          textAlign: TextAlign.left,
                          style: TextStyle(color: Colors.grey[300]),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        textAlign: TextAlign.center,
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(color: Colors.white),
                        cursorColor: _accent,
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.only(left: 30),
                          labelText: 'Correo electrónico',
                          labelStyle: TextStyle(color: Colors.grey[300]),
                          filled: true,
                          fillColor: Colors.black,
                          prefixIcon: Icon( 
                            Icons.email,
                            color: Colors.grey[400],
                          ),
                          suffixIcon: SizedBox(width: 10),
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
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _enviarEnlace,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Enviar enlace'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Volver', style: TextStyle(color: Colors.grey)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          if (wide) {
            return Padding(
              padding: pagePadding,
              child: Row(
                children: [
                  Expanded(flex: 5, child: form),
                  const SizedBox(width: 24),
                  Image(
                    image: AssetImage('assets/images/forgot_password_illustration.png'),
                    fit: BoxFit.contain,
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
    _emailCtrl.dispose();
    super.dispose();
  }
}