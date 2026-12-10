import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'levantamiento_modales.dart';
import 'levantamiento_pdf_service.dart';
import 'levantamiento_widgets.dart';
import 'supabase_service.dart';

import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'dart:typed_data';




void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  runApp(const LevantamientosPdfApp());
}

class LevantamientosPdfApp extends StatelessWidget {
  const LevantamientosPdfApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Levantamientos Fotográficos PDF',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFFE2E8F0),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1D4ED8)),
      ),
      home: const PuertaAutenticacion(),
    );
  }
}

class PuertaAutenticacion extends StatelessWidget {
  const PuertaAutenticacion({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseService.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final sesion = SupabaseService.client.auth.currentSession;
        if (sesion == null) {
          return const LoginLevantamientosPage();
        }
        return const PrincipalLevantamientosPage();
      },
    );
  }
}
class LoginLevantamientosPage extends StatefulWidget {
  const LoginLevantamientosPage({super.key});

  @override
  State<LoginLevantamientosPage> createState() => _LoginLevantamientosPageState();
}

class _LoginLevantamientosPageState extends State<LoginLevantamientosPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _cargando = false;
  bool _verClave = false;
  String? _error;

  Future<void> _entrar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await SupabaseService.client.auth.signInWithPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'No se pudo iniciar sesión. Verifica tu conexión.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: Container(
          width: 400,
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1D4ED8), Color(0xFF06B6D4)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.photo_camera_back_rounded, size: 40, color: Colors.white),
              ),
              const SizedBox(height: 16),
              const Text(
                'LEVANTAMIENTOS PDF',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Reportes fotográficos profesionales e historial en la nube',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passCtrl,
                obscureText: !_verClave,
                onSubmitted: (_) => _entrar(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_verClave ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _verClave = !_verClave),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _cargando ? null : _entrar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _cargando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Iniciar Sesión', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PrincipalLevantamientosPage extends StatefulWidget {
  const PrincipalLevantamientosPage({super.key});

  @override
  State<PrincipalLevantamientosPage> createState() => _PrincipalLevantamientosPageState();
}

class _PrincipalLevantamientosPageState extends State<PrincipalLevantamientosPage> {
  final _tituloCtrl = TextEditingController();
  final _clienteCtrl = TextEditingController();
  final _buscadorCtrl = TextEditingController();

  // Control de vista activa desde el menú lateral: 'constructor', 'historial', 'usuarios'
  String _vistaActiva = 'constructor';
  String _tipoEntidad = 'Cliente';
  final List<EvidenciaFotoItem> _evidencias = [];
  bool _procesandoPdf = false;
  String _filtroBusqueda = '';

  // Caché en memoria para que el historial y usuarios carguen sin parpadeo
  List<Map<String, dynamic>> _historialReportes = [];
  bool _cargandoHistorial = true;

  List<Map<String, dynamic>> _listaUsuarios = [];
  bool _cargandoUsuarios = false;

  @override
  void initState() {
    super.initState();
    _recargarHistorial();
    if (SupabaseService.esAdmin) {
      _recargarUsuarios();
    }
  }

