import 'package:flutter/material.dart';

enum Urgenta { scazut, mediu, ridicat }

enum StareProblema { publicata, rezolvata }

String numeUrgenta(Urgenta u) =>
    {Urgenta.scazut: 'Scăzută', Urgenta.mediu: 'Medie', Urgenta.ridicat: 'Ridicată'}[u]!;

class Categorie {
  final String nume;
  final IconData icon;
  final List<String> cuvinte; // rădăcini pentru clasificarea automată
  const Categorie(this.nume, this.icon, this.cuvinte);
}

class Solutie {
  final String autor;
  final String text;
  double suma; // suma evaluărilor 1-5
  int nrEvaluari;
  int? evaluareaMea; // null = încă neevaluată
  Solutie(this.autor, this.text, {this.suma = 0, this.nrEvaluari = 0});
  double get medie => nrEvaluari == 0 ? 0 : suma / nrEvaluari;
}

class Problema {
  final String id;
  final String titlu;
  final String descriere;
  final Categorie categorie;
  final Urgenta urgenta;
  StareProblema stare;
  final List<Solutie> solutii;
  final bool risc; // avertisment „specialist"
  bool salvata;
  Problema({
    required this.id,
    required this.titlu,
    required this.descriere,
    required this.categorie,
    required this.urgenta,
    this.stare = StareProblema.publicata,
    List<Solutie>? solutii,
    this.risc = false,
    this.salvata = false,
  }) : solutii = solutii ?? [];
}
