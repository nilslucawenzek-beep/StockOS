class CatalogStore {
  const CatalogStore({required this.id, required this.name});

  final String id;
  final String name;

  factory CatalogStore.fromMap(Map<String, dynamic> map) {
    return CatalogStore(
      id: map['id'] as String,
      name: map['name'] as String? ?? 'Store',
    );
  }
}
