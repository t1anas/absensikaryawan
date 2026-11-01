class GalatLayanan implements Exception {
  const GalatLayanan(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}