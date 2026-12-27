dynamic readJson(Map<dynamic, dynamic> json, String pascal, String camel) {
  return json[pascal] ?? json[camel];
}

Map<String, dynamic> asStringKeyMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return <String, dynamic>{};
}
