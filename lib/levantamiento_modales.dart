import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'editor_foto_widget.dart';
import 'levantamiento_pdf_service.dart';
import 'supabase_service.dart';

@JS('window.open')
external void _abrirVentanaExterna(JSString url, JSString target);

Future<void> compartirReportePorWhatsApp({
  required String tituloTrabajo,
  required String clienteProveedor,
  required String tipoEntidad,
  required String pdfUrl,
  Uint8List? pdfBytesOpcionales,
}) async {
  final limpio = tituloTrabajo
      .trim()
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final nombreArchivo = 'Levantamiento_${limpio.isEmpty ? 'Reporte' : limpio}.pdf';

  try {
    Uint8List? bytesFinales = pdfBytesOpcionales;

    if (bytesFinales == null && pdfUrl.isNotEmpty) {
      final respuesta = await web.window.fetch(pdfUrl.toJS).toDart;
      final buffer = await respuesta.arrayBuffer().toDart;
      bytesFinales = buffer.toDart.asUint8List();
    }

    if (bytesFinales != null) {
      final blob = web.Blob(
        [bytesFinales.toJS].toJS,
        web.BlobPropertyBag(type: 'application/pdf'),
      );
      final archivoPdf = web.File(
        [blob].toJS,
        nombreArchivo,
        web.FilePropertyBag(type: 'application/pdf'),
      );

      final shareData = web.ShareData(
        files: [archivoPdf].toJS,
        title: 'Reporte: $tituloTrabajo',
        text: 'Reporte fotográfico ($tipoEntidad: $clienteProveedor)',
      );

      if (web.window.navigator.canShare(shareData)) {
        await web.window.navigator.share(shareData).toDart;
        return;
      }

      LevantamientoPdfService.descargarPdfNavegador(
        pdfBytes: bytesFinales,
        tituloTrabajo: tituloTrabajo,
      );
    }
  } catch (_) {}

  final mensaje = StringBuffer()
    ..writeln('Hola, te comparto el *Reporte de Levantamiento Fotográfico* (archivo PDF adjunto):')
    ..writeln('📋 *Trabajo:* $tituloTrabajo')
    ..writeln('🏢 *$tipoEntidad:* $clienteProveedor');

  final uriWhatsapp = Uri.https('wa.me', '/', {'text': mensaje.toString()});
  _abrirVentanaExterna(uriWhatsapp.toString().toJS, '_blank'.toJS);
}
Future<EvidenciaFotoItem?> mostrarModalEvidenciaFoto(
  BuildContext context, {
  EvidenciaFotoItem? itemExistente,
}) async {
  final descCtrl = TextEditingController(text: itemExistente?.descripcion ?? '');
  EvidenciaFotoItem? resultado = itemExistente;
  String? nombreArchivo = itemExistente != null ? 'Imagen cargada en memoria' : null;
  bool procesando = false;
  String? errorMsg;
  final editorCtrl = EditorFotoController();

    await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,

    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateModal) {
        final tecladoAltura = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: tecladoAltura),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.90,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCBD5E1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            itemExistente == null ? Icons.add_a_photo_rounded : Icons.edit_note_rounded,
                            color: const Color(0xFF0284C7),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              itemExistente == null ? 'Agregar Evidencia Fotográfica' : 'Editar Evidencia',
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              resultado = null;
                              Navigator.of(ctx).pop();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (resultado != null) ...[
                        EditorFotoConAnotaciones(
                          key: ValueKey(resultado!.id),
                          imageBytes: resultado!.bytesOriginales,
                          controller: editorCtrl,
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.photo_camera_rounded, size: 18),
                              label: const Text('Tomar Foto', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                              ),
                              onPressed: procesando
                                  ? null
                                  : () async {
                                      final captura = await tomarFotoConCamaraWeb();
                                      if (captura != null) {
                                        setStateModal(() {
                                          procesando = true;
                                          errorMsg = null;
                                        });
                                        final comprimidos = await LevantamientoPdfService.optimizarImagenMemoria(captura.bytes);

                                        setStateModal(() {
                                          nombreArchivo = captura.nombre;
                                          editorCtrl.tieneAnotaciones = false;
                                          resultado = EvidenciaFotoItem(
                                            id: DateTime.now().microsecondsSinceEpoch.toString(),
                                            bytesOriginales: captura.bytes,
                                            bytesComprimidos: comprimidos,
                                            descripcion: descCtrl.text,
                                          );
                                          procesando = false;
                                        });
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.photo_library_rounded, size: 18),
                              label: Text(
                                nombreArchivo ?? 'Galería',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 11),
                              ),
                              onPressed: procesando
                                  ? null
                                  : () async {
                                      final files = await FilePicker.pickFiles(type: FileType.image);
                                      if (files.isNotEmpty) {
                                        setStateModal(() {
                                          procesando = true;
                                          errorMsg = null;
                                        });
                                        final archivo = files.first;
                                        final rawBytes = await archivo.readAsBytes();
                                        final comprimidos = await LevantamientoPdfService.optimizarImagenMemoria(rawBytes);

                                        setStateModal(() {
                                          nombreArchivo = archivo.name;
                                          editorCtrl.tieneAnotaciones = false;
                                          resultado = EvidenciaFotoItem(
                                            id: DateTime.now().microsecondsSinceEpoch.toString(),
                                            bytesOriginales: rawBytes,
                                            bytesComprimidos: comprimidos,
                                            descripcion: descCtrl.text,
                                          );
                                          procesando = false;
                                        });
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        maxLines: 3,
                        scrollPadding: const EdgeInsets.only(bottom: 120),
                        decoration: const InputDecoration(
                          labelText: 'Descripción o hallazgo de esta imagen',
                          hintText: 'Ej. Tablero principal sin tapa de protección en área norte...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 8),
                        Text(errorMsg!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.check_rounded, size: 19),
                          label: Text(
                            itemExistente == null ? 'Agregar al Reporte' : 'Guardar Cambios',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: procesando
                              ? null
                              : () async {
                                  if (resultado == null) {
                                    setStateModal(() => errorMsg = 'Toma o selecciona una fotografía primero.');
                                    return;
                                  }
                                  setStateModal(() => procesando = true);
                                  if (editorCtrl.tieneAnotaciones) {
                                    final anotada = await editorCtrl.exportarImagenAnotada();
                                    if (anotada != null) {
                                      resultado!.bytesOriginales = anotada;
                                      resultado!.bytesComprimidos =
    await LevantamientoPdfService.optimizarImagenMemoria(anotada);

                                    }
                                  }
                                  resultado!.descripcion = descCtrl.text.trim();
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                },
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
    ),
  );

  return resultado;
}

Future<void> mostrarModalZoomImagen(
  BuildContext context, {
  required EvidenciaFotoItem item,
  required int numeroEvidencia,
  required VoidCallback onEditar,
  required VoidCallback onEliminar,
}) async {
  final transformCtrl = TransformationController();

  await showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF0F172A),
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 850, maxHeight: 680),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFF1E293B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.zoom_in_rounded, color: Color(0xFF38BDF8), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Evidencia #$numeroEvidencia (Zoom táctil o rueda)',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Restablecer Zoom',
                    icon: const Icon(Icons.fit_screen_rounded, color: Colors.white70, size: 20),
                    onPressed: () => transformCtrl.value = Matrix4.identity(),
                  ),
                  IconButton(
                    tooltip: 'Editar foto o descripción',
                    icon: const Icon(Icons.edit_rounded, color: Color(0xFF38BDF8), size: 20),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onEditar();
                    },
                  ),
                  IconButton(
                    tooltip: 'Eliminar evidencia',
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171), size: 20),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onEliminar();
                    },
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                transformationController: transformCtrl,
                minScale: 0.8,
                maxScale: 5.0,
                child: Center(
                  child: Image.memory(item.bytesOriginales, fit: BoxFit.contain),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Color(0xFF1E293B),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
              ),
              child: Text(
                item.descripcion.isEmpty ? 'Sin descripción registrada.' : item.descripcion,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
Future<void> mostrarModalVisorPdfHistorial(
  BuildContext context, {
  required Map<String, dynamic> reporte,
}) async {
  final pdfUrl = (reporte['pdf_url'] ?? '').toString();
  final titulo = (reporte['titulo_trabajo'] ?? 'Reporte').toString();
  final cliente = (reporte['cliente_proveedor'] ?? '').toString();
  final tipo = (reporte['tipo_entidad'] ?? 'Cliente').toString();

  final viewType = 'visor-pdf-${DateTime.now().microsecondsSinceEpoch}';

  ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
    final iframe = web.document.createElement('iframe') as web.HTMLIFrameElement;
    iframe.src = pdfUrl;
    iframe.style.border = 'none';
    iframe.style.width = '100%';
    iframe.style.height = '100%';
    return iframe;
  });

  await showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 740),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1D4ED8), Color(0xFF0284C7)],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '$tipo: $cliente',
                          style: const TextStyle(color: Color(0xFFE0F2FE), fontSize: 11.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => compartirReportePorWhatsApp(
                      tituloTrabajo: titulo,
                      clienteProveedor: cliente,
                      tipoEntidad: tipo,
                      pdfUrl: pdfUrl,
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFFE2E8F0),
                child: HtmlElementView(viewType: viewType),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
Future<bool> mostrarModalAltaUsuario(BuildContext context) async {
  final nombreCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool guardando = false;
  bool creado = false;
  String? errorMsg;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateModal) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF0284C7)),
            SizedBox(width: 8),
            Text('Nuevo Usuario / Cliente', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre o Empresa (saldrá en su PDF)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico *',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passCtrl,
                decoration: const InputDecoration(
                  labelText: 'Contraseña (mínimo 6 caracteres) *',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(errorMsg!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          ElevatedButton.icon(
            icon: guardando
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: Text(guardando ? 'Creando...' : 'Crear Acceso'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
            ),
            onPressed: guardando
                ? null
                : () async {
                    if (emailCtrl.text.trim().isEmpty || passCtrl.text.trim().length < 6) {
                      setStateModal(() => errorMsg = 'Ingresa un correo válido y contraseña de al menos 6 caracteres.');
                      return;
                    }
                    setStateModal(() {
                      guardando = true;
                      errorMsg = null;
                    });
                    try {
                      await SupabaseService.crearUsuarioEmpleado(
                        email: emailCtrl.text,
                        password: passCtrl.text,
                        nombre: nombreCtrl.text,
                      );
                      creado = true;
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setStateModal(() => errorMsg = e.toString());
                    } finally {
                      if (ctx.mounted) setStateModal(() => guardando = false);
                    }
                  },
          ),
        ],
      ),
    ),
  );
  return creado;
}

