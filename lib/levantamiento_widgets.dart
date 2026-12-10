import 'package:flutter/material.dart';
import 'levantamiento_modales.dart';
import 'levantamiento_pdf_service.dart';
import 'supabase_service.dart';

class TarjetaEvidenciaMemoria extends StatelessWidget {
  final EvidenciaFotoItem item;
  final int numero;
  final VoidCallback onZoom;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  const TarjetaEvidenciaMemoria({
    super.key,
    required this.item,
    required this.numero,
    required this.onZoom,
    required this.onEditar,
    required this.onEliminar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: onZoom,
                    child: Image.memory(item.bytesComprimidos, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#$numero',
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Row(
                      children: [
                        _botonMini(Icons.zoom_in_rounded, const Color(0xFF0F172A), onZoom),
                        const SizedBox(width: 4),
                        _botonMini(Icons.edit_rounded, const Color(0xFF0284C7), onEditar),
                        const SizedBox(width: 4),
                        _botonMini(Icons.delete_outline_rounded, const Color(0xFFDC2626), onEliminar),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  item.descripcion.isEmpty ? 'Sin descripción' : item.descripcion,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B)),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _botonMini(IconData icono, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: CircleAvatar(
        radius: 13,
        backgroundColor: Colors.white.withValues(alpha: 0.92),
        child: Icon(icono, size: 15, color: color),
      ),
    );
  }
}
class TarjetaHistorialPdf extends StatelessWidget {
  final Map<String, dynamic> reporte;
  final VoidCallback onEliminado;

  const TarjetaHistorialPdf({
    super.key,
    required this.reporte,
    required this.onEliminado,
  });

  String _formatearFecha(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _confirmarYEliminar(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Reporte PDF', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: const Text('¿Seguro que deseas eliminar este PDF de tu historial?'),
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
      await SupabaseService.eliminarReporteHistorial(reporte);
      onEliminado();
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = (reporte['titulo_trabajo'] ?? '').toString();
    final cliente = (reporte['cliente_proveedor'] ?? '').toString();
    final tipo = (reporte['tipo_entidad'] ?? 'Cliente').toString();
    final fotos = (reporte['cantidad_fotos'] ?? 0) as int;
    final pdfUrl = (reporte['pdf_url'] ?? '').toString();
    final fecha = _formatearFecha((reporte['creado_at'] ?? '').toString());

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
        boxShadow: [
          BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => mostrarModalVisorPdfHistorial(context, reporte: reporte),
              child: Container(
                height: 92,
                width: double.infinity,
                color: const Color(0xFFFEE2E2),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.picture_as_pdf_rounded, size: 32, color: Color(0xFFDC2626)),
                          const SizedBox(height: 3),
                          Text(
                            '$fotos ${fotos == 1 ? 'foto' : 'fotos'} • Ver vista previa',
                            style: const TextStyle(color: Color(0xFF991B1B), fontSize: 10.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFF1D4ED8), borderRadius: BorderRadius.circular(5)),
                        child: Text(tipo.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: IconButton(
                        tooltip: 'Eliminar reporte',
                        icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFDC2626)),
                        onPressed: () => _confirmarYEliminar(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Color(0xFF0F172A)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cliente,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (fecha.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(fecha, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: ElevatedButton.icon(
                              onPressed: () => mostrarModalVisorPdfHistorial(context, reporte: reporte),
                              icon: const Icon(Icons.visibility_rounded, size: 15),
                              label: const Text('Ver PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: ElevatedButton.icon(
                              onPressed: () => compartirReportePorWhatsApp(
                                tituloTrabajo: titulo,
                                clienteProveedor: cliente,
                                tipoEntidad: tipo,
                                pdfUrl: pdfUrl,
                              ),
                              icon: const Icon(Icons.share_rounded, size: 15),
                              label: const Text('WhatsApp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
