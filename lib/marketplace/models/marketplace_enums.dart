import 'package:get/get.dart' show Trans;
/// Enums representing all domain statuses and classifications in the CargoSetu Marketplace.

enum ListingType {
  LOAD_POST,
  TRUCK_POST;

  static ListingType fromString(String? value) {
    return ListingType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ListingType.LOAD_POST,
    );
  }
}

enum ListingStatus {
  DRAFT,
  PUBLISHED,
  MATCHED,
  NEGOTIATING,
  BOOKED,
  IN_PROGRESS,
  COMPLETED,
  CANCELLED,
  EXPIRED,
  CLOSED;

  static ListingStatus fromString(String? value) {
    return ListingStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ListingStatus.DRAFT,
    );
  }

  String get displayName {
    switch (this) {
      case ListingStatus.DRAFT:
        return 'Draft'.tr;
      case ListingStatus.PUBLISHED:
        return 'Active'.tr;
      case ListingStatus.MATCHED:
        return 'Matched'.tr;
      case ListingStatus.NEGOTIATING:
        return 'Negotiating'.tr;
      case ListingStatus.BOOKED:
        return 'Booked'.tr;
      case ListingStatus.IN_PROGRESS:
        return 'In Progress'.tr;
      case ListingStatus.COMPLETED:
        return 'Completed'.tr;
      case ListingStatus.CANCELLED:
        return 'Cancelled'.tr;
      case ListingStatus.EXPIRED:
        return 'Expired'.tr;
      case ListingStatus.CLOSED:
        return 'Closed'.tr;
    }
  }
}

enum CargoType {
  ALL,
  CARTON,
  FRAGILE,
  FOOD,
  ELECTRONICS,
  TEXTILE,
  INDUSTRIAL,
  PERISHABLE,
  HAZARDOUS,
  FMCG,
  GENERAL;

  static CargoType fromString(String? value) {
    if (value == null) return CargoType.GENERAL;
    return CargoType.values.firstWhere(
      (e) => e.name == value.toUpperCase(),
      orElse: () => CargoType.GENERAL,
    );
  }

  String get displayName {
    switch (this) {
      case CargoType.ALL:
        return 'All Commodities'.tr;
      case CargoType.CARTON:
        return 'Carton Boxes'.tr;
      case CargoType.FRAGILE:
        return 'Fragile Goods'.tr;
      case CargoType.FOOD:
        return 'Food & Agro'.tr;
      case CargoType.ELECTRONICS:
        return 'Electronics'.tr;
      case CargoType.TEXTILE:
        return 'Textile & Apparel'.tr;
      case CargoType.INDUSTRIAL:
        return 'Industrial Goods'.tr;
      case CargoType.PERISHABLE:
        return 'Perishable Goods'.tr;
      case CargoType.HAZARDOUS:
        return 'Hazardous (HAZMAT)'.tr;
      case CargoType.FMCG:
        return 'FMCG Goods'.tr;
      case CargoType.GENERAL:
        return 'General Freight'.tr;
    }
  }
}

enum CapacityUnit {
  TONNE,
  KG,
  POUND,
  CBM,
  SQ_FT;

  static CapacityUnit fromString(String? value) {
    if (value == null) return CapacityUnit.TONNE;
    final upper = value.toUpperCase();
    if (upper == 'TONS' || upper == 'TON' || upper == 'TONNES')
      return CapacityUnit.TONNE;
    if (upper == 'KGS' || upper == 'KILOGRAM') return CapacityUnit.KG;
    if (upper == 'LBS' || upper == 'POUNDS') return CapacityUnit.POUND;
    return CapacityUnit.values.firstWhere(
      (e) => e.name == upper,
      orElse: () => CapacityUnit.TONNE,
    );
  }

  String get displayName {
    switch (this) {
      case CapacityUnit.TONNE:
        return 'Tons (MT)'.tr;
      case CapacityUnit.KG:
        return 'Kilograms (Kg)'.tr;
      case CapacityUnit.POUND:
        return 'Pounds (lb)'.tr;
      case CapacityUnit.CBM:
        return 'Cubic Meters (CBM)'.tr;
      case CapacityUnit.SQ_FT:
        return 'Square Feet (sq ft)'.tr;
    }
  }
}

enum PaymentTermType {
  ADVANCE_PERCENT,
  HALF_ADVANCE,
  FULL_ADVANCE,
  TO_PAY,
  PARTIAL_TO_PAY,
  CREDIT,
  CASH_TO_DRIVER,
  DIRECT_TO_OWNER;

  static PaymentTermType fromString(String? value) {
    if (value == null) return PaymentTermType.ADVANCE_PERCENT;
    final upper = value.toUpperCase();
    if (upper == 'ADVANCE_BALANCE') return PaymentTermType.ADVANCE_PERCENT;
    if (upper.startsWith('CREDIT')) return PaymentTermType.CREDIT;
    return PaymentTermType.values.firstWhere(
      (e) => e.name == upper,
      orElse: () => PaymentTermType.ADVANCE_PERCENT,
    );
  }

  String get displayName {
    switch (this) {
      case PaymentTermType.ADVANCE_PERCENT:
        return 'Advance + Balance'.tr;
      case PaymentTermType.HALF_ADVANCE:
        return '50% Advance'.tr;
      case PaymentTermType.FULL_ADVANCE:
        return '100% Advance'.tr;
      case PaymentTermType.TO_PAY:
        return 'To Pay on Delivery'.tr;
      case PaymentTermType.PARTIAL_TO_PAY:
        return 'Partial To Pay'.tr;
      case PaymentTermType.CREDIT:
        return 'Credit Terms'.tr;
      case PaymentTermType.CASH_TO_DRIVER:
        return 'Cash To Driver'.tr;
      case PaymentTermType.DIRECT_TO_OWNER:
        return 'Direct To Transporter Owner'.tr;
    }
  }
}