/// Modal 5: Editar usuario existente (cambiar nombre, contraseña o suspender acceso)
Future<bool> mostrarModalEditarUsuario(
  BuildContext context, {
  required Map<String, dynamic> usuario,
}) async {
  final userId = (usuario['id'] ?? '').toString();
  final email = (usuario['email'] ?? '').toString();
  final nombreCtrl = TextEditingController(text: (usuario['nombre'] ?? '').toString());
  final passCtrl = TextEditingController();
  bool suspendido = (usuario['suspendido'] ?? false) as bool;
  bool guardando = false;
  bool actualizado = false;
  String? errorMsg;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateModal) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.manage_accounts_rounded, color: Color(0xFF0284C7)),
            SizedBox(width: 8),
            Text('Editar Usuario / Cliente', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Correo: $email',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre o Empresa',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña (dejar vacío para no cambiar)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Suspender acceso', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                subtitle: const Text(
                  'Bloquea el inicio de sesión sin borrar sus reportes',
                  style: TextStyle(fontSize: 11.5),
                ),
                activeThumbColor: const Color(0xFFDC2626),
                value: suspendido,
                onChanged: (v) => setStateModal(() => suspendido = v),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          ElevatedButton.icon(
            icon: guardando
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_rounded, size: 18),
            label: Text(guardando ? 'Guardando...' : 'Guardar Cambios'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
            ),
            onPressed: guardando
                ? null
                : () async {
                    if (passCtrl.text.trim().isNotEmpty && passCtrl.text.trim().length < 6) {
                      setStateModal(() => errorMsg = 'La nueva contraseña debe tener al menos 6 caracteres.');
                      return;
                    }
                    setStateModal(() {
                      guardando = true;
                      errorMsg = null;
                    });
                    try {
                      await SupabaseService.adminEditarUsuario(
                        userId: userId,
                        nombre: nombreCtrl.text,
                        nuevaPassword: passCtrl.text,
                        suspender: suspendido,
                      );
                      actualizado = true;
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setStateModal(() => errorMsg = e.toString());
                    } finally {
                      if (ctx.mounted) setStateModal(() => guardando = false);
                    }
                  },
          ),
        ],
      ),
    ),
  );
  return actualizado;
}
