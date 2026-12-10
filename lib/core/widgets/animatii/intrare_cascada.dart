import 'package:flutter/material.dart';

import 'package:asistenta_casnica/core/widgets/animatii/miscare.dart';

/// Intrare în cascadă pentru elementele unei liste: fiecare apare puțin
/// după cel dinainte, ridicându-se și devenind vizibil. Se joacă o singură
/// dată, la prima apariție. Fără timere: întârzierea e un [Interval].
class IntrareCascada extends StatefulWidget {
  final int index;
  final Widget child;
  const IntrareCascada({super.key, required this.index, required this.child});

  @override
  State<IntrareCascada> createState() => _IntrareCascadaState();
}

class _IntrareCascadaState extends State<IntrareCascada>
    with SingleTickerProviderStateMixin {
  static const _pas = 70, _durata = 420, _maxIndex = 7;

  late final int _i = widget.index.clamp(0, _maxIndex);
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _durata + _i * _pas),
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Interval(
      _i * _pas / (_durata + _i * _pas),
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool _pornit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pornit) return;
    _pornit = true;
    if (MiscareAmbientala.permisa(context)) {
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    child: widget.child,
    builder: (_, child) => Opacity(
      opacity: _a.value,
      child: Transform.translate(
        offset: Offset(0, 24 * (1 - _a.value)),
        child: child,
      ),
    ),
  );
}
