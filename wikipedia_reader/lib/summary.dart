/// Representación de los datos JSON devueltos por la API REST de Wikipedia.
class Summary {
  /// Retorna una nueva instancia de [Summary].
  Summary({
    required this.titles,
    required this.pageId,
    required this.extract,
    required this.extractHtml,
    required this.lang,
    required this.dir,
    required this.url,
    this.description,
    this.thumbnail,
    this.originalImage,
  });

  final TitlesSet titles;
  final int pageId;
  final String extract;
  final String extractHtml;
  final String lang;
  final String dir;
  final String url;
  final String? description;
  final ImageFile? thumbnail;
  final ImageFile? originalImage;

  /// Indica si el artículo contiene una imagen principal.
  bool get hasImage => originalImage != null && thumbnail != null;

  /// Construye un [Summary] a partir del mapa JSON devuelto por Wikipedia.
  static Summary fromJson(Map<String, Object?> json) {
    if (json case {
      'titles': final Map<String, Object?> titles,
      'pageid': final int pageId,
      'extract': final String extract,
      'extract_html': final String extractHtml,
      'lang': final String lang,
      'dir': final String dir,
      'content_urls': {
        'desktop': {'page': final String url},
      },
    }) {
      final rawDescription = json['description'];
      final rawThumbnail = json['thumbnail'];
      final rawOriginal = json['originalimage'];
      return Summary(
        titles: TitlesSet.fromJson(titles),
        pageId: pageId,
        extract: extract,
        extractHtml: extractHtml,
        lang: lang,
        dir: dir,
        url: url,
        description: rawDescription is String ? rawDescription : null,
        thumbnail: rawThumbnail is Map<String, Object?>
            ? ImageFile.fromJson(rawThumbnail)
            : null,
        originalImage: rawOriginal is Map<String, Object?>
            ? ImageFile.fromJson(rawOriginal)
            : null,
      );
    }
    throw FormatException('No se pudo deserializar Summary, json=$json');
  }

  @override
  String toString() =>
      'Summary['
      'titles=$titles, '
      'pageId=$pageId, '
      'extract=$extract, '
      'lang=$lang, '
      'description=$description'
      ']';
}

class ImageFile {
  ImageFile({required this.source, required this.width, required this.height});

  final String source;
  final int width;
  final int height;

  String get extension => getFileExtension(source) ?? 'err';

  Map<String, Object?> toJson() => <String, Object?>{
    'source': source,
    'width': width,
    'height': height,
  };

  static ImageFile fromJson(Map<String, Object?> json) {
    if (json case {
      'source': final String source,
      'height': final int height,
      'width': final int width,
    }) {
      return ImageFile(source: source, width: width, height: height);
    }
    throw FormatException('No se pudo deserializar ImageFile, json=$json');
  }

  @override
  String toString() =>
      'ImageFile[source=$source, width=$width, height=$height]';
}

class TitlesSet {
  TitlesSet({
    required this.canonical,
    required this.normalized,
    required this.display,
  });

  final String canonical;
  final String normalized;
  final String display;

  static TitlesSet fromJson(Map<String, Object?> json) {
    if (json case {
      'canonical': final String canonical,
      'normalized': final String normalized,
      'display': final String display,
    }) {
      return TitlesSet(
        canonical: canonical,
        normalized: normalized,
        display: display,
      );
    }
    throw FormatException('No se pudo deserializar TitlesSet, json=$json');
  }

  @override
  String toString() =>
      'TitlesSet[canonical=$canonical, normalized=$normalized, display=$display]';
}

String? getFileExtension(String file) {
  final segments = file.split('.');
  if (segments.isNotEmpty) return segments.last;
  return null;
}

const acceptableImageFormats = ['png', 'jpg', 'jpeg'];
