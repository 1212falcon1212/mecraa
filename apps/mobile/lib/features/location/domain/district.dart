/// A district (ilçe) and the province (il) it belongs to.
class District {
  const District({
    required this.id,
    required this.name,
    required this.provinceCode,
    required this.provinceName,
  });

  factory District.fromJson(Map<String, dynamic> json) {
    return District(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      provinceCode: (json['provinceCode'] as num).toInt(),
      provinceName: json['provinceName'] as String,
    );
  }

  final int id;
  final String name;
  final int provinceCode;
  final String provinceName;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'provinceCode': provinceCode,
    'provinceName': provinceName,
  };
}

class Province {
  const Province({required this.code, required this.name});

  factory Province.fromJson(Map<String, dynamic> json) {
    return Province(
      code: (json['code'] as num).toInt(),
      name: json['name'] as String,
    );
  }

  /// Licence plate code, 1 to 81.
  final int code;
  final String name;
}
