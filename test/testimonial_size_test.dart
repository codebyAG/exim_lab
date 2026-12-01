import 'package:exim_lab/features/app_content/presentation/widgets/app_content_sections.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('portrait is limited by height, landscape by width', () {
    final portrait = testimonialCardSize(9 / 16, maxWidth: 324, maxHeight: 256);
    expect(portrait.height, 256);
    expect(portrait.width, 144);

    final landscape = testimonialCardSize(
      16 / 9,
      maxWidth: 324,
      maxHeight: 256,
    );
    expect(landscape.width, 324);
    expect(landscape.height, closeTo(182.25, 0.01));
  });
}
