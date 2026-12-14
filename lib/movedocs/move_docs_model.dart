/// Phase G4c move documents as the server sends them: goods declaration, vehicle condition report,
/// customer survey link.
library;

double _z(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
int? _i(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.trim().isEmpty ? null : t;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _maps(dynamic v) =>
    (v as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

const statusCancelled = 'CANCELLED';

/// One line of a goods declaration. [declaredValue] is the value of one piece.
class DeclarationItem {
  String? roomName;
  String itemName;
  int quantity;
  double declaredValue;
  String? condition;
  String? conditionLabel;
  String? remarks;

  DeclarationItem({this.roomName, required this.itemName, this.quantity = 1, this.declaredValue = 0, this.condition, this.conditionLabel, this.remarks});

  double get amount => declaredValue * quantity;

  factory DeclarationItem.fromJson(Map<String, dynamic> j) => DeclarationItem(
        roomName: _s(j['roomName']),
        itemName: j['itemName']?.toString() ?? '',
        quantity: _i(j['quantity']) ?? 1,
        declaredValue: _z(j['declaredValue']),
        condition: _s(j['condition']),
        conditionLabel: _s(j['conditionLabel']),
        remarks: _s(j['remarks']),
      );

  Map<String, dynamic> toJson() => {
        'roomName': roomName,
        'itemName': itemName,
        'quantity': quantity,
        'declaredValue': declaredValue,
        'condition': condition,
        'remarks': remarks,
      };
}

class GoodsDeclaration {
  final String? uuid;
  final String? declarationNo;
  final int? shiftingId;
  final DateTime? declarationDate;
  String? customerName;
  String? customerPhone;
  final String? fromCity;
  final String? toCity;
  String riskType;
  final String? riskTypeLabel;
  String? signedPlace;
  final DateTime? signedAt;
  final bool signed;
  String? remarks;
  final String? status;
  final String? cancelNote;
  final List<DeclarationItem> items;

  GoodsDeclaration({
    this.uuid,
    this.declarationNo,
    this.shiftingId,
    this.declarationDate,
    this.customerName,
    this.customerPhone,
    this.fromCity,
    this.toCity,
    this.riskType = 'OWNER',
    this.riskTypeLabel,
    this.signedPlace,
    this.signedAt,
    this.signed = false,
    this.remarks,
    this.status,
    this.cancelNote,
    List<DeclarationItem>? items,
  }) : items = items ?? [];

  bool get isCancelled => status == statusCancelled;
  String get displayNo => declarationNo ?? '-';
  double get totalValue => items.fold(0, (a, i) => a + i.amount);
  int get totalPieces => items.fold(0, (a, i) => a + i.quantity);

  factory GoodsDeclaration.fromJson(Map<String, dynamic> j) => GoodsDeclaration(
        uuid: _s(j['uuid']),
        declarationNo: _s(j['declarationNo']),
        shiftingId: _i(j['shiftingId']),
        declarationDate: _date(j['declarationDate']),
        customerName: _s(j['customerName']),
        customerPhone: _s(j['customerPhone']),
        fromCity: _s(j['fromCity']),
        toCity: _s(j['toCity']),
        riskType: _s(j['riskType']) ?? 'OWNER',
        riskTypeLabel: _s(j['riskTypeLabel']),
        signedPlace: _s(j['signedPlace']),
        signedAt: _date(j['signedAt']),
        signed: j['signed'] == true,
        remarks: _s(j['remarks']),
        status: _s(j['status']),
        cancelNote: _s(j['cancelNote']),
        items: _maps(j['items']).map(DeclarationItem.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'customerName': customerName,
        'customerPhone': customerPhone,
        'riskType': riskType,
        'signedPlace': signedPlace,
        'remarks': remarks,
        'items': items.map((i) => i.toJson()).toList(),
      };
}

class VehicleCheck {
  final String item;
  String? itemLabel;
  String result;
  String? resultLabel;
  String? note;
  VehicleCheck({required this.item, this.itemLabel, required this.result, this.resultLabel, this.note});

  factory VehicleCheck.fromJson(Map<String, dynamic> j) => VehicleCheck(
        item: j['item']?.toString() ?? '',
        itemLabel: _s(j['itemLabel']),
        result: j['result']?.toString() ?? '',
        resultLabel: _s(j['resultLabel']),
        note: _s(j['note']),
      );

  Map<String, dynamic> toJson() => {'item': item, 'result': result, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()};
}

/// A damage mark; [x] and [y] run from 0 to 1 across the vehicle drawing.
class VehicleMark {
  double x;
  double y;
  String damageType;
  String? damageTypeLabel;
  String? note;
  VehicleMark({required this.x, required this.y, required this.damageType, this.damageTypeLabel, this.note});

  factory VehicleMark.fromJson(Map<String, dynamic> j) => VehicleMark(
        x: _z(j['x']),
        y: _z(j['y']),
        damageType: j['damageType']?.toString() ?? '',
        damageTypeLabel: _s(j['damageTypeLabel']),
        note: _s(j['note']),
      );

  Map<String, dynamic> toJson() => {
        'x': double.parse(x.toStringAsFixed(4)),
        'y': double.parse(y.toStringAsFixed(4)),
        'damageType': damageType,
        'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
      };
}

class VehicleReport {
  final String? uuid;
  final String? reportNo;
  int? shiftingId;
  String? lrUuid;
  final String? lrNo;
  final DateTime? inspectedAt;
  String? stage;
  final String? stageLabel;
  String? vehicleType;
  final String? vehicleTypeLabel;
  final String diagram;
  String? makeModel;
  String? registrationNo;
  String? colour;
  String? chassisNo;
  int? odometerKm;
  String? fuelLevel;
  final String? fuelLevelLabel;
  int? keysCount;
  String? place;
  String? remarks;
  String? customerName;
  String? customerPhone;
  final bool customerSigned;
  String? staffName;
  final bool staffSigned;
  final String? status;
  final List<VehicleCheck> checks;
  final List<VehicleMark> marks;
  final int photoCount;
  final List<String?> photoCaptions;

  VehicleReport({
    this.uuid,
    this.reportNo,
    this.shiftingId,
    this.lrUuid,
    this.lrNo,
    this.inspectedAt,
    this.stage,
    this.stageLabel,
    this.vehicleType,
    this.vehicleTypeLabel,
    this.diagram = 'CAR',
    this.makeModel,
    this.registrationNo,
    this.colour,
    this.chassisNo,
    this.odometerKm,
    this.fuelLevel,
    this.fuelLevelLabel,
    this.keysCount,
    this.place,
    this.remarks,
    this.customerName,
    this.customerPhone,
    this.customerSigned = false,
    this.staffName,
    this.staffSigned = false,
    this.status,
    List<VehicleCheck>? checks,
    List<VehicleMark>? marks,
    this.photoCount = 0,
    this.photoCaptions = const [],
  })  : checks = checks ?? [],
        marks = marks ?? [];

  bool get isCancelled => status == statusCancelled;
  String get displayNo => reportNo ?? '-';

  factory VehicleReport.fromJson(Map<String, dynamic> j) => VehicleReport(
        uuid: _s(j['uuid']),
        reportNo: _s(j['reportNo']),
        shiftingId: _i(j['shiftingId']),
        lrUuid: _s(j['lrUuid']),
        lrNo: _s(j['lrNo']),
        inspectedAt: _date(j['inspectedAt']),
        stage: _s(j['stage']),
        stageLabel: _s(j['stageLabel']),
        vehicleType: _s(j['vehicleType']),
        vehicleTypeLabel: _s(j['vehicleTypeLabel']),
        diagram: _s(j['diagram']) ?? 'CAR',
        makeModel: _s(j['makeModel']),
        registrationNo: _s(j['registrationNo']),
        colour: _s(j['colour']),
        chassisNo: _s(j['chassisNo']),
        odometerKm: _i(j['odometerKm']),
        fuelLevel: _s(j['fuelLevel']),
        fuelLevelLabel: _s(j['fuelLevelLabel']),
        keysCount: _i(j['keysCount']),
        place: _s(j['place']),
        remarks: _s(j['remarks']),
        customerName: _s(j['customerName']),
        customerPhone: _s(j['customerPhone']),
        customerSigned: j['customerSigned'] == true,
        staffName: _s(j['staffName']),
        staffSigned: j['staffSigned'] == true,
        status: _s(j['status']),
        checks: _maps(j['checks']).map(VehicleCheck.fromJson).toList(),
        marks: _maps(j['marks']).map(VehicleMark.fromJson).toList(),
        photoCount: _i(j['photoCount']) ?? 0,
        photoCaptions: (j['photoCaptions'] as List? ?? const []).map((e) => e?.toString()).toList(),
      );

  Map<String, dynamic> toJson({List<String?> captions = const []}) => {
        'shiftingId': shiftingId,
        'lrUuid': lrUuid,
        'stage': stage,
        'vehicleType': vehicleType,
        'makeModel': makeModel,
        'registrationNo': registrationNo,
        'colour': colour,
        'chassisNo': chassisNo,
        'odometerKm': odometerKm,
        'fuelLevel': fuelLevel,
        'keysCount': keysCount,
        'place': place,
        'remarks': remarks,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'staffName': staffName,
        'checks': checks.map((c) => c.toJson()).toList(),
        'marks': marks.map((m) => m.toJson()).toList(),
        'photoCaptions': captions,
      };
}

/// ACTIVE, SUBMITTED, EXPIRED or REVOKED.
class SurveyLink {
  final String token;
  final String url;
  final String state;
  final DateTime? expiresAt;
  final DateTime? submittedAt;
  final int? itemCount;
  final String? customerNote;
  final DateTime? createdAt;

  SurveyLink({required this.token, required this.url, required this.state, this.expiresAt, this.submittedAt, this.itemCount, this.customerNote, this.createdAt});

  bool get isOpen => state == 'ACTIVE';

  factory SurveyLink.fromJson(Map<String, dynamic> j) => SurveyLink(
        token: j['token']?.toString() ?? '',
        url: j['url']?.toString() ?? '',
        state: j['state']?.toString() ?? 'ACTIVE',
        expiresAt: _date(j['expiresAt']),
        submittedAt: _date(j['submittedAt']),
        itemCount: _i(j['itemCount']),
        customerNote: _s(j['customerNote']),
        createdAt: _date(j['createdAt']),
      );
}
