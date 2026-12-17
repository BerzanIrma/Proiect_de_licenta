import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Contrastul WCAG dintre două culori opace (1–21).
double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Culoarea [c] (poate fi transparentă) peste fundalul opac [fundal].
Color peste(Color c, Color fundal) => Color.alphaBlend(c, fundal);

/// Fundalul opac cel mai apropiat de sub [r]: culorile posibile (un
/// gradient dă mai multe). Fundalurile transparente sunt sărite.
List<Color> _fundaluri(RenderObject r, Color implicit) {
  List<Color>? dinDecor(Decoration? d) {
    if (d is BoxDecoration) {
      if (d.gradient case final g?) {
        if (g.colors.every((c) => c.a > 0.75)) return g.colors;
      }
      if (d.color case final c? when c.a > 0.75) return [c];
    }
    if (d is ShapeDecoration) {
      if (d.gradient case final g?) {
        if (g.colors.every((c) => c.a > 0.75)) return g.colors;
      }
      if (d.color case final c? when c.a > 0.75) return [c];
    }
    return null;
  }

  for (RenderObject? p = r.parent; p != null; p = p.parent) {
    final gasit = switch (p) {
      RenderDecoratedBox(:final decoration) => dinDecor(decoration),
      RenderPhysicalModel(:final color) when color.a > 0.75 => [color],
      RenderPhysicalShape(:final color) when color.a > 0.75 => [color],
      _ => null,
    };
    if (gasit != null) return gasit;
  }
  return [implicit];
}

/// Textele și iconițele vizibile pe ecran cu contrast sub [minim] față de
/// fundalul lor (de ex. alb pe alb). Fiecare rând: text, contrast, culori.
List<String> textePrinVizibile(
  WidgetTester tester, {
  required Color fundalImplicit,
  double minim = 3,
}) {
  final probleme = <String>[];
  final ecran =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;

  /// Fundaluri pe care le desenează widgetul însuși (nu un DecoratedBox):
  /// câmpurile de text pline și pastilele de alegere.
  List<Color>? fundalDinWidget(Element e, Color culoare) {
    // Fila aleasă: textul ei stă pe indicatorul desenat de TabBar.
    if (e.findAncestorWidgetOfExactType<TabBar>() case final tb?
        when tb.indicator is BoxDecoration && culoare == tb.labelColor) {
      if ((tb.indicator! as BoxDecoration).color case final c?) return [c];
    }
    if (e.findAncestorWidgetOfExactType<ChoiceChip>() case final chip?) {
      final c = chip.selected ? chip.selectedColor : chip.backgroundColor;
      if (c != null) return [c];
    }
    if (e.findAncestorWidgetOfExactType<InputDecorator>() case final d?) {
      final tema = Theme.of(e).inputDecorationTheme;
      if (d.decoration.filled ?? tema.filled) {
        final c = d.decoration.fillColor ?? tema.fillColor;
        if (c != null && c.a > 0.75) return [c];
      }
    }
    return null;
  }

  void verifica(Element e, RenderBox r, Color? culoare, String text) {
    if (culoare == null || culoare.a < 0.35 || text.trim().isEmpty) return;
    if (!r.attached || !r.hasSize || r.size.isEmpty) return;
    final zona = r.localToGlobal(Offset.zero) & r.size;
    if (!zona.overlaps(ecran)) return;
    for (final f
        in fundalDinWidget(e, culoare) ?? _fundaluri(r, fundalImplicit)) {
      final c = contrast(peste(culoare, f), f);
      if (c < minim) {
        probleme.add(
          '„$text”: ${c.toStringAsFixed(2)} '
          '(${culoare.toARGB32().toRadixString(16)} pe '
          '${f.toARGB32().toRadixString(16)})',
        );
        return;
      }
    }
  }

  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    if (r is! RenderParagraph) continue;
    // Iconițe (un singur caracter din fonturile de iconițe) sau text.
    verifica(e, r, r.text.style?.color, r.text.toPlainText());
  }
  for (final e in find.byType(EditableText).evaluate()) {
    final st = (e as StatefulElement).state as EditableTextState;
    verifica(
      e,
      st.renderEditable,
      (e.widget as EditableText).style.color,
      st.textEditingValue.text,
    );
  }
  return probleme;
}