enum OfferStatus {
  PENDING,
  ACCEPTED,
  REJECTED,
  COUNTERED,
  EXPIRED,
  WITHDRAWN;

  static OfferStatus fromString(String? value) {
    return OfferStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => OfferStatus.PENDING,
    );
  }

  String get displayName {
    switch (this) {
      case OfferStatus.PENDING:
        return 'Pending'.tr;
      case OfferStatus.ACCEPTED:
        return 'Accepted'.tr;
      case OfferStatus.REJECTED:
        return 'Rejected'.tr;
      case OfferStatus.COUNTERED:
        return 'Countered'.tr;
      case OfferStatus.EXPIRED:
        return 'Expired'.tr;
      case OfferStatus.WITHDRAWN:
        return 'Withdrawn'.tr;
    }
  }
}

enum BookingStatus {
  REQUESTED,
  PENDING_APPROVAL,
  COUNTERED,
  ACCEPTED,
  REJECTED,
  PENDING_PAYMENT,
  CONFIRMED,
  IN_PROGRESS,
  COMPLETED,
  CANCELLED,
  DISPUTED;

  static BookingStatus fromString(String? value) {
    if (value == null) return BookingStatus.PENDING_APPROVAL;
    return BookingStatus.values.firstWhere(
      (e) => e.name == value.toUpperCase(),
      orElse: () => BookingStatus.PENDING_APPROVAL,
    );
  }

  String get displayName {
    switch (this) {
      case BookingStatus.REQUESTED:
      case BookingStatus.PENDING_APPROVAL:
        return 'Pending Approval'.tr;
      case BookingStatus.COUNTERED:
        return 'Counter Offered'.tr;
      case BookingStatus.ACCEPTED:
      case BookingStatus.CONFIRMED:
        return 'Confirmed'.tr;
      case BookingStatus.REJECTED:
        return 'Rejected'.tr;
      case BookingStatus.PENDING_PAYMENT:
        return 'Pending Payment'.tr;
      case BookingStatus.IN_PROGRESS:
        return 'In Transit'.tr;
      case BookingStatus.COMPLETED:
        return 'Completed'.tr;
      case BookingStatus.CANCELLED:
        return 'Cancelled'.tr;
      case BookingStatus.DISPUTED:
        return 'Disputed'.tr;
    }
  }
}

enum MarketplaceTripStatus {
  BOOKED,
  DRIVER_ASSIGNED,
  VEHICLE_ASSIGNED,
  DRIVER_ACCEPTED,
  REACHED_LOADING,
  LOADING_STARTED,
  LOADING_COMPLETED,
  IN_TRANSIT,
  REACHED_DESTINATION,
  UNLOADING_STARTED,
  DELIVERED,
  POD_UPLOADED,
  PAYMENT_COMPLETED,
  COMPLETED,
  DELAYED,
  BREAKDOWN,
  ACCIDENT,
  CANCELLED,
  DISPUTED;

  static MarketplaceTripStatus fromString(String? value) {
    return MarketplaceTripStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MarketplaceTripStatus.BOOKED,
    );
  }

  String get displayName {
    return name
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1);
        })
        .join(' ')
        .tr;
  }
}

enum DisputeStatus {
  OPEN,
  UNDER_REVIEW,
  RESOLVED,
  CLOSED,
  ESCALATED;

  static DisputeStatus fromString(String? value) {
    return DisputeStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DisputeStatus.OPEN,
    );
  }
}

enum DisputeCategory {
  SHORTAGE,
  DAMAGE,
  DELAY,
  PAYMENT,
  CANCELLATION,
  FRAUD,
  ROUTE_DEVIATION,
  DETENTION,
  BEHAVIOR,
  OTHER;

  static DisputeCategory fromString(String? value) {
    return DisputeCategory.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DisputeCategory.OTHER,
    );
  }
}

enum WalletTransactionType {
  CREDIT,
  DEBIT,
  HOLD,
  RELEASE,
  REFUND;

  static WalletTransactionType fromString(String? value) {
    return WalletTransactionType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => WalletTransactionType.CREDIT,
    );
  }
}

enum PaymentStatus {
  INITIATED,
  PENDING,
  SUCCESS,
  FAILED,
  SETTLED,
  REFUNDED,
  PARTIALLY_REFUNDED;

  static PaymentStatus fromString(String? value) {
    return PaymentStatus.values.firstWhere(
      (e) => e.name == value?.toUpperCase(),
      orElse: () => PaymentStatus.PENDING,
    );
  }
}

enum TruckAvailabilityStatus {
  EMPTY_STANDING,
  EMPTY_MOVING,
  PARTIALLY_LOADED,
  FULL,
  BOOKED,
  UNAVAILABLE;

  static TruckAvailabilityStatus fromString(String? value) {
    if (value == null) return TruckAvailabilityStatus.EMPTY_STANDING;
    return TruckAvailabilityStatus.values.firstWhere(
      (e) => e.name == value.toUpperCase(),
      orElse: () => TruckAvailabilityStatus.EMPTY_STANDING,
    );
  }
}
