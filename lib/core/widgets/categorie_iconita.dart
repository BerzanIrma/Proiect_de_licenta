import 'package:flutter/material.dart';

const _iconite = <String, IconData>{
  'electrocasnice': Icons.local_laundry_service_outlined,
  'instalatii_sanitare': Icons.water_drop_outlined,
  'electricitate': Icons.bolt_outlined,
  'incalzire_climatizare': Icons.thermostat_outlined,
  'reparatii_intretinere': Icons.handyman_outlined,
  'curatenie_igiena': Icons.cleaning_services_outlined,
};

/// Iconița unei categorii (după id); una generică pentru id-uri necunoscute.
IconData iconitaCategorie(String idCategorie) =>
    _iconite[idCategorie] ?? Icons.home_repair_service_outlined;
