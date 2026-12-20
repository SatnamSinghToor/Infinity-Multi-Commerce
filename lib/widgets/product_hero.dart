// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product hero.

class ProductHero {
  static final Map<String, Object> _tags = {};

  static void handOver(String productId, Object tag) {
    _tags[productId] = tag;
  }

  static Object tagFor(String productId) => _tags[productId] ?? productId;
}
