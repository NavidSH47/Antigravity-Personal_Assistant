import '../models/media_item.dart';

class MediaSortService {
  static const List<({String key, String label})> sortOptions = [
    (key: 'custom', label: 'Date Added'),
    (key: 'score', label: 'Score'),
    (key: 'progress', label: 'Progress'),
    (key: 'year', label: 'Release Year'),
    (key: 'name', label: 'Name'),
  ];

  static String labelFor(String sortKey) {
    for (final option in sortOptions) {
      if (option.key == sortKey) return option.label;
    }
    return 'Date Added';
  }

  static bool defaultAscendingFor(String sortKey) => sortKey == 'name';

  static void sortItems(
    List<MediaItem> list,
    String sortKey, {
    required bool ascending,
  }) {
    int dir(int ascCmp) => ascending ? ascCmp : -ascCmp;

    switch (sortKey) {
      case 'score':
        list.sort((a, b) => dir((a.score ?? 0).compareTo(b.score ?? 0)));
        break;
      case 'progress':
        list.sort((a, b) {
          final cmpPercent = a.progressPercent.compareTo(b.progressPercent);
          if (cmpPercent != 0) return dir(cmpPercent);
          final cmpCurrent = a.progressCurrent.compareTo(b.progressCurrent);
          if (cmpCurrent != 0) return dir(cmpCurrent);
          return dir(a.progressTotal.compareTo(b.progressTotal));
        });
        break;
      case 'year':
        list.sort((a, b) => dir(a.releaseYear.compareTo(b.releaseYear)));
        break;
      case 'name':
        list.sort(
          (a, b) => dir(a.title.toLowerCase().compareTo(b.title.toLowerCase())),
        );
        break;
      case 'custom':
      default:
        list.sort((a, b) => dir(a.createdAt.compareTo(b.createdAt)));
        break;
    }
  }
}
