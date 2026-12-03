import 'package:drift/drift.dart';

/// Espejo local de un ticket. Los nombres de columna siguen el mismo
/// vocabulario que la API (español, snake_case) para evitar mapeos
/// manuales entre el backend y la app.
class TicketsTable extends Table {
  @override
  String get tableName => 'tickets';

  TextColumn get uuidLocal => text().named('uuid_local')();
  IntColumn get tripId => integer().named('trip_id')();
  IntColumn get numeroAsiento => integer().named('numero_asiento')();
  TextColumn get origenTramo => text().named('origen_tramo')();
  TextColumn get destinoTramo => text().named('destino_tramo')();
  TextColumn get ubigeoOrigen => text().named('ubigeo_origen')();
  TextColumn get ubigeoDestino => text().named('ubigeo_destino')();
  TextColumn get dniPasajero => text().named('dni_pasajero').nullable()();
  TextColumn get nombrePasajero => text().named('nombre_pasajero').nullable()();
  TextColumn get metodoPago => text().named('metodo_pago')();
  TextColumn get tipoDocumento => text().named('tipo_documento')();
  DateTimeColumn get emitidoEn => dateTime().named('emitido_en')();
  BoolColumn get emitidoEnContingencia =>
      boolean().named('emitido_en_contingencia').withDefault(const Constant(false))();

  // --- Campos de control de sincronización, NO existen en la API,
  // --- son puramente de manejo local. ---
  BoolColumn get sincronizado => boolean().withDefault(const Constant(false))();
  TextColumn get errorSync => text().nullable()();
  IntColumn get remoteId => integer().nullable()(); // id que devuelve el backend al sincronizar

  @override
  Set<Column> get primaryKey => {uuidLocal};
}