class ResumenConductor {
  final int ticketsEmitidos;
  final int ticketsRestantes;
  final double montoAcumulado;
  final double montoDisponible;
  final int limiteTickets;
  final double limiteMonto;
  final bool puedeVender;

  const ResumenConductor({
    required this.ticketsEmitidos,
    required this.ticketsRestantes,
    required this.montoAcumulado,
    required this.montoDisponible,
    required this.limiteTickets,
    required this.limiteMonto,
    required this.puedeVender,
  });

  factory ResumenConductor.fromJson(Map<String, dynamic> json) {
    return ResumenConductor(
      ticketsEmitidos: (json['tickets_emitidos'] as num?)?.toInt() ?? 0,
      ticketsRestantes: (json['tickets_restantes'] as num?)?.toInt() ?? 0,
      montoAcumulado: (json['monto_acumulado'] as num?)?.toDouble() ?? 0.0,
      montoDisponible: (json['monto_disponible'] as num?)?.toDouble() ?? 0.0,
      limiteTickets: (json['limite_tickets'] as num?)?.toInt() ?? 0,
      limiteMonto: (json['limite_monto'] as num?)?.toDouble() ?? 0.0,
      puedeVender: json['puede_vender'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'tickets_emitidos': ticketsEmitidos,
    'tickets_restantes': ticketsRestantes,
    'monto_acumulado': montoAcumulado,
    'monto_disponible': montoDisponible,
    'limite_tickets': limiteTickets,
    'limite_monto': limiteMonto,
    'puede_vender': puedeVender,
  };
}
