import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  // REEMPLAZA ESTOS DOS VALORES CON LOS DE TU PROYECTO DE LEVANTAMIENTOS EN SUPABASE:
  static const String supabaseUrl = 'https://xxvvvpcebtottmlxazfx.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_ofb0OPeLYbkTjz0RjOXl7w_vjPKRXBy';

  static const String adminEmail = 'desarrollosia.felix@gmail.com';
  static const String bucketName = 'levantamientos-pdf';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;

  static User? get usuarioActual => client.auth.currentUser;

  static bool get esAdmin {
    final email = usuarioActual?.email?.toLowerCase().trim() ?? '';
    return email == adminEmail.toLowerCase();
  }

  static String get etiquetaUsuarioActual {
    final user = usuarioActual;
    if (user == null) return 'Invitado';
    final nombre = (user.userMetadata?['nombre'] ?? '').toString().trim();
    final correo = (user.email ?? '').trim();
    if (esAdmin) {
      return nombre.isNotEmpty ? '$nombre (Admin)' : 'Administrador ($correo)';
    }
    return nombre.isNotEmpty ? '$nombre ($correo)' : correo;
  }

  // Subir únicamente el PDF final al bucket levantamientos-pdf y obtener su URL pública
  static Future<Map<String, String>> subirPdfHistorial({
    required Uint8List pdfBytes,
    required String tituloTrabajo,
  }) async {
    final limpio = tituloTrabajo
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final nombreArchivo =
        'Levantamiento_${limpio.isEmpty ? 'Reporte' : limpio}_${DateTime.now().millisecondsSinceEpoch}.pdf';

    await client.storage.from(bucketName).uploadBinary(
          nombreArchivo,
          pdfBytes,
          fileOptions: const FileOptions(
            contentType: 'application/pdf',
            upsert: true,
          ),
        );

    final publicUrl = client.storage.from(bucketName).getPublicUrl(nombreArchivo);

    return {
      'pdf_url': publicUrl,
      'nombre_archivo': nombreArchivo,
    };
  }

  // Registrar el reporte en la tabla reportes_pdf para el historial
  static Future<void> registrarReporteHistorial({
    required String tituloTrabajo,
    required String clienteProveedor,
    required String tipoEntidad,
    required int cantidadFotos,
    required String pdfUrl,
    required String nombreArchivo,
  }) async {
    await client.from('reportes_pdf').insert({
      'titulo_trabajo': tituloTrabajo.trim(),
      'cliente_proveedor': clienteProveedor.trim(),
      'tipo_entidad': tipoEntidad.trim(),
      'cantidad_fotos': cantidadFotos,
      'pdf_url': pdfUrl,
      'nombre_archivo': nombreArchivo,
      'creado_por': etiquetaUsuarioActual,
    });
  }

  // Eliminar un reporte del historial y borrar su archivo PDF del Storage
  static Future<void> eliminarReporteHistorial(Map<String, dynamic> reporte) async {
    final id = reporte['id'];
    final nombreArchivo = (reporte['nombre_archivo'] ?? '').toString();

    if (nombreArchivo.isNotEmpty) {
      try {
        await client.storage.from(bucketName).remove([nombreArchivo]);
      } catch (_) {}
    }

    await client.from('reportes_pdf').delete().eq('id', id);
  }

  // Dar de alta un nuevo usuario desde el panel administrador
  static Future<void> crearUsuarioEmpleado({
    required String email,
    required String password,
    String nombre = '',
  }) async {
    await client.rpc('admin_crear_usuario', params: {
      'p_email': email.trim(),
      'p_password': password.trim(),
      'p_nombre': nombre.trim(),
    });
  }
}
