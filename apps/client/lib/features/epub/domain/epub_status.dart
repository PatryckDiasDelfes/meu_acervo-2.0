enum EpubReadingStatus {
  unread('A ler', 'A ler'),
  reading('Lendo', 'Lendo'),
  finished('Lido', 'Lidos');

  const EpubReadingStatus(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

double epubProgress(Map book) {
  final current =
      book['foliateHash'] != null && book['foliateHash'] == book['sha256'];
  final value = (current ? book['foliateProgress'] : null) ?? book['progress'];
  return value is num && value.isFinite ? value.toDouble().clamp(0, 1) : 0;
}

EpubReadingStatus epubStatus(Map book) {
  final progress = epubProgress(book);
  if (book['finished'] == true || (book['finished'] == null && progress == 1)) {
    return EpubReadingStatus.finished;
  }
  final cfi =
      book['foliateHash'] != null && book['foliateHash'] == book['sha256']
      ? book['foliateCfi'] ?? book['cfi']
      : book['cfi'];
  if (progress > 0 || cfi is String && cfi.isNotEmpty) {
    return EpubReadingStatus.reading;
  }
  return EpubReadingStatus.unread;
}
