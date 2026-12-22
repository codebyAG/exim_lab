/// The app-open popup from `GET /api/app-open` → `data.popup`.
///
/// The server decides whether a popup is shown (frequency, audience, dates),
/// so nothing here is cached or remembered on the device.
class AppOpenPopup {
  final String id;
  final String title;
  final String description;
  final String imageUrl;

  /// `data.popup.button` is null when the popup has no button.
  final AppOpenPopupButton? button;
  final String frequency;

  /// True for the server's fallback "legacy" popup, which has no document
  /// behind it (so it can't be dismissed).
  final bool isLegacy;

  const AppOpenPopup({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.button,
    required this.frequency,
    required this.isLegacy,
  });

  /// Returns null for a missing/malformed popup (the normal "nothing to show").
  static AppOpenPopup? tryParse(dynamic json) {
    if (json is! Map) return null;
    final id = (json['id'] ?? '').toString();
    return AppOpenPopup(
      id: id,
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      button: AppOpenPopupButton.tryParse(json['button']),
      frequency: (json['frequency'] ?? '').toString(),
      isLegacy: json['isLegacy'] == true || id == 'legacy',
    );
  }
}

class AppOpenPopupButton {
  final String label;
  final String link;

  const AppOpenPopupButton({required this.label, required this.link});

  /// Returns null when there is no button or it has no link to open.
  static AppOpenPopupButton? tryParse(dynamic json) {
    if (json is! Map) return null;
    final link = (json['link'] ?? '').toString().trim();
    if (link.isEmpty) return null;
    return AppOpenPopupButton(
      label: (json['label'] ?? '').toString(),
      link: link,
    );
  }
}
