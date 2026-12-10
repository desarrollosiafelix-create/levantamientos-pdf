import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:web/web.dart' as web;

/// Abre directamente la cámara trasera en dispositivos móviles o el selector de imagen en PC
Future<({Uint8List bytes, String nombre})?> tomarFotoConCamaraWeb() async {
  final completer = Completer<({Uint8List bytes, String nombre})?>();
  final input = web.document.createElement('input') as web.HTMLInputElement;
  input.type = 'file';
  input.accept = 'image/*';
  input.setAttribute('capture', 'environment');

  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.length == 0) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.item(0)!;
    final reader = web.FileReader();
    reader.readAsArrayBuffer(file);
    reader.onLoadEnd.listen((_) {
      final buffer = (reader.result as JSArrayBuffer).toDart;
      if (!completer.isCompleted) {
        completer.complete((bytes: buffer.asUint8List(), nombre: file.name));
      }
    });
  });

  input.click();
  return completer.future;
}

class _AnotacionDibujo {
  final bool esCirculo;
  final Color color;
  final List<Offset> puntos;

  _AnotacionDibujo({
    required this.esCirculo,
    required this.color,
    required this.puntos,
  });
}
class EditorFotoController {
  final GlobalKey _repaintKey = GlobalKey();
  bool tieneAnotaciones = false;

  /// Fusiona la fotografía con los círculos o trazos dibujados en una sola imagen PNG
  Future<Uint8List?> exportarImagenAnotada() async {
    try {
      final boundary =
          _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}

class EditorFotoConAnotaciones extends StatefulWidget {
  final Uint8List imageBytes;
  final EditorFotoController controller;

  const EditorFotoConAnotaciones({
    super.key,
    required this.imageBytes,
    required this.controller,
  });

  @override
  State<EditorFotoConAnotaciones> createState() => _EditorFotoConAnotacionesState();
}

class _EditorFotoConAnotacionesState extends State<EditorFotoConAnotaciones> {
  final List<_AnotacionDibujo> _trazos = [];
  _AnotacionDibujo? _trazoActual;
  bool _modoCirculo = true;
  Color _colorActivo = const Color(0xFFEF4444); // Rojo intenso por defecto

  void _iniciarTrazo(Offset posicionLocal) {
    setState(() {
      _trazoActual = _AnotacionDibujo(
        esCirculo: _modoCirculo,
        color: _colorActivo,
        puntos: [posicionLocal],
      );
      _trazos.add(_trazoActual!);
      widget.controller.tieneAnotaciones = true;
    });
  }

  void _actualizarTrazo(Offset posicionLocal) {
    if (_trazoActual == null) return;
    setState(() {
      if (_trazoActual!.esCirculo) {
        if (_trazoActual!.puntos.length == 1) {
          _trazoActual!.puntos.add(posicionLocal);
        } else {
          _trazoActual!.puntos[1] = posicionLocal;
        }
      } else {
        _trazoActual!.puntos.add(posicionLocal);
      }
    });
  }

  void _deshacerUltimo() {
    if (_trazos.isEmpty) return;
    setState(() {
      _trazos.removeLast();
      widget.controller.tieneAnotaciones = _trazos.isNotEmpty;
    });
  }
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Barra de herramientas de señalamiento
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              // Botón Círculo / Óvalo
              InkWell(
                onTap: () => setState(() => _modoCirculo = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _modoCirculo ? const Color(0xFF0284C7) : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.radio_button_unchecked, color: Colors.white, size: 15),
                      SizedBox(width: 4),
                      Text('Círculo', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Botón Trazo libre (Dedo)
              InkWell(
                onTap: () => setState(() => _modoCirculo = false),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: !_modoCirculo ? const Color(0xFF0284C7) : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.gesture_rounded, color: Colors.white, size: 15),
                      SizedBox(width: 4),
                      Text('Libre', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // Selectores de color
              _botonColor(const Color(0xFFEF4444)), // Rojo
              const SizedBox(width: 6),
              _botonColor(const Color(0xFFFACC15)), // Amarillo
              const SizedBox(width: 6),
              _botonColor(const Color(0xFF22C55E)), // Verde
              const SizedBox(width: 8),
              // Botón Deshacer
              InkWell(
                onTap: _trazos.isEmpty ? null : _deshacerUltimo,
                child: Icon(
                  Icons.undo_rounded,
                  size: 19,
                  color: _trazos.isEmpty ? Colors.white30 : Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // Lienzo interactivo para dibujar con el dedo sobre la fotografía
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: RepaintBoundary(
            key: widget.controller._repaintKey,
            child: GestureDetector(
              onPanStart: (d) => _iniciarTrazo(d.localPosition),
              onPanUpdate: (d) => _actualizarTrazo(d.localPosition),
              onPanEnd: (_) => _trazoActual = null,
              child: Container(
                height: 220,
                width: double.infinity,
                color: const Color(0xFF0F172A),
                child: CustomPaint(
                  foregroundPainter: _PintorAnotaciones(_trazos),
                  child: Image.memory(
                    widget.imageBytes,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Desliza el dedo sobre la imagen para encerrar o señalar un área',
          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

    Widget _botonColor(Color color) {
    final seleccionado = _colorActivo == color;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _colorActivo = color),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: seleccionado ? Colors.white : Colors.white24,
                width: seleccionado ? 2.5 : 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

}

class _PintorAnotaciones extends CustomPainter {
  final List<_AnotacionDibujo> trazos;
  _PintorAnotaciones(this.trazos);

  @override
  void paint(Canvas canvas, Size size) {
    for (final trazo in trazos) {
      if (trazo.puntos.isEmpty) continue;
      final paint = Paint()
        ..color = trazo.color
        ..strokeWidth = 3.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      if (trazo.esCirculo && trazo.puntos.length >= 2) {
        final rect = Rect.fromPoints(trazo.puntos.first, trazo.puntos.last);
        canvas.drawOval(rect, paint);
      } else {
        final path = Path()..moveTo(trazo.puntos.first.dx, trazo.puntos.first.dy);
        for (int i = 1; i < trazo.puntos.length; i++) {
          path.lineTo(trazo.puntos[i].dx, trazo.puntos[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorAnotaciones oldDelegate) => true;
}
