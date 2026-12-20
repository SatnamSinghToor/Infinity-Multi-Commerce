// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for address.

class Address {
  final String id;

  final String label;

  final String fullAddress;

  final double? lat;
  final double? lng;

  final bool isDefault;

  final String fullName;
  final String phone;

  const Address({
    required this.id,
    required this.fullAddress,
    this.label = 'Home',
    this.lat,
    this.lng,
    this.isDefault = false,
    this.fullName = '',
    this.phone = '',
  });

  bool get hasPin => lat != null && lng != null;

  Address copyWith({
    String? label,
    String? fullAddress,
    double? lat,
    double? lng,
    bool? isDefault,
    String? fullName,
    String? phone,
  }) {
    return Address(
      id: id,
      label: label ?? this.label,
      fullAddress: fullAddress ?? this.fullAddress,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      isDefault: isDefault ?? this.isDefault,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
    );
  }

  Map<String, dynamic> toRow(String userId) {
    return {
      'user_id': userId,
      'label': label,
      'full_address': fullAddress,
      'is_default': isDefault,

      'lat': lat,
      'lng': lng,
      'latitude': lat,
      'longitude': lng,
    };
  }

  factory Address.fromRow(
    Map<String, dynamic> row, {
    String fullName = '',
    String phone = '',
  }) {
    double? number(dynamic v) => v == null ? null : (v as num).toDouble();
    return Address(
      id: row['id'] as String? ?? '',
      label: (row['label'] as String?)?.trim().isNotEmpty == true
          ? row['label'] as String
          : 'Home',
      fullAddress: row['full_address'] as String? ?? '',
      lat: number(row['lat'] ?? row['latitude']),
      lng: number(row['lng'] ?? row['longitude']),
      isDefault: row['is_default'] as bool? ?? false,
      fullName: fullName,
      phone: phone,
    );
  }
}
