import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:web/web.dart' as web;




class EvidenciaFotoItem {
  final String id;
  Uint8List bytesOriginales;
  Uint8List bytesComprimidos;
  String descripcion;

  EvidenciaFotoItem({
    required this.id,
    required this.bytesOriginales,
    required this.bytesComprimidos,
    required this.descripcion,
  });
}

class LevantamientoPdfService {
  // Comprime y redimensiona la imagen en memoria para que el PDF sea ligero y rápido
    // Comprime y redimensiona la imagen usando el motor gráfico nativo del navegador (instantáneo)
  static Future<Uint8List> optimizarImagenMemoria(Uint8List bytesOriginales) async {
    try {
      final completer = Completer<Uint8List>();
      final blob = web.Blob([bytesOriginales.toJS].toJS);
      final url = web.URL.createObjectURL(blob);
      final imgEl = web.document.createElement('img') as web.HTMLImageElement;

      imgEl.onLoad.listen((_) {
        web.URL.revokeObjectURL(url);
        int ancho = imgEl.naturalWidth;
        int alto = imgEl.naturalHeight;
        if (ancho > 1100) {
          alto = (alto * 1100 / ancho).round();
          ancho = 1100;
        }
        final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
          ..width = ancho
          ..height = alto;
        final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
        ctx.drawImage(imgEl, 0, 0, ancho, alto);

                final dataUrl = canvas.toDataURL('image/jpeg', 0.78.toJS);

        final base64Str = dataUrl.split(',').last;
        if (!completer.isCompleted) {
          completer.complete(base64Decode(base64Str));
        }
      });

      imgEl.onError.listen((_) {
        web.URL.revokeObjectURL(url);
        if (!completer.isCompleted) completer.complete(bytesOriginales);
      });

      imgEl.src = url;
    return await completer.future;

    } catch (_) {
      return bytesOriginales;
    }
  }


  // Genera el PDF completo con encabezado y cuadrícula de fotos (2 por fila) y devuelve sus bytes
  static Future<Uint8List> construirPdfBytes({
    required String tituloTrabajo,
    required String clienteProveedor,
    required String tipoEntidad,
    required List<EvidenciaFotoItem> evidencias,
    required String elaboradoPor,
  }) async {
    final pdf = pw.Document();
    final ahora = DateTime.now();
    final fechaEmision =
        '${ahora.day.toString().padLeft(2, '0')}/${ahora.month.toString().padLeft(2, '0')}/${ahora.year} ${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

    // Agrupar las evidencias en pares para acomodar 2 tarjetas por fila
    final pares = <List<Map<String, dynamic>>>[];
    for (int i = 0; i < evidencias.length; i += 2) {
      final grupo = <Map<String, dynamic>>[
        {'numero': i + 1, 'item': evidencias[i]},
      ];
      if (i + 1 < evidencias.length) {
        grupo.add({'numero': i + 2, 'item': evidencias[i + 1]});
      }
      pares.add(grupo);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (pw.Context context) {
          return pw.Column(
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F172A'),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 6,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'REPORTE DE LEVANTAMIENTO FOTOGRÁFICO',
                            style: pw.TextStyle(
                              color: PdfColor.fromHex('#38BDF8'),
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            tituloTrabajo.trim().toUpperCase(),
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 14,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            '${tipoEntidad.toUpperCase()}: ${clienteProveedor.trim()}',
                            style: pw.TextStyle(
                              color: PdfColor.fromHex('#E2E8F0'),
                              fontSize: 10.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Fecha: $fechaEmision',
                          style: const pw.TextStyle(color: PdfColors.white, fontSize: 8.5),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Total evidencias: ${evidencias.length}',
                          style: pw.TextStyle(
                            color: PdfColor.fromHex('#38BDF8'),
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Elaboró: $elaboradoPor',
                          style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 8),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 8),
            child: pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
            ),
          );
        },
        build: (pw.Context context) {
          return pares.map((fila) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: _tarjetaEvidenciaPdf(
                      numero: fila[0]['numero'] as int,
                      item: fila[0]['item'] as EvidenciaFotoItem,
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: fila.length > 1
                        ? _tarjetaEvidenciaPdf(
                            numero: fila[1]['numero'] as int,
                            item: fila[1]['item'] as EvidenciaFotoItem,
                          )
                        : pw.SizedBox(),
                  ),
                ],
              ),
            );
          }).toList();
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _tarjetaEvidenciaPdf({
    required int numero,
    required EvidenciaFotoItem item,
  }) {
    final imagenPdf = pw.MemoryImage(item.bytesComprimidos);
    final desc = item.descripcion.trim().isEmpty
        ? 'Sin descripción adicional.'
        : item.descripcion.trim();

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 1),
        borderRadius: pw.BorderRadius.circular(8),
        color: PdfColors.white,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#1E3A8A'),
              borderRadius: const pw.BorderRadius.only(
                topLeft: pw.Radius.circular(7),
                topRight: pw.Radius.circular(7),
              ),
            ),
            child: pw.Text(
              'EVIDENCIA #$numero',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Container(
            height: 185,
            width: double.infinity,
            padding: const pw.EdgeInsets.all(6),
            color: PdfColor.fromHex('#F8FAFC'),
            child: pw.Image(imagenPdf, fit: pw.BoxFit.contain),
          ),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(9),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
              ),
            ),
            child: pw.Text(
              desc,
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.black),
            ),
          ),
        ],
      ),
    );
  }

  // Descargar el PDF directamente en el navegador
  static void descargarPdfNavegador({
    required Uint8List pdfBytes,
    required String tituloTrabajo,
  }) {
    final limpio = tituloTrabajo
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final nombreDescarga = 'Levantamiento_${limpio.isEmpty ? 'Reporte' : limpio}.pdf';

    final blob = web.Blob(
      [pdfBytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = nombreDescarga;
    anchor.click();
    web.URL.revokeObjectURL(url);
  }
}