  Future<void> _recargarHistorial() async {
    try {
      final datos = await SupabaseService.obtenerHistorialUsuario();
      if (mounted) {
        setState(() {
          _historialReportes = datos;
          _cargandoHistorial = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _cargandoHistorial = false);
    }
  }

  Future<void> _recargarUsuarios() async {
    if (!SupabaseService.esAdmin) return;
    setState(() => _cargandoUsuarios = true);
    try {
      final datos = await SupabaseService.adminListarUsuarios();
      if (mounted) {
        setState(() {
          _listaUsuarios = datos;
          _cargandoUsuarios = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _cargandoUsuarios = false);
    }
  }
  void _limpiarConstructor() {
    setState(() {
      _tituloCtrl.clear();
      _clienteCtrl.clear();
      _tipoEntidad = 'Cliente';
      _evidencias.clear();
    });
  }

  Future<void> _agregarNuevaEvidencia() async {
    final nueva = await mostrarModalEvidenciaFoto(context);
    if (nueva != null) {
      setState(() => _evidencias.add(nueva));
    }
  }


      Future<void> _agregarVariasFotosGaleria() async {
    final completer = Completer<List<web.File>>();
    final input = web.document.createElement('input') as web.HTMLInputElement
      ..type = 'file'
      ..accept = 'image/*'
      ..multiple = true;

    input.onChange.listen((_) {
      final lista = <web.File>[];
      final files = input.files;
      if (files != null) {
        for (int i = 0; i < files.length; i++) {
          final item = files.item(i);
          if (item != null) lista.add(item);
        }
      }
      if (!completer.isCompleted) completer.complete(lista);
    });

    input.click();
    final seleccionados = await completer.future;
    if (seleccionados.isEmpty) return;

    setState(() => _procesandoPdf = true);
    try {
      for (final file in seleccionados) {
        final readerCompleter = Completer<Uint8List>();
        final reader = web.FileReader()..readAsArrayBuffer(file);
        reader.onLoadEnd.listen((_) {
          final buffer = (reader.result as JSArrayBuffer).toDart;
          if (!readerCompleter.isCompleted) {
            readerCompleter.complete(buffer.asUint8List());
          }
        });

        final rawBytes = await readerCompleter.future;
        final comprimidos = await LevantamientoPdfService.optimizarImagenMemoria(rawBytes);
        if (mounted) {
          setState(() {
            _evidencias.add(
              EvidenciaFotoItem(
                id: '${DateTime.now().microsecondsSinceEpoch}_${file.name}',
                bytesOriginales: rawBytes,
                bytesComprimidos: comprimidos,
                descripcion: '',
              ),
            );
          });
        }
      }
    } finally {
      if (mounted) setState(() => _procesandoPdf = false);
    }
  }



  Future<void> _editarEvidencia(int index) async {
    final editada = await mostrarModalEvidenciaFoto(
      context,
      itemExistente: _evidencias[index],
    );
    if (editada != null) {
      setState(() => _evidencias[index] = editada);
    }
  }

  Future<void> _generarGuardarYCompartir({required bool abrirWhatsappAlTerminar}) async {
    final titulo = _tituloCtrl.text.trim();
    final cliente = _clienteCtrl.text.trim();

    if (titulo.isEmpty || cliente.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa el Título del Trabajo y el Cliente o Proveedor.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    if (_evidencias.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agrega al menos una fotografía con su descripción.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() => _procesandoPdf = true);
    try {
      final pdfBytes = await LevantamientoPdfService.construirPdfBytes(
        tituloTrabajo: titulo,
        clienteProveedor: cliente,
        tipoEntidad: _tipoEntidad,
        evidencias: _evidencias,
        elaboradoPor: SupabaseService.etiquetaUsuarioActual,
      );

      final subido = await SupabaseService.subirPdfHistorial(
        pdfBytes: pdfBytes,
        tituloTrabajo: titulo,
      );

      await SupabaseService.registrarReporteHistorial(
        tituloTrabajo: titulo,
        clienteProveedor: cliente,
        tipoEntidad: _tipoEntidad,
        cantidadFotos: _evidencias.length,
        pdfUrl: subido['pdf_url']!,
        nombreArchivo: subido['nombre_archivo']!,
      );

      await _recargarHistorial();

      LevantamientoPdfService.descargarPdfNavegador(
        pdfBytes: pdfBytes,
        tituloTrabajo: titulo,
      );

      if (abrirWhatsappAlTerminar) {
        await compartirReportePorWhatsApp(
          tituloTrabajo: titulo,
          clienteProveedor: cliente,
          tipoEntidad: _tipoEntidad,
          pdfUrl: subido['pdf_url']!,
          pdfBytesOpcionales: pdfBytes,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF guardado en tu historial y descargado correctamente.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
        _limpiarConstructor();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al generar PDF: $e'), backgroundColor: const Color(0xFFDC2626)),
        );
      }
    } finally {
      if (mounted) setState(() => _procesandoPdf = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final esAdmin = SupabaseService.esAdmin;
    final etiquetaUsuario = SupabaseService.etiquetaUsuarioActual;

    String tituloBarra = 'NUEVO LEVANTAMIENTO';
    if (_vistaActiva == 'historial') tituloBarra = 'MI HISTORIAL PDF';
    if (_vistaActiva == 'usuarios') tituloBarra = 'GESTIÓN DE USUARIOS';

    return Scaffold(
      backgroundColor: const Color(0xFFE2E8F0),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xFF1D4ED8),
                Color(0xFF0284C7),
                Color(0xFF06B6D4),
              ],
            ),
            boxShadow: [
              BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
            ],
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tituloBarra,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    const Icon(Icons.account_circle_outlined, size: 13, color: Color(0xFFE0F2FE)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        etiquetaUsuario,
                        style: const TextStyle(fontSize: 11, color: Color(0xFFE0F2FE)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Cerrar Sesión',
                icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 22),
                onPressed: () => SupabaseService.client.auth.signOut(),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 42, 18, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF06B6D4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.photo_camera_back_rounded, color: Color(0xFF0F172A), size: 26),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'LEVANTAMIENTOS PDF',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    etiquetaUsuario,
                    style: const TextStyle(color: Color(0xFFBAE6FD), fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(
                Icons.add_a_photo_rounded,
                color: _vistaActiva == 'constructor' ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
              ),
              title: const Text('Constructor de Reporte', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text('Armar nuevo levantamiento PDF', style: TextStyle(fontSize: 11.5)),
              selected: _vistaActiva == 'constructor',
              selectedTileColor: const Color(0xFFEFF6FF),
              onTap: () {
                setState(() => _vistaActiva = 'constructor');
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              leading: Icon(
                Icons.folder_special_rounded,
                color: _vistaActiva == 'historial' ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
              ),
              title: Text(
                'Historial de PDFs (${_historialReportes.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: const Text('Ver vista previa y reenviar', style: TextStyle(fontSize: 11.5)),
              selected: _vistaActiva == 'historial',
              selectedTileColor: const Color(0xFFEFF6FF),
              onTap: () {
                setState(() => _vistaActiva = 'historial');
                Navigator.of(context).pop();
                _recargarHistorial();
              },
            ),
            if (esAdmin) ...[
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.manage_accounts_rounded,
                  color: _vistaActiva == 'usuarios' ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
                ),
                title: const Text('Administrar Usuarios', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Alta, edición y suspensión', style: TextStyle(fontSize: 11.5)),
                selected: _vistaActiva == 'usuarios',
                selectedTileColor: const Color(0xFFEFF6FF),
                onTap: () {
                  setState(() => _vistaActiva = 'usuarios');
                  Navigator.of(context).pop();
                  _recargarUsuarios();
                },
              ),
            ],
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Color(0xFFDC2626)),
              title: const Text('Cerrar Sesión', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
              onTap: () => SupabaseService.client.auth.signOut(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: _vistaActiva == 'constructor'
                ? _construirVistaConstructor()
                : _vistaActiva == 'historial'
                    ? _construirVistaHistorial()
                    : _construirVistaUsuarios(),
          ),
        ),
      ),
    );
  }

  Widget _construirVistaConstructor() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.build_circle_rounded, color: Color(0xFF1D4ED8), size: 22),
                  SizedBox(width: 8),
                  Text(
                    'DATOS DEL LEVANTAMIENTO',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              if (_evidencias.isNotEmpty || _tituloCtrl.text.isNotEmpty || _clienteCtrl.text.isNotEmpty)
                TextButton.icon(
                  onPressed: _procesandoPdf ? null : _limpiarConstructor,
                  icon: const Icon(Icons.cleaning_services_rounded, size: 16, color: Color(0xFF64748B)),
                  label: const Text('Limpiar todo', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final esAncho = constraints.maxWidth >= 750;
              final campoTitulo = TextField(
                controller: _tituloCtrl,
                decoration: const InputDecoration(
                  labelText: 'Título del Trabajo *',
                  hintText: 'Ej. Mantenimiento Preventivo Subestación B',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              );
              final campoEntidad = Row(
                children: [
                  SizedBox(
                    width: 135,
                    child: DropdownButtonFormField<String>(
                      initialValue: _tipoEntidad,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Cliente', child: Text('Cliente')),
                        DropdownMenuItem(value: 'Proveedor', child: Text('Proveedor')),
                      ],
                      onChanged: (v) => setState(() => _tipoEntidad = v ?? 'Cliente'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _clienteCtrl,
                      decoration: InputDecoration(
                        labelText: 'Nombre del $_tipoEntidad *',
                        hintText: 'Ej. Industrias ACISSA S.A.',
                        prefixIcon: const Icon(Icons.business_rounded),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              );

              if (esAncho) {
                return Row(
                  children: [
                    Expanded(flex: 5, child: campoTitulo),
                    const SizedBox(width: 12),
                    Expanded(flex: 5, child: campoEntidad),
                  ],
                );
              }
              return Column(
                children: [
                  campoTitulo,
                  const SizedBox(height: 10),
                  campoEntidad,
                ],
              );
            },
          ),

            const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
                       Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _procesandoPdf ? null : _agregarNuevaEvidencia,
                    icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                    label: Text(
                      'Agregar Foto (${_evidencias.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _procesandoPdf ? null : _agregarVariasFotosGaleria,
                    icon: const Icon(Icons.photo_library_rounded, size: 18, color: Color(0xFF1D4ED8)),
                    label: const Text(
                      'Cargar Varias',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1D4ED8)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1D4ED8), width: 1.3),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
              ),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _procesandoPdf
                        ? null
                        : () => _generarGuardarYCompartir(abrirWhatsappAlTerminar: false),
                    icon: _procesandoPdf
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: Text(
                      _procesandoPdf ? 'Procesando...' : 'Guardar en Historial y Descargar',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4ED8),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _procesandoPdf
                        ? null
                        : () => _generarGuardarYCompartir(abrirWhatsappAlTerminar: true),
                    icon: const Icon(Icons.send_rounded, size: 17),
                    label: const Text(
                      'Guardar y Enviar WhatsApp',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_evidencias.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 34),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Column(
                children: [
                  Icon(Icons.add_photo_alternate_outlined, size: 40, color: Color(0xFF94A3B8)),
                  SizedBox(height: 8),
                  Text(
                    'Toca "Agregar Foto" para tomar o elegir imágenes y armar tu reporte.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                int columnas = 1;
                if (constraints.maxWidth >= 1000) {
                  columnas = 4;
                } else if (constraints.maxWidth >= 700) {
                  columnas = 3;
                } else if (constraints.maxWidth >= 460) {
                  columnas = 2;
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _evidencias.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnas,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.05,
                  ),
                  itemBuilder: (context, index) {
                    final item = _evidencias[index];
                    return TarjetaEvidenciaMemoria(
                      item: item,
                      numero: index + 1,
                      onZoom: () => mostrarModalZoomImagen(
                        context,
                        item: item,
                        numeroEvidencia: index + 1,
                        onEditar: () => _editarEvidencia(index),
                        onEliminar: () => setState(() => _evidencias.removeAt(index)),
                      ),
                      onEditar: () => _editarEvidencia(index),
                      onEliminar: () => setState(() => _evidencias.removeAt(index)),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
  Widget _construirVistaHistorial() {
    final filtrados = _filtroBusqueda.isEmpty
        ? _historialReportes
        : _historialReportes.where((r) {
            final t = (r['titulo_trabajo'] ?? '').toString().toLowerCase();
            final c = (r['cliente_proveedor'] ?? '').toString().toLowerCase();
            return t.contains(_filtroBusqueda) || c.contains(_filtroBusqueda);
          }).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final esAncho = constraints.maxWidth >= 700;
              final encabezado = const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MI HISTORIAL DE REPORTES PDF',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: Color(0xFF0F172A)),
                  ),
                  Text(
                    'Visualiza la vista previa antes de enviar o comparte el archivo por WhatsApp',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              );
              final buscador = SizedBox(
                width: esAncho ? 300 : double.infinity,
                child: TextField(
                  controller: _buscadorCtrl,
                  onChanged: (v) => setState(() => _filtroBusqueda = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Buscar por trabajo o cliente...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: _filtroBusqueda.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 17),
                            onPressed: () {
                              _buscadorCtrl.clear();
                              setState(() => _filtroBusqueda = '');
                            },
                          )
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              );

              if (esAncho) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: encabezado),
                    const SizedBox(width: 12),
                    buscador,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  encabezado,
                  const SizedBox(height: 10),
                  buscador,
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          if (_cargandoHistorial)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtrados.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 34),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Center(
                child: Text(
                  'Aún no tienes reportes PDF guardados en tu historial.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                int columnas = 1;
                double proporcion = 1.45;
                if (constraints.maxWidth >= 1100) {
                  columnas = 4;
                  proporcion = 1.15;
                } else if (constraints.maxWidth >= 800) {
                  columnas = 3;
                  proporcion = 1.2;
                } else if (constraints.maxWidth >= 520) {
                  columnas = 2;
                  proporcion = 1.25;
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtrados.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnas,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: proporcion,
                  ),
                  itemBuilder: (context, index) {
                    return TarjetaHistorialPdf(
                      reporte: filtrados[index],
                      onEliminado: _recargarHistorial,
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
  Widget _construirVistaUsuarios() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'USUARIOS Y CLIENTES REGISTRADOS',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'Crea accesos, restablece claves o suspende suscripciones',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final creado = await mostrarModalAltaUsuario(context);
                  if (creado) {
                    await _recargarUsuarios();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Usuario creado correctamente.'),
                          backgroundColor: Color(0xFF16A34A),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Nuevo Usuario', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_cargandoUsuarios)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_listaUsuarios.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No hay usuarios registrados.')),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _listaUsuarios.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),

              itemBuilder: (context, index) {
                final u = _listaUsuarios[index];
                final email = (u['email'] ?? '').toString();
                final nombre = (u['nombre'] ?? '').toString();
                final suspendido = (u['suspendido'] ?? false) as bool;
                final esCuentaAdmin = email.toLowerCase() == SupabaseService.adminEmail.toLowerCase();

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: suspendido ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: suspendido ? const Color(0xFFFCA5A5) : const Color(0xFFCBD5E1),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: esCuentaAdmin
                            ? const Color(0xFF1D4ED8)
                            : suspendido
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF0284C7),
                        child: Icon(
                          esCuentaAdmin ? Icons.admin_panel_settings_rounded : Icons.person_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    nombre.isNotEmpty ? nombre : email,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: esCuentaAdmin
                                        ? const Color(0xFFDBEAFE)
                                        : suspendido
                                            ? const Color(0xFFFEE2E2)
                                            : const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    esCuentaAdmin
                                        ? 'ADMIN'
                                        : suspendido
                                            ? 'SUSPENDIDO'
                                            : 'ACTIVO',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: esCuentaAdmin
                                          ? const Color(0xFF1E40AF)
                                          : suspendido
                                              ? const Color(0xFF991B1B)
                                              : const Color(0xFF166534),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (nombre.isNotEmpty)
                              Text(email, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                      if (!esCuentaAdmin) ...[
                        IconButton(
                          tooltip: 'Editar o suspender',
                          icon: const Icon(Icons.edit_rounded, color: Color(0xFF0284C7)),
                          onPressed: () async {
                            final editado = await mostrarModalEditarUsuario(context, usuario: u);
                            if (editado) await _recargarUsuarios();
                          },
                        ),
                        IconButton(
                          tooltip: 'Eliminar usuario',
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
                          onPressed: () async {
                            final confirmar = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Eliminar Usuario', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                content: Text('¿Seguro que deseas eliminar la cuenta de $email y todos sus reportes?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                                    onPressed: () => Navigator.of(ctx).pop(true),
                                    child: const Text('Eliminar'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmar == true) {
                              await SupabaseService.adminEliminarUsuario((u['id'] ?? '').toString());
                              await _recargarUsuarios();
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
