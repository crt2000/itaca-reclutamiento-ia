/// Respuesta paginada: { items, total, page, size, pages }.
class Pagina<T> {
  const Pagina({
    required this.items,
    required this.total,
    required this.pagina,
    required this.tamano,
    required this.paginas,
  });

  final List<T> items;
  final int total;
  final int pagina;
  final int tamano;
  final int paginas;

  bool get hayMas => pagina < paginas;
}
