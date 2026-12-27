/// Implementasi struktur data Priority Queue menggunakan Binary Min-Heap.
///
/// Pada algoritma Uniform Cost Search (UCS), struktur data ini menjamin
/// elemen dengan nilai biaya kumulatif [g(n)] paling kecil selalu berada
/// di posisi puncak (indeks 0) sehingga dapat diambil dalam waktu O(log n).
class PriorityQueue<T> {
  PriorityQueue(this._comparator);

  final int Function(T a, T b) _comparator;
  final List<T> _heap = <T>[];

  /// Mengembalikan true jika antrean kosong.
  bool get isEmpty => _heap.isEmpty;

  /// Mengembalikan true jika masih terdapat elemen di dalam antrean.
  bool get isNotEmpty => _heap.isNotEmpty;

  /// Jumlah elemen yang saat ini berada di dalam priority queue.
  int get length => _heap.length;

  /// Memasukkan elemen baru ke dalam min-heap (kompleksitas O(log n)).
  void enqueue(T element) {
    _heap.add(element);
    _siftUp(_heap.length - 1);
  }

  /// Mengambil dan menghapus elemen berbiaya terkecil dari puncak heap (O(log n)).
  T dequeue() {
    if (_heap.isEmpty) {
      throw StateError('Tidak dapat melakukan dequeue pada PriorityQueue kosong.');
    }
    final T minElement = _heap.first;
    final T lastElement = _heap.removeLast();
    if (_heap.isNotEmpty) {
      _heap[0] = lastElement;
      _siftDown(0);
    }
    return minElement;
  }

  /// Mengembalikan salinan isi antrean dalam urutan prioritas tanpa mengubah heap.
  List<T> toSortedList() {
    final copy = List<T>.from(_heap);
    copy.sort(_comparator);
    return copy;
  }

  /// Menaikkan elemen pada [index] sampai properti min-heap terpenuhi.
  void _siftUp(int index) {
    var current = index;
    while (current > 0) {
      final parent = (current - 1) ~/ 2;
      if (_comparator(_heap[current], _heap[parent]) < 0) {
        _swap(current, parent);
        current = parent;
      } else {
        break;
      }
    }
  }

  /// Menurunkan elemen pada [index] sampai properti min-heap terpenuhi.
  void _siftDown(int index) {
    var current = index;
    final size = _heap.length;
    while (true) {
      final left = 2 * current + 1;
      final right = 2 * current + 2;
      var smallest = current;

      if (left < size && _comparator(_heap[left], _heap[smallest]) < 0) {
        smallest = left;
      }
      if (right < size && _comparator(_heap[right], _heap[smallest]) < 0) {
        smallest = right;
      }

      if (smallest != current) {
        _swap(current, smallest);
        current = smallest;
      } else {
        break;
      }
    }
  }

  void _swap(int i, int j) {
    final tmp = _heap[i];
    _heap[i] = _heap[j];
    _heap[j] = tmp;
  }
}
